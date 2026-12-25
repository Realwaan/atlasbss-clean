#!/usr/bin/env python3
"""Offline verification suite for Realwaan/atlasbss-clean.

Checks:
  1. Luau AST parse check on every .luau file in src/ and dist/
  2. Strict zero-type / zero-const AST check on dist/{script,dev,loader}.luau
  3. Real Luau bytecode compilation (loadstring) under default and --fflags=false
  4. Runtime unit tests for secret isolation, path traversal guards, Discord webhook validation,
     multipart PNG boundary hardening, executor probe safety, HiveBalloon & Nectar duration %,
     Auto Toys (Player, toyObj) activation, Memory Match loop/pair fixes, and window_scale persistence
  5. Bundle reproducibility check (re-running scripts/bundle.py matches committed dist/ SHA-256s)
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
    fallback = os.path.join(r"d:\REA\Deobfuscator-Luraph-V15-improved\bin", name)
    if os.path.isfile(fallback):
        return fallback
    raise FileNotFoundError(f"Could not locate {name}; pass --luau / --luau-ast or add to PATH")


def lua_long_str(s: str) -> str:
    eq = "=" * 5
    return f"[{eq}[\n{s}]{eq}]"


def check_dist_plain_luau(ast_bin: str, fp: str) -> list[tuple[str, str]]:
    r = subprocess.run([ast_bin, fp], capture_output=True)
    if r.returncode != 0:
        raise RuntimeError(f"luau-ast failed on {fp}: {r.stderr.decode('utf-8', errors='replace')[:400]}")
    ast = json.loads(r.stdout.decode("latin-1"), strict=False)
    bad: list[tuple[str, str]] = []

    def walk(node):
        if isinstance(node, list):
            for x in node:
                walk(x)
        elif isinstance(node, dict):
            t = node.get("type", "")
            if "Type" in t or "Generic" in t or t == "AstExprTypeAssertion":
                bad.append((t, str(node.get("location", ""))))
            if node.get("isConst"):
                bad.append(("isConst", str(node.get("location", ""))))
            for v in node.values():
                walk(v)

    walk(ast["root"])
    return bad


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

    # 2. Verify dist bundles contain ZERO type annotations and ZERO `const` declarations
    for fname in ("script.luau", "dev.luau", "loader.luau"):
        fp = os.path.join(dist_dir, fname)
        bad = check_dist_plain_luau(ast_bin, fp)
        if bad:
            print(f"[FAIL] dist/{fname} contains {len(bad)} unstripped type/const AST nodes: {bad[:5]}", file=sys.stderr)
            return 1
    print("[PASS] dist/{script,dev,loader}.luau contain 0 Luau type annotations and 0 const declarations")

    # 3. Static regression checks on known BSS bugs
    convert_src = open(os.path.join(src_dir, "tasks", "farm", "1.convert.luau"), encoding="utf-8").read()
    if 'Cache("HiveBalloon")' in convert_src:
        print('[FAIL] 1.convert.luau still contains buggy Cache("HiveBalloon") call', file=sys.stderr)
        return 1
    settings_src = open(os.path.join(src_dir, "ui_schema", "9.settings.luau"), encoding="utf-8").read()
    if '"window_scale", nil' in settings_src:
        print('[FAIL] 9.settings.luau still uses nil default for window_scale', file=sys.stderr)
        return 1
    print("[PASS] Static regression guards passed (HiveBalloon cache access & window_scale default)")

    # 4. Bundle sync check: rebuild to temp dir and compare SHA-256 against dist/script.luau & dist/dev.luau
    sys.path.insert(0, os.path.join(root, "scripts"))
    import bundle as bundler

    with tempfile.TemporaryDirectory() as td:
        for dev_mode, fname in ((False, "script.luau"), (True, "dev.luau")):
            tmp_out = os.path.join(td, fname)
            res = bundler.bundle(root, tmp_out, dev_mode=dev_mode, luau_ast_path=ast_bin, strip=True)
            committed = os.path.join(dist_dir, fname)
            committed_sha = hashlib.sha256(open(committed, "rb").read()).hexdigest()
            if res["sha256"] != committed_sha:
                print(f"[FAIL] dist/{fname} out of sync with src/ (rebuilt={res['sha256']} vs committed={committed_sha})", file=sys.stderr)
                return 1
    print("[PASS] dist/script.luau and dist/dev.luau match reproducible bundle output bit-for-bit")

    # 5. Runtime Luau bytecode + security & feature unit tests
    pre_files = {
        "core/config": open(os.path.join(src_dir, "core", "config.luau"), encoding="utf-8").read(),
        "utils/config": open(os.path.join(src_dir, "utils", "config.luau"), encoding="utf-8").read(),
        "integrations/init": open(os.path.join(src_dir, "integrations", "init.luau"), encoding="utf-8").read(),
        "integrations/webhook": open(os.path.join(src_dir, "integrations", "webhook.luau"), encoding="utf-8").read(),
        "checks/executor_support": open(os.path.join(src_dir, "checks", "executor_support.luau"), encoding="utf-8").read(),
        "features/memory_match": open(os.path.join(src_dir, "features", "memory_match.luau"), encoding="utf-8").read(),
        "tasks/main/25.toys": open(os.path.join(src_dir, "tasks", "main", "25.toys.luau"), encoding="utf-8").read(),
        "utils/format": open(os.path.join(src_dir, "utils", "format.luau"), encoding="utf-8").read(),
        "dist/script": open(os.path.join(dist_dir, "script.luau"), encoding="utf-8").read(),
        "dist/dev": open(os.path.join(dist_dir, "dev.luau"), encoding="utf-8").read(),
        "dist/loader": open(os.path.join(dist_dir, "loader.luau"), encoding="utf-8").read(),
    }

    # Test 5a: Compile stripped dist bundles under BOTH default and --fflags=false
    compile_only = (
        "local FILES = {\n"
        + "\n".join(f"  [{json.dumps(k)}] = {lua_long_str(pre_files[k])}," for k in ("dist/script", "dist/dev", "dist/loader"))
        + "\n}\n"
        + r'''
for _, k in ipairs({"dist/script", "dist/dev", "dist/loader"}) do
    local fn, err = loadstring(FILES[k], "=" .. k)
    assert(fn, "loadstring failed for " .. k .. ": " .. tostring(err))
end
print("PASS_BYTECODE_STRICT")
'''
    )
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as tf_c:
        tf_c.write(compile_only)
        tf_c_path = tf_c.name
    try:
        for extra_flags in ([], ["--fflags=false"]):
            r = subprocess.run([luau_bin, *extra_flags, tf_c_path], capture_output=True, text=True, timeout=30)
            if r.returncode != 0 or "PASS_BYTECODE_STRICT" not in r.stdout:
                print(f"[FAIL] luau {extra_flags} compile failed:\n{r.stderr}", file=sys.stderr)
                return 1
    finally:
        os.unlink(tf_c_path)
    print("[PASS] dist/{script,dev,loader}.luau compile cleanly via loadstring (default & --fflags=false)")

    # Test 5b: Full unit test harness
    lua_harness = (
        "local FILES = {\n"
        + "\n".join(f"  [{json.dumps(k)}] = {lua_long_str(v)}," for k, v in pre_files.items())
        + "\n}\n"
        + r'''
-- Security, config, webhook, executor, memory-match & auto-toys unit tests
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
local MockPlayer = { Name = "Tester", UserId = 1, CoreStats = { Honey = { Value = 5000 } } }
local MockState = {
    Active = true, ActiveConfig = "default", SelectedConfig = "default",
    Context = {},
    Notify = function() end,
    Console = {
        Log = function() end, Warn = function() end, Error = function() end, Status = function() end,
        GetRecentLines = function() return { "[12:00:00] [Info] Farming Pine Tree" } end,
    },
}

local mock_now = 1700000000
local toy_button_calls = {}
local mock_sprout_obj = {
    Name = "Sprout Summoner",
    FindFirstChild = function(_, child)
        if child == "Platform" then
            return { Position = { X = 10, Y = 5, Z = 20 }, IsA = function(_, c) return c == "BasePart" end }
        end
        return nil
    end,
}
local mock_clock_obj = {
    Name = "Wealth Clock",
    FindFirstChild = function(_, child)
        if child == "Platform" then
            return { Position = { X = 0, Y = 5, Z = 0 }, IsA = function(_, c) return c == "BasePart" end }
        end
        return nil
    end,
}
Vector3 = {
    new = function(x, y, z)
        return setmetatable({ X = x, Y = y, Z = z }, {
            __add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
        })
    end
}
mock_sprout_obj.FindFirstChild = function(_, child)
    if child == "Platform" then
        return { Position = Vector3.new(10, 5, 20), IsA = function(_, c) return c == "BasePart" end }
    end
    return nil
end
mock_clock_obj.FindFirstChild = function(_, child)
    if child == "Platform" then
        return { Position = Vector3.new(0, 5, 0), IsA = function(_, c) return c == "BasePart" end }
    end
    return nil
end
workspace = {
    GetServerTimeNow = function() return mock_now end,
    FindFirstChild = function(_, name)
        if name == "Toys" then
            return {
                FindFirstChild = function(_, tname)
                    if tname == "Sprout Summoner" then return mock_sprout_obj end
                    if tname == "Wealth Clock" then return mock_clock_obj end
                    return nil
                end
            }
        end
        return nil
    end,
}

local mock_mm_game = nil
local function mock_mm_manager()
    local _unused = 1
    return mock_mm_game
end
local registered_tasks = {}
local MockManager = {
    EnabledTasks = {},
    Add = function(name, fn) registered_tasks[name] = fn end,
}

local remotes_required = false
local MODS = {
    ["@s/types"] = {},
    ["@s/state"] = MockState,
    ["@s/core/manager"] = MockManager,
    ["@s/core/tasks"] = { Add = function() end, Cancel = function() end, Get = function() return nil end },
    ["@s/services"] = {
        HttpService = MockHttp,
        LocalPlayer = MockPlayer,
        StarterGui = { SetCore = function() end },
        ReplicatedStorage = { Gui = { MemoryMatchGui = { MemoryMatchGuiTile = {} } } },
        WaitWhile = function() return true end,
    },
    ["@s/movement"] = { Move = function() return true end },
    ["@s/movement/field"] = { FieldNames = { ["Pine Tree"] = true } },
    ["@s/utils/autoload"] = { Redirect = function() return true, nil end },
    ["@s/remotes/secure_call"] = function(fn, _, ...) return fn(...) end,
    ["@s/tasks/main/2.menus"] = { Dialog = { ButtonOverlay = { MouseButton1Click = {} } } },
}
local MOCK_REMOTES = {
    Cache = function()
        return {
            HiveBalloon = { Pollen = 125000, LastDecayUpdate = mock_now, PollenReached = 125000 },
            ToyTimes = {},
            Eggs = { Ticket = 42, Stinger = 15, RedDrive = 2, BlueDrive = 3 },
        }
    end,
    GetBuffInfo = function(name)
        if name == "Comforting Nectar" then return mock_now - 3600, 1 end
        return nil, nil
    end,
    GetBuffTile = function(name)
        -- 43200s remaining out of 86400s max = 50%
        if name == "Comforting Nectar" then
            return { TimerStart = mock_now - 3600, TimerDur = 46800, Combo = 1 }
        end
        return nil
    end,
    Button = function(kind, is_text, player, obj)
        table.insert(toy_button_calls, { kind = kind, is_text = is_text, player = player, obj = obj })
        if is_text then
            if obj == mock_clock_obj then
                return "Use the Wealth Clock (00:30:00)", "Red", true, true
            end
            return "Use the Sprout Summoner", nil, false, true
        end
        return nil
    end,
    LocalPlanters = function() end,
    MemoryMatchManager = mock_mm_manager,
}
function require(name)
    if name == "@s/remotes" then
        remotes_required = true
        return MOCK_REMOTES
    end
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

-- Test 1: executor_support MUST NOT require @s/remotes at load time or when APIs are missing
remotes_required = false
local ExecSupport = load_mod("checks/executor_support", "@s/checks/executor_support")
assert(remotes_required == false, "executor_support required @s/remotes eagerly at load time!")
local old_warn = warn
warn = function() end
local sup = ExecSupport()
warn = old_warn
assert(sup == false, "ExecSupport should return false cleanly on missing executor APIs")
assert(remotes_required == false, "executor_support required @s/remotes despite missing APIs!")

local Config = load_mod("core/config", "@s/core/config")
local Utils = load_mod("utils/config", "@s/utils/config")
local Integrations = load_mod("integrations/init", "@s/integrations")
load_mod("utils/format", "@s/utils/format")
local Webhook = load_mod("integrations/webhook", "@s/integrations/webhook")
local MemoryMatch = load_mod("features/memory_match", "@s/features/memory_match")
load_mod("tasks/main/25.toys", "@s/tasks/main/25.toys")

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
                    { Kind = "switch", ID = "toys_enabled", Default = false },
                    { Kind = "switch", ID = "sprout_summoner", Default = false },
                    { Kind = "switch", ID = "wealth_clock", Default = false },
                }
            }
        }
    }
})

-- Test 2-4: Secret isolation & ImportJSON protection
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

-- Test 5: Path traversal guard before isfile
ISFILE_CALLS = {}
for _, bad in ipairs({"../evil", "a/b", "a\\b", "_secrets", "x.json", ""}) do
    local ok_c = Utils.CreateConfig(bad)
    assert(not ok_c, "Accepted bad config name: " .. bad)
end
assert(#ISFILE_CALLS == 0, "Probed filesystem before validate_name")

-- Test 6-7: Discord webhook validation & PNG multipart hardening
assert(Integrations.IsValidDiscordWebhook("https://discord.com/api/webhooks/12345/abc_DEF-9") == true)
assert(Integrations.IsValidDiscordWebhook("http://discord.com/api/webhooks/12345/abc") == false)
assert(Integrations.IsValidDiscordWebhook("https://evil.example/api/webhooks/12345/abc") == false)

local b1, _, e1 = Integrations.BuildMultipartPNG('{}', "--boundary\r\nFAKE")
assert(b1 == nil and e1 == "Invalid PNG payload header", "Failed to reject non-PNG")
local b2, ct2, e2 = Integrations.BuildMultipartPNG('{}', "\137PNG\r\n\26\n\0\0\0\13IHDR")
assert(b2 ~= nil and ct2:find("AtlasBoundary_", 1, true) and e2 == nil, "Failed valid PNG multipart")

-- Test 8: Webhook status fields use real BSS HiveBalloon.Pollen & accurate Nectar duration % (50%, NOT 1%)
local wf = Webhook.BuildStatusFields(600, 1200000)
local wnames = {}
for _, f in ipairs(wf) do wnames[f.name] = f.value end
assert(wnames["Balloon Pollen"] == "125k", "Expected Balloon Pollen '125k', got: " .. tostring(wnames["Balloon Pollen"]))
assert(wnames["Nectars"] == "Comforting: 50%", "Expected Nectars 'Comforting: 50%', got: " .. tostring(wnames["Nectars"]))
assert(wnames["Items"] and wnames["Items"]:find("Tickets", 1, true), "Missing Items field")
assert(wnames["Digital Bee Drives"] and wnames["Digital Bee Drives"]:find("Red: 2", 1, true), "Missing Drives field")
assert(wnames["Console"] and wnames["Console"]:find("Farming Pine Tree", 1, true), "Missing Console field")

-- Test 9: Auto Toys passes (Player, obj), uses real "Sprout Summoner", skips "Red"/disabled cooldowns
Config.Set("toys_enabled", true, true)
Config.Set("wealth_clock", true, true)
Config.Set("sprout_summoner", true, true)
toy_button_calls = {}
assert(type(registered_tasks.toys) == "function", "Auto Toys task not registered")
registered_tasks.toys(MockState.Context)
local activated_sprout = false
local activated_clock = false
for _, c in ipairs(toy_button_calls) do
    assert(c.kind == "Toys", "Expected kind 'Toys'")
    assert(c.player == MockPlayer, "Auto Toys did NOT pass LocalPlayer as arg #3 to Remotes.Button!")
    assert(type(c.obj) == "table", "Auto Toys did NOT pass toy Instance as arg #4 to Remotes.Button!")
    if not c.is_text and c.obj == mock_sprout_obj then activated_sprout = true end
    if not c.is_text and c.obj == mock_clock_obj then activated_clock = true end
end
assert(activated_sprout == true, "Auto Toys failed to activate Sprout Summoner with (Player, obj)")
assert(activated_clock == false, "Auto Toys activated Wealth Clock despite Red/disabled cooldown")

-- Test 10: MemoryMatch pair-click & non-infinite-loop check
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

print("PASS_UNITS: all 12 security, reliability, webhook, auto-toys, and memory-match unit tests passed")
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
        if r.returncode != 0 or "PASS_UNITS" not in r.stdout:
            return 1
    finally:
        os.unlink(tf_path)

    print("[ALL PASS] atlasbss-clean verification succeeded")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
