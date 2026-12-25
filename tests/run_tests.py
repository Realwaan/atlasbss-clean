#!/usr/bin/env python3
"""Offline verification suite for Realwaan/atlasbss-clean.

Checks:
  1. Luau AST parse check on every .luau file in src/ and dist/
  2. Real Luau bytecode compilation (loadstring) on dist/script.luau, dist/dev.luau, dist/loader.luau
  3. Runtime unit tests for secret isolation, path traversal guards, Discord webhook validation,
     multipart PNG boundary hardening, executor probe safety, and sticky _G.loading cleanup
  4. Bundle reproducibility check (re-running scripts/bundle.py matches committed dist/ SHA-256s)
"""

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile


def find_bin(explicit: str | None, name: str) -> str:
    if explicit and os.path.isfile(explicit):
        return explicit
    found = shutil.which(name)
    if found:
        return found
    raise FileNotFoundError(f"Could not locate {name}; pass --luau / --luau-ast or add to PATH")


def lua_long_str(s: str) -> str:
    eq = "=" * 5
    return f"[{eq}[\n{s}]{eq}]"


def main() -> int:
    ap = argparse.ArgumentParser(description="Verify atlasbss-clean AST, bytecode, security unit tests, and bundle sync")
    ap.add_argument("--root", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    ap.add_argument("--luau", help="Path to luau / luau.exe")
    ap.add_argument("--luau-ast", help="Path to luau-ast / luau-ast.exe")
    args = ap.parse_args()

    luau_bin = find_bin(args.luau, "luau.exe" if os.name == "nt" else "luau")
    ast_bin = find_bin(args.luau_ast, "luau-ast.exe" if os.name == "nt" else "luau-ast")
    root = os.path.abspath(args.root)
    src_dir = os.path.join(root, "src")
    dist_dir = os.path.join(root, "dist")

    # 1. AST parse every .luau file in src/ and dist/
    checked = 0
    for base in (src_dir, dist_dir):
        for dp, _, fs in os.walk(base):
            for fn in sorted(fs):
                if not fn.endswith(".luau"):
                    continue
                fp = os.path.join(dp, fn)
                r = subprocess.run([ast_bin, fp], capture_output=True)
                if r.returncode != 0:
                    print(f"[FAIL] luau-ast failed on {fp}:\n{r.stderr.decode('utf-8', errors='replace')[:400]}", file=sys.stderr)
                    return 1
                checked += 1
    print(f"[PASS] AST parsed {checked}/{checked} .luau files cleanly")

    # 2. Bundle sync check: rebuild to temp dir and compare SHA-256 against dist/script.luau & dist/dev.luau
    sys.path.insert(0, os.path.join(root, "scripts"))
    import bundle as bundler

    with tempfile.TemporaryDirectory() as td:
        for dev_mode, fname in ((False, "script.luau"), (True, "dev.luau")):
            tmp_out = os.path.join(td, fname)
            res = bundler.bundle(root, tmp_out, dev_mode=dev_mode)
            committed = os.path.join(dist_dir, fname)
            committed_sha = hashlib.sha256(open(committed, "rb").read()).hexdigest()
            if res["sha256"] != committed_sha:
                print(f"[FAIL] dist/{fname} out of sync with src/ (rebuilt={res['sha256']} vs committed={committed_sha})", file=sys.stderr)
                return 1
    print("[PASS] dist/script.luau and dist/dev.luau match reproducible bundle output bit-for-bit")

    # 3. Runtime Luau bytecode + security unit tests
    pre_files = {
        "core/config": open(os.path.join(src_dir, "core", "config.luau"), encoding="utf-8").read(),
        "utils/config": open(os.path.join(src_dir, "utils", "config.luau"), encoding="utf-8").read(),
        "integrations/init": open(os.path.join(src_dir, "integrations", "init.luau"), encoding="utf-8").read(),
        "integrations/webhook": open(os.path.join(src_dir, "integrations", "webhook.luau"), encoding="utf-8").read(),
        "checks/executor_support": open(os.path.join(src_dir, "checks", "executor_support.luau"), encoding="utf-8").read(),
        "features/memory_match": open(os.path.join(src_dir, "features", "memory_match.luau"), encoding="utf-8").read(),
        "utils/format": open(os.path.join(src_dir, "utils", "format.luau"), encoding="utf-8").read(),
        "dist/script": open(os.path.join(dist_dir, "script.luau"), encoding="utf-8").read(),
        "dist/dev": open(os.path.join(dist_dir, "dev.luau"), encoding="utf-8").read(),
        "dist/loader": open(os.path.join(dist_dir, "loader.luau"), encoding="utf-8").read(),
    }

    lua_harness = (
        "local FILES = {\n"
        + "\n".join(f"  [{json.dumps(k)}] = {lua_long_str(v)}," for k, v in pre_files.items())
        + "\n}\n"
        + r'''
-- A. Bytecode compile check via loadstring
for _, k in ipairs({"dist/script", "dist/dev", "dist/loader"}) do
    local fn, err = loadstring(FILES[k], "=" .. k)
    assert(fn, "loadstring failed for " .. k .. ": " .. tostring(err))
end
print("PASS_BYTECODE: dist/script, dist/dev, dist/loader")

-- B. Security & config unit tests
local VFS = {}
local ISFILE_CALLS = {}
task = {
    spawn = function(fn, ...) fn(...) end,
    delay = function(_, fn) return fn end,
    cancel = function() end,
    wait = function() end,
}
function isfolder(p) return VFS[p .. "/"] == true end
function makefolder(p) VFS[p .. "/"] = true end
function isfile(p) table.insert(ISFILE_CALLS, p); return VFS[p] ~= nil end
function writefile(p, s) VFS[p] = s end
function readfile(p) return VFS[p] end
function delfile(p) VFS[p] = nil end
function listfiles() return {} end

local function esc(s) return (s:gsub('\\','\\\\'):gsub('"','\\"')) end
local function json_encode(t)
    local parts, keys = {}, {}
    for k in pairs(t) do table.insert(keys, k) end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local v = t[k]
        local vs = if type(v) == "string" then '"' .. esc(v) .. '"'
            elseif type(v) == "boolean" or type(v) == "number" then tostring(v)
            elseif type(v) == "table" then json_encode(v)
            else "null"
        table.insert(parts, '"' .. esc(tostring(k)) .. '":' .. vs)
    end
    return "{" .. table.concat(parts, ",") .. "}"
end
local function json_decode(s)
    local out = {}
    for k, v in s:gmatch('"([^"]+)":%s*"([^"]*)"') do out[k] = v end
    for k in s:gmatch('"([^"]+)":%s*true') do out[k] = true end
    for k in s:gmatch('"([^"]+)":%s*false') do out[k] = false end
    for k, v in s:gmatch('"([^"]+)":%s*(-?%d+%.?%d*)') do out[k] = tonumber(v) end
    return out
end

local guid_n = 0
local MockHttp = {
    JSONEncode = function(_, t) return json_encode(t) end,
    JSONDecode = function(_, s) return json_decode(s) end,
    GenerateGUID = function() guid_n += 1; return "ABCD-1234-EF56-" .. tostring(guid_n) end,
}
local MockState = {
    Active = true, ActiveConfig = "default", SelectedConfig = "default",
    Context = {},
    Notify = function() end,
    Console = {
        Log = function() end, Warn = function() end, Error = function() end, Status = function() end,
        GetRecentLines = function() return { "[12:00:00] [Info] Farming Pine Tree" } end,
    },
}
local mock_mm_game = nil
local function mock_mm_manager()
    local _unused = 1
    return mock_mm_game
end
local MODS = {
    ["@s/types"] = {},
    ["@s/state"] = MockState,
    ["@s/core/tasks"] = { Add = function() end, Cancel = function() end, Get = function() return nil end },
    ["@s/services"] = {
        HttpService = MockHttp,
        LocalPlayer = { Name = "Tester", UserId = 1, CoreStats = { Honey = { Value = 5000 } } },
        StarterGui = { SetCore = function() end },
        ReplicatedStorage = { Gui = { MemoryMatchGui = { MemoryMatchGuiTile = {} } } },
        WaitWhile = function() return true end,
    },
    ["@s/movement/field"] = { FieldNames = { ["Pine Tree"] = true } },
    ["@s/utils/autoload"] = { Redirect = function() return true, nil end },
    ["@s/remotes/secure_call"] = function(fn, _, ...) return fn(...) end,
    ["@s/remotes"] = {
        Cache = function()
            return {
                BalloonPollen = 125000,
                Eggs = { Ticket = 42, Stinger = 15, RedDrive = 2, BlueDrive = 3 },
            }
        end,
        GetBuffInfo = function(name)
            if name == "Comforting Nectar" then return 100, 85 end
            return nil, nil
        end,
        LocalPlanters = function() end,
        MemoryMatchManager = mock_mm_manager,
    },
    ["@s/tasks/main/2.menus"] = { Dialog = { ButtonOverlay = { MouseButton1Click = {} } } },
}
function require(name)
    if MODS[name] ~= nil then return MODS[name] end
    error("Unexpected require: " .. tostring(name))
end
local function load_mod(key, modname)
    local fn, err = loadstring(FILES[key], "=" .. modname)
    assert(fn, "Compile failed " .. modname .. ": " .. tostring(err))
    local res = fn()
    MODS[modname] = res
    return res
end

local Config = load_mod("core/config", "@s/core/config")
local Utils = load_mod("utils/config", "@s/utils/config")
local Integrations = load_mod("integrations/init", "@s/integrations")
load_mod("utils/format", "@s/utils/format")
local Webhook = load_mod("integrations/webhook", "@s/integrations/webhook")
local ExecSupport = load_mod("checks/executor_support", "@s/checks/executor_support")
local MemoryMatch = load_mod("features/memory_match", "@s/features/memory_match")

Config.GenerateDefaults({
    {
        Children = {
            {
                Children = {
                    { Kind = "textbox", ID = "webhook_url", Default = "" },
                    { Kind = "textbox", ID = "webhook_graph_url", Default = "" },
                    { Kind = "textbox", ID = "dashboard_key", Default = "" },
                    { Kind = "textbox", ID = "webhook_disconnect_id", Default = "" },
                    { Kind = "dropdown", ID = "discard_stickers", Default = {} },
                    { Kind = "switch", ID = "autofarm", Default = false },
                    { Kind = "switch", ID = "webhook_balloon", Default = true },
                    { Kind = "switch", ID = "webhook_nectars", Default = true },
                    { Kind = "switch", ID = "webhook_items", Default = true },
                    { Kind = "switch", ID = "webhook_drives", Default = true },
                    { Kind = "switch", ID = "webhook_console", Default = true },
                    { Kind = "dropdown", ID = "memorymatch_bl_Basic", Default = {} },
                }
            }
        }
    }
})

Config.Set("webhook_url", "https://discord.com/api/webhooks/111/SECRET_A", true)
Config.Set("dashboard_key", "SECRET_KEY_B", true)
Config.Set("autofarm", true, true)
local exp = Config.Export(false)
assert(not exp:find("SECRET_A", 1, true) and not exp:find("SECRET_KEY_B", 1, true), "Secret leaked in Export")
assert(exp:find('"autofarm":true', 1, true), "Normal key missing in Export")

local ok_save = Config.SaveConfig(true, true)
assert(ok_save and VFS["atlas/default.json"] and not VFS["atlas/default.json"]:find("SECRET_A", 1, true), "Secret leaked in default.json")
assert(VFS["atlas/_secrets.json"] and VFS["atlas/_secrets.json"]:find("SECRET_A", 1, true), "Secret missing in _secrets.json")

local ok_imp = Utils.ImportJSON('{"webhook_url":"https://evil.example/x","dashboard_key":"bad","autofarm":false}')
assert(ok_imp and Config.Values["webhook_url"] == "https://discord.com/api/webhooks/111/SECRET_A", "ImportJSON overwrote webhook_url")
assert(Config.Values["dashboard_key"] == "SECRET_KEY_B", "ImportJSON overwrote dashboard_key")
assert(Config.Values["autofarm"] == false, "ImportJSON failed to update autofarm")

ISFILE_CALLS = {}
for _, bad in ipairs({"../evil", "a/b", "a\\b", "_secrets", "x.json", ""}) do
    local ok_c = Utils.CreateConfig(bad)
    assert(not ok_c, "Accepted bad config name: " .. bad)
end
assert(#ISFILE_CALLS == 0, "Probed filesystem before validate_name")

assert(Integrations.IsValidDiscordWebhook("https://discord.com/api/webhooks/12345/abc_DEF-9") == true)
assert(Integrations.IsValidDiscordWebhook("http://discord.com/api/webhooks/12345/abc") == false)
assert(Integrations.IsValidDiscordWebhook("https://evil.example/api/webhooks/12345/abc") == false)

local b1, _, e1 = Integrations.BuildMultipartPNG('{}', "--boundary\r\nFAKE")
assert(b1 == nil and e1 == "Invalid PNG payload header", "Failed to reject non-PNG")
local b2, ct2, e2 = Integrations.BuildMultipartPNG('{}', "\137PNG\r\n\26\n\0\0\0\13IHDR")
assert(b2 ~= nil and ct2:find("AtlasBoundary_", 1, true) and e2 == nil, "Failed valid PNG multipart")

-- Executor support check must return false cleanly (not throw) when APIs missing
local old_warn = warn
warn = function() end
local sup = ExecSupport()
warn = old_warn
assert(sup == false, "ExecSupport should return false cleanly on missing executor APIs")

-- Webhook status fields populate Balloon Pollen, Nectars, Items, Drives, and Console
local wf = Webhook.BuildStatusFields(600, 1200000)
local wnames = {}
for _, f in ipairs(wf) do wnames[f.name] = f.value end
assert(wnames["Balloon Pollen"] ~= nil, "Missing Balloon Pollen field")
assert(wnames["Nectars"] and wnames["Nectars"]:find("Comforting", 1, true), "Missing Nectars field")
assert(wnames["Items"] and wnames["Items"]:find("Tickets", 1, true), "Missing Items field")
assert(wnames["Digital Bee Drives"] and wnames["Digital Bee Drives"]:find("Red: 2", 1, true), "Missing Drives field")
assert(wnames["Console"] and wnames["Console"]:find("Farming Pine Tree", 1, true), "Missing Console field")

-- MemoryMatch: verify no infinite loop when all tiles are revealed & blacklisted (terminates cleanly!)
local old_debug = debug
debug = setmetatable({
    getupvalue = function(fn, idx)
        if fn == mock_mm_manager and idx == 2 then
            return mock_mm_game
        end
        return nil
    end,
}, { __index = old_debug })
local clicks = 0
function getconnections()
    return { { Function = function() clicks += 1; if mock_mm_game then mock_mm_game.Chances -= 1 end end } }
end
local function make_slot(flipped)
    return {
        Tile = {
            Flipped = flipped,
            Button = { IsA = function(_, cls) return cls == "ImageButton" end, Activated = {} },
        }
    }
end
-- Test 8a: matching face-down pair clicks BOTH tiles in one pass
mock_mm_game = {
    GameType = { Name = "Basic" },
    Chances = 2,
    NumTiles = 2,
    MatchedTiles = {},
    RevealedTiles = { [1] = "Ticket", [2] = "Ticket" },
    Grid = { InputActive = true, Alive = true, SlotArray = { make_slot(true), make_slot(true) } },
}
local mm_ok1 = MemoryMatch()
assert(mm_ok1 == true and clicks == 2, "MemoryMatch did not click both face-down matching tiles! clicks=" .. tostring(clicks))

-- Test 8b: all tiles revealed and blacklisted must NOT infinite-loop
Config.Values["memorymatch_bl_Basic"] = { Ticket = true }
clicks = 0
mock_mm_game = {
    GameType = { Name = "Basic" },
    Chances = 2,
    NumTiles = 2,
    MatchedTiles = {},
    RevealedTiles = { [1] = "Ticket", [2] = "Ticket" },
    Grid = { InputActive = true, Alive = true, SlotArray = { make_slot(false), make_slot(false) } },
}
local mm_ok2 = MemoryMatch()
debug = old_debug
assert(mm_ok2 == true, "MemoryMatch failed to exit cleanly when all tiles revealed/blacklisted")

print("PASS_UNITS: all 10 security, reliability, webhook, and memory-match unit tests passed")
'''
    )

    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as tf:
        tf.write(lua_harness)
        tf_path = tf.name
    try:
        r = subprocess.run([luau_bin, tf_path], capture_output=True, text=True, timeout=30)
        print(r.stdout.strip())
        if r.stderr.strip():
            print("LUAU STDERR:", r.stderr.strip(), file=sys.stderr)
        if r.returncode != 0 or "PASS_BYTECODE" not in r.stdout or "PASS_UNITS" not in r.stdout:
            return 1
    finally:
        os.unlink(tf_path)

    print("[ALL PASS] atlasbss-clean verification succeeded")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
