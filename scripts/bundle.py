#!/usr/bin/env python3
"""Standalone Luau bundler for atlasbss-improved (no Lune/Darklua required).

Resolves all `@s/...` string requires starting from `src/main.luau` into a
single self-contained Luau script suitable for execution via `loadstring(...)()`.
Leaves native Roblox `require(Instance)` calls untouched.
"""

import argparse
import fnmatch
import hashlib
import os
import re
import subprocess
import sys

REQ_RX = re.compile(r"""\brequire\s*\(\s*(["'])(@s/[^"']+)\1\s*\)""")
EXPORT_TYPE_RX = re.compile(r"^([ \t]*)export[ \t]+type\b", re.MULTILINE)
PROD_EXCLUDES = [
    "@s/movement/pathfinding/draw_route",
    "@s/*dev*",
    "@s/**/*dev*",
]

HEADER = """-- Copyright (C) 2026 Chris12089
-- SPDX-License-Identifier: AGPL-3.0-only
-- Licensed strictly under GNU AGPL version 3 (no later version).
-- Provided without warranty; see LICENSE.
-- Bundled from auditable src/ via scripts/bundle.py (hardened atlasbss-improved)
"""

RUNTIME_PRELUDE = """local __ATLAS_NIL = newproxy and newproxy(false) or {}
local __ATLAS_CACHE: { [string]: any } = {}
local __ATLAS_MODS: { [string]: () -> any } = {}

local function __ATLAS_NOOP(): any
	return nil
end

local function __ATLAS_REQUIRE(id: string): any
	local cached = __ATLAS_CACHE[id]
	if cached ~= nil then
		return if cached == __ATLAS_NIL then nil else cached
	end
	local loader = __ATLAS_MODS[id]
	if not loader then
		error(`Atlas bundle missing module: {id}`, 2)
	end
	local result = loader()
	__ATLAS_CACHE[id] = if result == nil then __ATLAS_NIL else result
	return result
end

__ATLAS_MODS["@s/types"] = function()
	return true
end
"""


def is_excluded(alias: str, dev_mode: bool) -> bool:
    if dev_mode:
        return False
    norm = alias.replace("\\", "/")
    if norm == "@s/movement/pathfinding/draw_route":
        return True
    if "dev" in norm.split("/")[-1]:
        return True
    return any(fnmatch.fnmatch(norm, pat) for pat in PROD_EXCLUDES)


def resolve_alias(src_dir: str, alias: str) -> str | None:
    if alias == "@s/types":
        return None
    rel = alias[3:]
    c1 = os.path.join(src_dir, rel + ".luau")
    c2 = os.path.join(src_dir, rel, "init.luau")
    if os.path.isfile(c1):
        return c1
    if os.path.isfile(c2):
        return c2
    raise FileNotFoundError(f"Unresolved @s/ alias: {alias} (checked {c1} and {c2})")


def transform_source(code: str, dev_mode: bool) -> tuple[str, list[str]]:
    deps: list[str] = []

    def repl_req(m: re.Match) -> str:
        alias = m.group(2)
        if is_excluded(alias, dev_mode):
            return "__ATLAS_NOOP()"
        deps.append(alias)
        return f'__ATLAS_REQUIRE("{alias}")'

    out = REQ_RX.sub(repl_req, code)
    out = EXPORT_TYPE_RX.sub(r"\1type", out)
    return out, deps


def bundle(repo_root: str, out_path: str, dev_mode: bool = False) -> dict:
    src_dir = os.path.join(repo_root, "src")
    entry_path = os.path.join(src_dir, "main.luau")
    entry_raw = open(entry_path, "r", encoding="utf-8").read()
    entry_code, queue = transform_source(entry_raw, dev_mode)

    visited: dict[str, str] = {}
    idx = 0
    while idx < len(queue):
        alias = queue[idx]
        idx += 1
        if alias in visited or alias == "@s/types" or is_excluded(alias, dev_mode):
            continue
        mod_path = resolve_alias(src_dir, alias)
        assert mod_path is not None
        raw = open(mod_path, "r", encoding="utf-8").read()
        transformed, sub_deps = transform_source(raw, dev_mode)
        visited[alias] = transformed
        for d in sub_deps:
            if d not in visited:
                queue.append(d)

    parts = [HEADER, RUNTIME_PRELUDE]
    if dev_mode:
        parts.append("_G.dev = true\n")
    else:
        parts.append("if _G.dev == nil then _G.dev = false end\n")

    for alias in sorted(visited):
        body = visited[alias].rstrip()
        if not body:
            body = "return nil"
        parts.append(f'__ATLAS_MODS["{alias}"] = function()\n{body}\nend\n')

    parts.append("-- Entrypoint: src/main.luau\n")
    parts.append(entry_code.rstrip() + "\n")

    full_text = "\n".join(parts)
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    with open(out_path, "w", encoding="utf-8", newline="\n") as f:
        f.write(full_text)

    raw_bytes = full_text.encode("utf-8")
    return {
        "output": os.path.abspath(out_path),
        "mode": "dev" if dev_mode else "prod",
        "modules": len(visited) + 1,  # +1 for @s/types
        "bytes": len(raw_bytes),
        "lines": full_text.count("\n"),
        "sha256": hashlib.sha256(raw_bytes).hexdigest(),
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Bundle atlasbss-improved src/ into a single Luau file")
    ap.add_argument("--root", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))), help="Repo root")
    ap.add_argument("--verify-ast", help="Optional path to luau-ast.exe to validate generated bundles")
    args = ap.parse_args()

    dist_dir = os.path.join(args.root, "dist")
    res_prod = bundle(args.root, os.path.join(dist_dir, "script.luau"), dev_mode=False)
    res_dev = bundle(args.root, os.path.join(dist_dir, "dev.luau"), dev_mode=True)

    checksums_path = os.path.join(dist_dir, "checksums.txt")
    with open(checksums_path, "w", encoding="utf-8", newline="\n") as f:
        for r in (res_prod, res_dev):
            f.write(f"{r['sha256']}  {os.path.basename(r['output'])}\n")

    for r in (res_prod, res_dev):
        print(f"[OK] {r['mode']:4s} -> {r['output']} | {r['modules']} modules | {r['bytes']:,} B | {r['lines']:,} lines | SHA-256 {r['sha256']}")
        if args.verify_ast:
            chk = subprocess.run([args.verify_ast, r["output"]], capture_output=True)
            if chk.returncode != 0:
                print(f"[FAIL] luau-ast failed on {r['output']}:\n{chk.stderr.decode('utf-8', errors='replace')[:800]}", file=sys.stderr)
                return 1
            print(f"[AST PASS] {os.path.basename(r['output'])} parsed cleanly with luau-ast")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
