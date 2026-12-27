#!/usr/bin/env python3
"""Offline verification suite for Realwaan/atlasbss-clean.

Checks:
  1. Luau AST parse check on every .luau file in src/ and dist/
  2. Strict zero-type / zero-const AST check on dist/{script,dev,loader}.luau
  3. Static regression guards (HiveBalloon cache, convert_coconut_use, window_scale, sprouts_amount)
  4. Bundle reproducibility check (re-running scripts/bundle.py matches committed dist/ SHA-256s)
  5. Real Luau bytecode compilation (loadstring) under default and --fflags=false
  6. Runtime unit tests and production UI schema checks:
     - Lazy executor_support check
     - Secret isolation, Export(false), _secrets.json, ImportJSON protection
     - Path traversal guard before isfile
     - Discord webhook HTTPS validation & PNG multipart boundary hardening
     - Webhook fields (HiveBalloon.Pollen, 50% Nectar duration, Stickers, Beequips, Samovar, Items, Drives, Console)
     - Live Diagnostics.Run() (healthy 10/10 PASS + degraded FAIL detection)
     - Auto Toys (Player, toyObj) activation, Sprout Summoner name, Red/disabled cooldown skip
     - Planters engine (harvest PlanterModelCollect, smoking skip, Manual & Nectar plant PlayerActivesCommand)
     - Quests runner (ResolveQuestField, IsQuestComplete, NPC auto-claim Button("NPCs", false, Player, npcObj) + NotifyQuestDone)
     - Combat runner (Bug Run ready spawner kill + Stump Snail training)
     - Memory Match pair-click & non-infinite-loop check
"""

import argparse
import hashlib
import json
import os
from pathlib import Path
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
    ap = argparse.ArgumentParser(description="Verify atlasbss-clean AST, bytecode, security & feature unit tests, and bundle sync")
    ap.add_argument("--root", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    ap.add_argument("--luau", help="Path to luau / luau.exe")
    ap.add_argument("--luau-ast", help="Path to luau-ast / luau-ast.exe")
    ap.add_argument("--controls", action="store_true", help="Report production control references by tab")
    ap.add_argument("--matrix", action="store_true", help="Write the offline checks to FEATURE_MATRIX.md")
    ap.add_argument("--units-only", action="store_true", help="Run mocked Luau tests without validating the dist build")
    args = ap.parse_args()

    luau_bin = find_bin(args.luau, "luau.exe" if os.name == "nt" else "luau")
    root = os.path.abspath(args.root)
    src_dir = os.path.join(root, "src")
    dist_dir = os.path.join(root, "dist")
    if args.units_only:
        if args.controls or args.matrix:
            ap.error("Control reports require a verified build")
        return run_luau_tests(args, root, luau_bin)
    ast_bin = find_bin(args.luau_ast, "luau-ast.exe" if os.name == "nt" else "luau-ast")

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
    if "StateConfig.convert_coconut_use" not in convert_src or "StateConfig.convert_coconut_use_at" not in convert_src:
        print("[FAIL] 1.convert.luau missing convert_coconut_use guard", file=sys.stderr)
        return 1
    settings_src = open(os.path.join(src_dir, "ui_schema", "9.settings.luau"), encoding="utf-8").read()
    if '"window_scale", nil' in settings_src:
        print('[FAIL] 9.settings.luau still uses nil default for window_scale', file=sys.stderr)
        return 1
    farming_src = open(os.path.join(src_dir, "ui_schema", "2.farming.luau"), encoding="utf-8").read()
    if '"sprouts_amount", nil' in farming_src:
        print('[FAIL] 2.farming.luau still uses nil default for sprouts_amount', file=sys.stderr)
        return 1
    tasks_src = open(os.path.join(src_dir, "tasks", "init.luau"), encoding="utf-8").read()
    if "CIRCUIT_BREAKER_LIMIT" not in tasks_src:
        print("[FAIL] tasks/init.luau missing per-task circuit breaker", file=sys.stderr)
        return 1
    print("[PASS] Static regression guards passed (HiveBalloon, convert_coconut_use, window_scale, sprouts_amount, circuit breaker)")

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

    if not compile_dist(dist_dir, luau_bin):
        return 1
    if not run_boot_simulation(root, dist_dir, luau_bin):
        return 1
    return run_luau_tests(args, root, luau_bin)


def run_luau_tests(args, root: str, luau_bin: str) -> int:
    src_dir = os.path.join(root, "src")
    # Runtime unit tests only load individual modules with mocked services.
    pre_files = {
        "build_title": open(os.path.join(src_dir, "build_title.luau"), encoding="utf-8").read(),
        "core/config": open(os.path.join(src_dir, "core", "config.luau"), encoding="utf-8").read(),
        "utils/config": open(os.path.join(src_dir, "utils", "config.luau"), encoding="utf-8").read(),
        "integrations/init": open(os.path.join(src_dir, "integrations", "init.luau"), encoding="utf-8").read(),
        "integrations/webhook": open(os.path.join(src_dir, "integrations", "webhook.luau"), encoding="utf-8").read(),
        "checks/executor_support": open(os.path.join(src_dir, "checks", "executor_support.luau"), encoding="utf-8").read(),
        "remotes/diagnostics": open(os.path.join(src_dir, "remotes", "diagnostics.luau"), encoding="utf-8").read(),
        "features/memory_match": open(os.path.join(src_dir, "features", "memory_match.luau"), encoding="utf-8").read(),
        "tasks/main/18.combat": open(os.path.join(src_dir, "tasks", "main", "18.combat.luau"), encoding="utf-8").read(),
        "tasks/main/20.quests": open(os.path.join(src_dir, "tasks", "main", "20.quests.luau"), encoding="utf-8").read(),
        "tasks/main/22.planters": open(os.path.join(src_dir, "tasks", "main", "22.planters.luau"), encoding="utf-8").read(),
        "tasks/main/25.toys": open(os.path.join(src_dir, "tasks", "main", "25.toys.luau"), encoding="utf-8").read(),
        "utils/format": open(os.path.join(src_dir, "utils", "format.luau"), encoding="utf-8").read(),
        "utils/hive_cells": open(os.path.join(src_dir, "utils", "hive_cells.luau"), encoding="utf-8").read(),
        "utils/token_telemetry": open(os.path.join(src_dir, "utils", "token_telemetry.luau"), encoding="utf-8").read(),
        "utils/token_scorer": open(os.path.join(src_dir, "utils", "token_scorer.luau"), encoding="utf-8").read(),
        "core/manager": open(os.path.join(src_dir, "core", "manager.luau"), encoding="utf-8").read(),
    }

    for path in (Path(src_dir) / "ui_schema").glob("*.luau"):
        pre_files["ui_schema/" + path.stem] = path.read_text(encoding="utf-8")
    for folder, modules in {
        "library/elements": ("switch", "slider", "textbox", "label", "button", "dropdown", "colorpicker", "tab"),
        "library": ("features/confirm", "show_if", "render_schema", "features/search/init", "features/search/prefabs", "features/camera_comfort"),
        "ui_modals/schema": ("smiley", "duped_tokens", "materials", "memory_match", "stickers", "priority_tokens", "bear_priority", "planters_rewards", "amulet", "beequips", "hive", "rbc"),
        "utils/constants": ("duped_tokens", "smiley", "priority_tokens", "bees"),
        "movement/pathfinding": ("kinematics", "search", "nearest", "mesh", "mesh_cache", "los_filter", "route_rules", "find_nodes", "init", "paths/cannon"),
        "features": ("boss_loot", "combat_kite", "equipment", "face", "materials", "amulets", "wind_shrine", "stickers", "beequips", "hive", "progression", "quests", "rbc"),
    }.items():
        for module in modules:
            key = f"{folder}/{module}"
            pre_files[key] = (Path(src_dir) / (key + ".luau")).read_text(encoding="utf-8")
    for key in ("utils/autoload", "integrations/websocket", "integrations/dashboard", "ui_config_actions/7.rbc", "ui_config_actions/8.webhook", "ui_config_actions/5.planters", "ui_config_actions/6.toys",
                "tasks/main/2.menus", "tasks/main/12.rbc", "tasks/main/13.sprouts", "tasks/main/14.puffshrooms", "tasks/main/17.vicious", "tasks/main/19.windy", "tasks/main/21.ant",
                "tasks/main/24.star_amulet", "tasks/main/26.hive", "tasks/main/27.badges", "tasks/main/28.progression", "tasks/main/30.follow", "tasks/main/39.setfield",
                "core/listeners", "ui_config_actions/9.settings", "movement/init", "movement/field", "movement/face", "movement/tween", "movement/walk", "movement/patterns", "movement/pathfinding/paths/cannon_costs", "tasks/tabs/2.farming",
                "tasks/farm/check_range", "tasks/farm/get_field", "tasks/farm/1.convert", "tasks/farm/11.sprinklers", "tasks/farm/avoid/settings", "tasks/farm/avoid/4.mondo", "tasks/farm/avoid/5.snail", "tasks/farm/avoid/6.vicious", "tasks/farm/avoid/7.aphid", "tasks/farm/avoid/8.mobs", "tasks/farm/avoid/31.overlap", "tasks/farm/avoid/34.flower", "tasks/farm/particles/29.bubbles", "tasks/farm/tokens/25.prioritytoken", "tasks/farm/duped/19.dupedsmiley", "tasks/farm/duped/20.dupedbear", "tasks/farm/duped/22.dupedtokens", "tasks/farm/falling/9.combo", "tasks/farm/falling/23.coconuts", "tasks/farm/falling/farm", "tasks/farm/particles/21.petals", "tasks/farm/particles/27.blooms", "tasks/farm/particles/33.leaves", "tasks/farm/plane/26.clouds", "tasks/farm/plane/28.fuzzbombs", "tasks/farm/red/30.flames", "tasks/farm/red/14.xflamelineup", "tasks/farm/red/15.preciseavoid", "tasks/farm/red/16.precisemaintain", "tasks/farm/red/18.precise", "utils/hit",
                "remotes/secure_call", "movement/pathfinding/paths/jump", "core/tasks", "tasks/init", "tasks/tabs/1.home",
                "listeners/events/balloons", "listeners/events/clouds", "listeners/events/flowers", "listeners/events/particles", "listeners/events/passives", "listeners/events/sprouts", "listeners/functions/tokens", "listeners/functions/blooms", "listeners/functions/duped", "listeners/functions/marks", "listeners/functions/particles", "listeners/functions/rbc_mobs"):
        pre_files[key] = (Path(src_dir) / (key + ".luau")).read_text(encoding="utf-8")

    return execute_harness(args, root, luau_bin, pre_files)


def compile_dist(dist_dir: str, luau_bin: str) -> bool:
    pre_files = {f"dist/{name}": (Path(dist_dir) / f"{name}.luau").read_text(encoding="utf-8")
                 for name in ("script", "dev", "loader")}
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
                return False
    finally:
        os.unlink(tf_c_path)
    print("[PASS] dist/{script,dev,loader}.luau compile cleanly via loadstring (default & --fflags=false)")
    return True


def run_boot_simulation(root: str, dist_dir: str, luau_bin: str) -> bool:
    sim_header = (Path(root) / "tests" / "boot_sim.luau").read_text(encoding="utf-8")
    bundle_src = (Path(dist_dir) / "script.luau").read_text(encoding="utf-8")
    tail = '\nassert(_G.atlas ~= nil and #init_errors == 0, "Boot sim failed: " .. table.concat(init_errors, "; "))\nprint("PASS_BOOT_SIM")\n'
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as tf_b:
        tf_b.write(sim_header + "\n" + bundle_src + tail)
        tf_b_path = tf_b.name
    try:
        r = subprocess.run([luau_bin, tf_b_path], capture_output=True, text=True, timeout=30)
        if r.returncode != 0 or "PASS_BOOT_SIM" not in r.stdout:
            print(f"[FAIL] dist/script.luau full boot simulation failed:\n{r.stdout}\n{r.stderr}", file=sys.stderr)
            return False
    finally:
        os.unlink(tf_b_path)
    print("[PASS] dist/script.luau full live-boot simulation passed (0 init warnings)")
    return True


def execute_harness(args, root: str, luau_bin: str, pre_files: dict[str, str]) -> int:
    lua_harness = (
        "local FILES = {\n"
        + "\n".join(f"  [{json.dumps(k)}] = {lua_long_str(v)}," for k, v in pre_files.items())
        + "\n}\n"
        + r'''
local VFS = { ["atlas/"] = true }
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

Vector3 = {
    new = function(x, y, z)
        return setmetatable({ X = x, Y = y, Z = z }, {
            __add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
            __sub = function(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
            __mul = function(a, b) return Vector3.new(a.X * b, a.Y * b, a.Z * b) end,
        })
    end
}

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
    for k, v in s:gmatch('"([^"]+)":%s*true') do out[k] = true end
    for k, v in s:gmatch('"([^"]+)":%s*false') do out[k] = false end
    for k, v in s:gmatch('"([^"]+)":%s*(-?%d+%.?%d*)') do out[k] = tonumber(v) end
    return out
end

local guid_n = 0
local MockHttp = {
    JSONEncode = function(_, t) return json_encode(t) end,
    JSONDecode = function(_, s) return json_decode(s) end,
    GenerateGUID = function() guid_n += 1; return "ABCD-1234-EF56-" .. tostring(guid_n) end,
}

local function make_part(pos)
    return { Position = pos, IsA = function(_, c) return c == "BasePart" end }
end
local MockScreenGui = {
    FindFirstChild = function(_, name)
        if name == "NPC" or name == "MinigameLayer" then return { Name = name } end
        return nil
    end,
}
local MockPlayer = {
    Name = "Tester",
    UserId = 1,
    CoreStats = { Honey = { Value = 5000 } },
    PlayerGui = {
        FindFirstChild = function(_, name)
            if name == "ScreenGui" then return MockScreenGui end
            return nil
        end,
    },
}
local MockState = {
    Active = true, ActiveConfig = "default", SelectedConfig = "default",
    Context = {},
    FieldName = "Dandelion Field",
    Humanoid = {},
    Root = make_part(Vector3.new(0, 5, 0)),
    Notify = function() end,
    Console = {
        Log = function() end, Warn = function() end, Error = function() end, Status = function() end,
        GetRecentLines = function() return { "[12:00:00] [Info] Farming Pine Tree" } end,
    },
}

local mock_now = 1700000000
local toy_button_calls = {}
local npc_button_calls = {}
local dialog_calls = 0
local quest_claimed = false
local planter_collect_calls = {}
local active_cmd_calls = {}
local quest_done_notices = {}
local field_set_calls = {}

local mock_sprout_obj = {
    Name = "Sprout Summoner",
    FindFirstChild = function(_, child) if child == "Platform" then return make_part(Vector3.new(10, 5, 20)) end return nil end,
}
local mock_clock_obj = {
    Name = "Wealth Clock",
    FindFirstChild = function(_, child) if child == "Platform" then return make_part(Vector3.new(0, 5, 0)) end return nil end,
}
local mock_black_bear = {
    Name = "Black Bear",
    FindFirstChild = function(_, child) if child == "Platform" then return make_part(Vector3.new(-250, 5, 290)) end return nil end,
}

local mock_zones = {
    ["Dandelion Field"] = make_part(Vector3.new(-30, 4, 220)),
    ["Pine Tree Forest"] = make_part(Vector3.new(-320, 68, -180)),
    ["Clover Field"] = make_part(Vector3.new(150, 34, 190)),
    ["Rose Field"] = make_part(Vector3.new(-325, 20, 130)),
    ["Stump Field"] = make_part(Vector3.new(425, 96, -175)),
    ["Coconut Field"] = make_part(Vector3.new(-250, 72, 465)),
    ["Mountain Top Field"] = make_part(Vector3.new(75, 176, -165)),
}

local hide_ws_folder = nil
workspace = {
    GetServerTimeNow = function() return mock_now end,
    FindFirstChild = function(_, name)
        if name == hide_ws_folder then return nil end
        if name == "Toys" then
            return {
                FindFirstChild = function(_, tname)
                    if tname == "Sprout Summoner" then return mock_sprout_obj end
                    if tname == "Wealth Clock" then return mock_clock_obj end
                    if tname == "Supreme Star Amulet Generator" then return { Name = tname } end
                    return nil
                end,
            }
        elseif name == "NPCs" then
            return {
                FindFirstChild = function(_, n)
                    if n == "Black Bear" then return mock_black_bear end
                    return nil
                end,
            }
        elseif name == "FlowerZones" then
            return {
                FindFirstChild = function(_, f) return mock_zones[f] end,
            }
        elseif name == "MonsterSpawners" or name == "Honeycombs" then
            return { FindFirstChild = function() return {} end }
        elseif name == "Monsters" then
            return { GetChildren = function() return {} end }
        end
        return nil
    end,
}

local mock_planters_list = {}
local function mock_local_planters()
    return mock_planters_list
end
local mock_mm_game = nil
local function mock_mm_manager()
    local _unused = 1
    return mock_mm_game
end

local mob_ready_map = {}
local registered_tasks = {}
local MockManager
MockManager = {
    EnabledTasks = {},
    Add = function(name, fn) registered_tasks[name] = fn end,
    Cancel = function(name, val) MockManager.EnabledTasks[name] = val or nil end,
}

local mock_quests_state = { List = {}, Priority = {}, Planters = {}, Puffshrooms = {} }
local remotes_required = false
local MODS
MODS = {
    ["@s/types"] = {},
    ["@s/state"] = MockState,
    ["@s/core/manager"] = MockManager,
    ["@s/core/tasks"] = { Add = function() end, Cancel = function() end, Get = function() return nil end },
    ["@s/services"] = {
        HttpService = MockHttp,
        LocalPlayer = MockPlayer,
        StarterGui = { SetCore = function() end },
        ReplicatedStorage = {
            Badges = {},
            LocalNectarCondenser = {},
            HoneycombTools = {},
            LocalPuffshrooms = {},
            StickerStack = {},
            RBCUpgrades = {},
            ShopTools = { CyclingShopTools = {} },
            Gui = {
                MemoryMatchGui = { MemoryMatchGuiTile = {} },
                QuestMenu = { QuestMenuData = {} },
                RewardsPopUp = {},
                WindShrineGui = {},
                RoboBearGui = {},
            },
        },
        WaitWhile = function() return true end,
    },
    ["@s/movement"] = { Move = function() return true end },
    ["@s/movement/walk"] = { WalkTo = function() return true end },
    ["@s/movement/shops"] = {
        TreatShop = Vector3.new(-230, 5, 89),
        BasicEggShop = Vector3.new(-140, 2, 240),
        RoyalJellyShop = Vector3.new(-298, 52, 68),
        DapperBeequipShop = Vector3.new(504, 139, -366),
        MasterRoomShop = Vector3.new(-487, 70, 1),
        DigitalBeeShop = Vector3.new(-473, 61, 111),
    },
    ["@s/features/equipment"] = { Equip = function() return true end },
    ["@s/listeners/events/rbc"] = function() end,
    ["@s/listeners/state"] = {
        Items = {
            Sprout = {}, Field = {}, Snowbear = {}, WindyMob = {},
            PartyCog = {}, PartyCogTurret = {}, PartyMech = {}, PartyMegaMech = {},
            GoldCog = {}, Cog = {}, CogTurret = {}, Mech = {}, MegaMech = {},
        },
        List = {},
    },
    ["@s/listeners/functions/duped"] = function() end,
    ["@s/listeners/functions/marks"] = function() end,
    ["@s/listeners/functions/blooms"] = function() end,
    ["@s/listeners/functions/rbc_mobs"] = function() end,
    ["@s/movement/field"] = {
        AllFields = { "Sunflower Field", "Dandelion Field", "Pine Tree Forest", "Rose Field", "Spider Field", "Clover Field", "Stump Field" },
        FieldNames = {
            ["Sunflower Field"] = true, ["Dandelion Field"] = true, ["Pine Tree Forest"] = true, ["Rose Field"] = true,
            ["Spider Field"] = true, ["Clover Field"] = true, ["Stump Field"] = true,
            ["Pine Tree"] = true,
        },
        Find = function(pos)
            if pos and pos.X == -30 then return "Dandelion Field" end
            if pos and pos.X == -320 then return "Pine Tree Forest" end
            return nil
        end,
        Set = function(name)
            MockState.FieldName = name
            table.insert(field_set_calls, name)
        end,
    },
    ["@s/utils/autoload"] = { Redirect = function() return true, nil end },
    ["@s/movement/tween"] = {
        TweenTo = function() return true end,
        GlideTo = function() return true end,
        HoldAt = function() return true end,
        ReleaseGlide = function() end,
        WrapAngle = function(a) return (a + math.pi) % (math.pi * 2) - math.pi end,
        LookYaw = function(dx, dz) return math.atan2(-dx, -dz) end,
        StepYaw = function(_, target) return target end,
        ShouldAutoRotate = function() return true end,
        WaitVisualStep = function()
            local rs = MODS["@s/services"] and MODS["@s/services"].RunService
            local sig = rs and (rs.PreRender or rs.RenderStepped or rs.Heartbeat)
            if sig and type(sig.Wait) == "function" then
                local dt = sig:Wait()
                if type(dt) == "number" and dt > 0 then return dt end
            end
            return 1 / 60
        end,
    },
    ["@s/remotes/secure_call"] = function(fn, _, ...) return fn(...) end,
    ["@s/tasks/main/2.menus"] = {
        Dialog = { ButtonOverlay = { MouseButton1Click = {} } },
        DoDialog = function() dialog_calls += 1; quest_claimed = true; return true end,
    },
    ["@s/features/quests"] = {
        State = mock_quests_state,
        Refresh = function() end,
    },
}

local MOCK_REMOTES = {
    SecureCall = function(fn, _, ...) return fn(...) end,
    Cache = function()
        return {
            HiveBalloon = { Pollen = 125000, LastDecayUpdate = mock_now, PollenReached = 125000 },
            ToyTimes = { Samovar = mock_now - 600 },
            MonsterTimes = {},
            Honeycomb = {},
            Stickers = { BookSize = 32, Book = { [1] = { 1 }, [2] = { 2 } }, Stack = { IDs = { 1, 2, 3 } } },
            Beequips = { { T = "Elf Cap" }, { T = "Icicles" } },
            Quests = {
                Active = if quest_claimed then {} else {
                    { Name = "Sunflower Start", StartValues = { 0 } },
                },
            },
            Eggs = { Ticket = 42, Stinger = 15, RedDrive = 2, BlueDrive = 3, PlasticPlanter = 1, CandyPlanter = 1 },
        }
    end,
    GetBuffInfo = function(name)
        if name == "Comforting Nectar" then return mock_now - 3600, 1 end
        return nil, nil
    end,
    GetBuffTile = function(name)
        if name == "Comforting Nectar" then
            return { TimerStart = mock_now - 3600, TimerDur = 46800, Combo = 1 }
        end
        return nil
    end,
    GetMobCooldown = function(spawner)
        if mob_ready_map[spawner] then return 0 end
        return 120
    end,
    IsMobReady = function(spawner)
        return mob_ready_map[spawner] == true
    end,
    Button = function(kind, is_text, player, obj)
        if kind == "Toys" then
            table.insert(toy_button_calls, { kind = kind, is_text = is_text, player = player, obj = obj })
            if is_text then
                if obj == mock_clock_obj then
                    return "Use the Wealth Clock (00:30:00)", "Red", true, true
                end
                return "Use the Sprout Summoner", nil, false, true
            end
        elseif kind == "NPCs" then
            table.insert(npc_button_calls, { kind = kind, is_text = is_text, player = player, obj = obj })
        end
        return nil
    end,
    Event = {
        PlanterModelCollect = function(actor_id)
            table.insert(planter_collect_calls, actor_id)
            for _, p in ipairs(mock_planters_list) do
                if p.ActorID == actor_id then p.Collected = true end
            end
        end,
        PlayerActivesCommand = function(data)
            table.insert(active_cmd_calls, data.Name)
        end,
    },
    LocalPlanters = mock_local_planters,
    MemoryMatchManager = mock_mm_manager,
    QuestData = {
        ["Sunflower Start"] = { Name = "Sunflower Start", DisplayName = "Sunflower Start", NPC = "Black Bear", Tasks = { {} } },
    },
    NPCData = { ["Black Bear"] = {} },
    Collectors = { Scoop = {} },
    StickerTypes = { [1] = {} },
    QuestProgress = function()
        return { { 1, 100 } }
    end,
    HealthIssues = {},
    Events = { ServerOfferReward = {} },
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

load_mod("build_title", "@s/build_title")
local Config = load_mod("core/config", "@s/core/config")
load_mod("library/features/camera_comfort", "@s/library/features/camera_comfort")
local Utils = load_mod("utils/config", "@s/utils/config")
local requests, response = {}, { StatusCode = 204 }
function request(data)
    table.insert(requests, data)
    return response
end
local Integrations = load_mod("integrations/init", "@s/integrations")
load_mod("utils/format", "@s/utils/format")
local Webhook = load_mod("integrations/webhook", "@s/integrations/webhook")
load_mod("integrations/dashboard", "@s/integrations/dashboard")
load_mod("utils/hive_cells", "@s/utils/hive_cells")
load_mod("utils/token_telemetry", "@s/utils/token_telemetry")
load_mod("utils/token_scorer", "@s/utils/token_scorer")
-- Spy on NotifyQuestDone
local orig_nqd = Webhook.NotifyQuestDone
Webhook.NotifyQuestDone = function(npc, title)
    table.insert(quest_done_notices, { title = title, npc = npc })
    return orig_nqd(npc, title)
end
local Diagnostics = load_mod("remotes/diagnostics", "@s/remotes/diagnostics")
local MemoryMatch = load_mod("features/memory_match", "@s/features/memory_match")
load_mod("utils/constants/bees", "@s/utils/constants/bees")
load_mod("features/wind_shrine", "@s/features/wind_shrine")
load_mod("features/stickers", "@s/features/stickers")
load_mod("features/beequips", "@s/features/beequips")
load_mod("features/hive", "@s/features/hive")
load_mod("features/progression", "@s/features/progression")
load_mod("features/rbc", "@s/features/rbc")
load_mod("features/boss_loot", "@s/features/boss_loot")
load_mod("features/combat_kite", "@s/features/combat_kite")
local CombatMod = load_mod("tasks/main/18.combat", "@s/tasks/main/18.combat")
local QuestsMod = load_mod("tasks/main/20.quests", "@s/tasks/main/20.quests")
local PlantersMod = load_mod("tasks/main/22.planters", "@s/tasks/main/22.planters")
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
                    { Kind = "switch", ID = "webhook_stickers", Default = true },
                    { Kind = "switch", ID = "webhook_beequips", Default = true },
                    { Kind = "switch", ID = "webhook_dappershop", Default = true },
                    { Kind = "switch", ID = "webhook_console", Default = true },
                    { Kind = "dropdown", ID = "memorymatch_bl_Basic", Default = {} },
                    { Kind = "switch", ID = "toys_enabled", Default = false },
                    { Kind = "switch", ID = "sprout_summoner", Default = false },
                    { Kind = "switch", ID = "wealth_clock", Default = false },
                    { Kind = "switch", ID = "planters_enabled", Default = false },
                    { Kind = "dropdown", ID = "planters_method", Default = "Manual" },
                    { Kind = "switch", ID = "planters_manual_planter1_harvest", Default = true },
                    { Kind = "switch", ID = "planters_manual_planter1_plant", Default = true },
                    { Kind = "switch", ID = "planters_manual_planter1_ignore_smoking", Default = false },
                    { Kind = "dropdown", ID = "planters_manual_planter1_planter", Default = "Plastic Planter" },
                    { Kind = "dropdown", ID = "planters_manual_planter1_field1", Default = "Pine Tree Forest" },
                    { Kind = "switch", ID = "planters_manual_planter1_harvest_at_percentage", Default = true },
                    { Kind = "slider", ID = "planters_manual_planter1_harvest_at", Min = 1, Max = 100, Default = 100 },
                    { Kind = "switch", ID = "quest_enabled", Default = false },
                    { Kind = "dropdown", ID = "quest_claim", Default = {} },
                    { Kind = "dropdown", ID = "quest_best_red_field", Default = "Rose Field" },
                    { Kind = "switch", ID = "ladybug", Default = false },
                    { Kind = "switch", ID = "snail", Default = false },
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

-- Test 8: Webhook status fields
local wf = Webhook.BuildStatusFields(600, 1200000)
local wnames = {}
for _, f in ipairs(wf) do wnames[f.name] = f.value end
assert(wnames["Balloon Pollen"] == "125k", "Expected Balloon Pollen '125k', got: " .. tostring(wnames["Balloon Pollen"]))
assert(wnames["Nectars"] == "Comforting: 50%", "Expected Nectars 'Comforting: 50%', got: " .. tostring(wnames["Nectars"]))
assert(wnames["Items"] and wnames["Items"]:find("Tickets", 1, true), "Missing Items field")
assert(wnames["Digital Bee Drives"] and wnames["Digital Bee Drives"]:find("Red: 2", 1, true), "Missing Drives field")
assert(wnames["Stickers"] == "Book: 2/32 | Stack: 3", "Unexpected Stickers field: " .. tostring(wnames["Stickers"]))
assert(wnames["Beequips"] == "Stored: 2", "Unexpected Beequips field: " .. tostring(wnames["Beequips"]))
assert(wnames["Samovar"] and not wnames["Dapper Shop"], "Samovar usage must not be presented as shop data")
assert(wnames["Console"] and wnames["Console"]:find("Farming Pine Tree", 1, true), "Missing Console field")

-- Test 9: Diagnostics.Run() healthy 10/10 PASS & degraded FAIL detection
local old_debug = debug
debug = setmetatable({
    getupvalue = function(fn, idx)
        if fn == mock_local_planters and idx == 1 then return mock_planters_list end
        if fn == mock_mm_manager and idx == 2 then return mock_mm_game end
        return nil
    end,
}, { __index = old_debug })
function getconnections() return {} end
function hookfunction() end
function getrenv() return {} end
function getthreadidentity() return 8 end
function setthreadidentity() end

local diag_ok = Diagnostics.Run()
assert(diag_ok.Total == 14 and diag_ok.Passed == 14 and diag_ok.Failed == 0,
    "Expected 14/14 PASS diagnostics, got " .. tostring(diag_ok.Passed) .. "/" .. tostring(diag_ok.Total) .. "\n" .. diag_ok.Text)
MOCK_REMOTES.IsHiveViewActive = function() return true end
local diag_hv = Diagnostics.Run()
MOCK_REMOTES.IsHiveViewActive = nil
assert(diag_hv.Total == 14 and diag_hv.Warned >= 1 and diag_hv.Text:find("HiveView Anti-Cheat", 1, true),
    "Diagnostics did not warn when HiveView is active")
hide_ws_folder = "FlowerZones"
local diag_bad = Diagnostics.Run()
hide_ws_folder = nil
assert(diag_bad.Failed >= 1 and diag_bad.Text:find("FlowerZones", 1, true), "Diagnostics did not flag missing FlowerZones")

-- Test 10: Auto Toys passes (Player, obj), uses real "Sprout Summoner", skips "Red"/disabled cooldowns
Config.Set("toys_enabled", true, true)
Config.Set("wealth_clock", true, true)
Config.Set("sprout_summoner", true, true)
toy_button_calls = {}
registered_tasks.toys(MockState.Context)
local activated_sprout, activated_clock = false, false
for _, c in ipairs(toy_button_calls) do
    assert(c.kind == "Toys" and c.player == MockPlayer and type(c.obj) == "table", "Invalid Toys Button args")
    if not c.is_text and c.obj == mock_sprout_obj then activated_sprout = true end
    if not c.is_text and c.obj == mock_clock_obj then activated_clock = true end
end
assert(activated_sprout and not activated_clock, "Auto Toys activation or cooldown check failed")

-- Test 11-12: Planters Engine — harvests 100% planter via PlanterModelCollect, then plants via PlayerActivesCommand
Config.Set("planters_enabled", true, true)
Config.Set("planters_manual_planter2_planter", "Candy Planter", true)
Config.Set("planters_manual_planter2_field1", "Dandelion Field", true)
Config.Set("planters_manual_planter2_harvest", true, true)
Config.Set("planters_manual_planter2_harvest_at_percentage", true, true)
Config.Set("planters_manual_planter2_harvest_at", 100, true)
mock_planters_list = {
    { ActorID = 77, Type = "Candy", Active = true, Collected = false, GrowthPercent = 1.0, Pos = Vector3.new(-30, 4, 220) },
}
planter_collect_calls = {}
active_cmd_calls = {}
registered_tasks.planters(MockState.Context)
assert(planter_collect_calls[1] == 77, "Planters failed to call PlanterModelCollect(77)")
assert(active_cmd_calls[1] == "Plastic Planter", "Planters failed to plant Plastic Planter, got: " .. tostring(active_cmd_calls[1]))
assert(PlantersMod.PlanterDisplayToKey["The Planter Of Plenty"] == "Plenty", "Plenty key mismatch")
assert(not PlantersMod.ShouldHarvest({ Type = "Plastic", Pos = Vector3.new(-30, 4, 220), GrowthPercent = 1 }, "Manual"),
    "An unconfigured field must not inherit the first slot's harvest rule")
Config.Set("planters_manual_planter2_harvest", false, true)
assert(not PlantersMod.ShouldHarvest(mock_planters_list[1], "Manual"), "List order overrode disabled slot")
assert(not PlantersMod.ShouldHarvest(mock_planters_list[1], "Unknown"), "Invalid method must not harvest")
mock_planters_list = nil
active_cmd_calls = {}
registered_tasks.planters(MockState.Context)
assert(#active_cmd_calls == 0, "Missing planter data must not be treated as empty")
mock_planters_list = {}

-- A partial cycle keeps its thresholds and never refills the first slot early.
Config.Values.planters_method = "Cycles"
Config.Values.planters_cycles_cycle2_planter1 = "Candy Planter"
Config.Values.planters_cycles_cycle2_field1 = "Dandelion Field"
Config.Values.planters_cycles_cycle2_planter2 = "Paper Planter"
Config.Values.planters_cycles_cycle2_field2 = "Pine Tree Forest"
Config.Values.planters_cycles_cycle2_harvest_at_percentage = true
Config.Values.planters_cycles_cycle4_planter1 = "Plastic Planter"
Config.Values.planters_cycles_cycle4_field1 = "Pine Tree Forest"
mock_planters_list = {
    { ActorID = 81, Type = "Paper", GrowthPercent = 0.5, Pos = Vector3.new(-320, 68, -180) },
    { ActorID = 82, Type = "Candy", GrowthPercent = 1, Pos = Vector3.new(-30, 4, 220) },
}
planter_collect_calls = {}
registered_tasks.planters(MockState.Context)
assert(#active_cmd_calls == 0 and planter_collect_calls[1] == 82 and #planter_collect_calls == 1)
mock_planters_list[1].GrowthPercent = 1
registered_tasks.planters(MockState.Context)
assert(planter_collect_calls[2] == 81 and active_cmd_calls[1] == "Plastic Planter", "Cycle did not skip blank slots")
mock_planters_list = {}

-- Test 13-14: Quests Runner — ResolveQuestField, auto-claim via Button("NPCs", false, Player, npc) + DoDialog + NotifyQuestDone
assert(QuestsMod.ResolveQuestField({ Type = "Farm", Color = "Red", Title = "T", Description = "D" }) == "Rose Field")
assert(QuestsMod.IsQuestComplete({ { 1, 100 }, { 1.2, 50 } }) == true)
assert(QuestsMod.IsQuestComplete({ { 0.5, 100 } }) == false)
Config.Set("quest_enabled", true, true)
Config.Set("quest_claim", { ["Black Bear"] = true }, true)
npc_button_calls = {}
dialog_calls = 0
quest_done_notices = {}
registered_tasks.quests(MockState.Context)
assert(#npc_button_calls == 1 and npc_button_calls[1].player == MockPlayer and npc_button_calls[1].obj == mock_black_bear,
    "Quests failed to interact with Black Bear via Remotes.Button('NPCs', false, Player, npc)")
assert(dialog_calls == 1, "Quests failed to run DoDialog()")
assert(#quest_done_notices == 1 and quest_done_notices[1].npc == "Black Bear"
    and quest_done_notices[1].title == "Sunflower Start", "Quests failed to fire NotifyQuestDone")
quest_claimed = false
MODS["@s/tasks/main/2.menus"].DoDialog = function() return true end
registered_tasks.quests(MockState.Context)
assert(#quest_done_notices == 1, "Quest still active after dialog generated a false notification")
MODS["@s/tasks/main/2.menus"].DoDialog = function() error("dialog unavailable") end
registered_tasks.quests(MockState.Context)
assert(#quest_done_notices == 1, "Dialog failure generated a false notification")

-- Test 15: Combat Runner — Stump Snail training & Bug Run ready check
assert(#CombatMod.BugRunList == 16, "Expected 16 bug run spawners")
Config.Set("snail", true, true)
mob_ready_map["StumpSnail"] = true
field_set_calls = {}
local combat_res = registered_tasks.combat(MockState.Context)
assert(combat_res == "farm" and MockState.FieldName == "Stump Field", "Combat Stump Snail training failed")
mob_ready_map["StumpSnail"] = false

-- Test 16-17: MemoryMatch pair-click & non-infinite-loop check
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

'''
        + (Path(root) / "tests" / "regressions.luau").read_text(encoding="utf-8")
        + "\n" + (Path(root) / "tests" / "ui_audit.luau").read_text(encoding="utf-8")
        + "\n" + (Path(root) / "tests" / "route_checks.luau").read_text(encoding="utf-8")
        + "\n" + (Path(root) / "tests" / "camera_checks.luau").read_text(encoding="utf-8")
    )

    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as tf:
        tf.write(lua_harness)
        tf_path = tf.name
    try:
        r = subprocess.run([luau_bin, tf_path], capture_output=True, encoding="utf-8", timeout=30)
        for line in r.stdout.splitlines():
            if not line.startswith(("CONTROL\t", "WIDGET\t")):
                print(line)
        if r.stderr.strip():
            print("LUAU STDERR:", r.stderr.strip(), file=sys.stderr)
        if r.returncode != 0 or "PASS_UNITS" not in r.stdout or "PASS_UI" not in r.stdout:
            return 1
        if args.controls or args.matrix:
            import feature_audit
            feature_audit.report(Path(root) / "src", r.stdout, write_matrix=args.matrix)
    finally:
        os.unlink(tf_path)

    print("[PASS] Offline unit tests only" if args.units_only else "[ALL PASS] atlasbss-clean verification succeeded")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
