#!/usr/bin/env python3
"""Standalone Luau bundler for atlasbss-improved (no Lune/Darklua required).

Resolves all `@s/...` string requires starting from `src/main.luau` into a
single self-contained Luau script suitable for execution via `loadstring(...)()`.
Leaves native Roblox `require(Instance)` calls untouched.

By default, uses `luau-ast` to perform AST-exact stripping of all Luau type
annotations (`type`, `export type`, `read`, `index<>`, `typeof()`, `: Type`,
`:: Type`, `<T>`) and lowers `const` -> `local` so the generated bundle runs on
both bleeding-edge and older Roblox executor Luau compilers.
"""

import argparse
import fnmatch
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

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
-- Bundled from auditable src/ via scripts/bundle.py (hardened atlasbss-clean, type & const stripped)
"""

RUNTIME_PRELUDE = """local __ATLAS_NIL = newproxy and newproxy(false) or {}
local __ATLAS_CACHE = {}
local __ATLAS_MODS = {}

local function __ATLAS_NOOP()
	return nil
end

local function __ATLAS_REQUIRE(id)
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


def find_luau_ast(explicit: str | None = None) -> str | None:
    candidates = [
        explicit,
        os.environ.get("LUAU_AST"),
        shutil.which("luau-ast.exe" if os.name == "nt" else "luau-ast"),
        r"d:\REA\Deobfuscator-Luraph-V15-improved\bin\luau-ast.exe",
    ]
    for c in candidates:
        if c and os.path.isfile(c):
            return c
    return None


def _build_line_offsets(raw_bytes: bytes) -> list[int]:
    offs = [0]
    pos = 0
    while True:
        nl = raw_bytes.find(b"\n", pos)
        if nl == -1:
            break
        offs.append(nl + 1)
        pos = nl + 1
    return offs


def _loc_to_span(loc_str: str, line_offs: list[int]) -> tuple[int, int]:
    a, b = loc_str.split(" - ")
    l1, c1 = map(int, a.split(","))
    l2, c2 = map(int, b.split(","))
    return line_offs[l1] + c1, line_offs[l2] + c2


def strip_luau_types_and_const(raw_bytes: bytes, luau_ast_path: str) -> bytes:
    """AST-exact strip of all Luau types/casts/generics and `const` -> `local`."""
    with tempfile.NamedTemporaryFile("wb", suffix=".luau", delete=False) as tf:
        tf.write(raw_bytes)
        tmp_path = tf.name
    try:
        res = subprocess.run([luau_ast_path, tmp_path], capture_output=True)
        if res.returncode != 0:
            raise RuntimeError(
                f"luau-ast parse failed before stripping:\n{res.stderr.decode('utf-8', errors='replace')[:800]}"
            )
    finally:
        if os.path.exists(tmp_path):
            os.unlink(tmp_path)

    ast = json.loads(res.stdout.decode("latin-1"), strict=False)
    line_offs = _build_line_offsets(raw_bytes)
    edits: list[tuple[int, int, bytes]] = []

    def max_loc_end(node) -> int:
        best = -1
        if isinstance(node, dict):
            loc = node.get("location")
            if isinstance(loc, str):
                _, e = _loc_to_span(loc, line_offs)
                if e > best:
                    best = e
            for v in node.values():
                m = max_loc_end(v)
                if m > best:
                    best = m
        elif isinstance(node, list):
            for x in node:
                m = max_loc_end(x)
                if m > best:
                    best = m
        return best

    def scan_back_to_colon(pos: int) -> int:
        i = pos - 1
        while i >= 0 and raw_bytes[i : i + 1] in (b" ", b"\t", b"\r", b"\n"):
            i -= 1
        if i >= 0 and raw_bytes[i : i + 1] == b":":
            return i
        raise RuntimeError(f"Expected ':' before offset {pos}, found {raw_bytes[max(0, i - 10):pos + 10]!r}")

    def find_generics_span(fn_start: int, search_limit: int) -> tuple[int, int] | None:
        i = fn_start
        while i < search_limit:
            ch = raw_bytes[i : i + 1]
            if ch == b"<":
                depth = 1
                j = i + 1
                while j < search_limit and depth > 0:
                    c = raw_bytes[j : j + 1]
                    if c == b"<":
                        depth += 1
                    elif c == b">":
                        depth -= 1
                    j += 1
                return (i, j)
            elif ch == b"(":
                return None
            i += 1
        return None

    def walk(node):
        if isinstance(node, list):
            for x in node:
                walk(x)
            return
        if not isinstance(node, dict):
            return

        t = node.get("type")

        # 1. Remove entire type alias / type function statements (preserving line count)
        if t in ("AstStatTypeAlias", "AstStatTypeFunction"):
            s, e = _loc_to_span(node["location"], line_offs)
            e = max(e, max_loc_end(node))
            nl_count = raw_bytes[s:e].count(b"\n")
            edits.append((s, e, b"\n" * nl_count))
            return

        # 2. Lower `const` -> `local` for universal Roblox executor compatibility
        if t == "AstStatLocal":
            vs = node.get("vars") or []
            if vs and vs[0].get("isConst"):
                s, _ = _loc_to_span(node["location"], line_offs)
                if raw_bytes[s : s + 5] != b"const":
                    raise RuntimeError(f"Expected 'const' at byte {s}, found {raw_bytes[s:s+12]!r}")
                edits.append((s, s + 5, b"local"))
        elif t == "AstStatLocalFunction":
            nm = node.get("name") or {}
            if nm.get("isConst"):
                s, _ = _loc_to_span(node["location"], line_offs)
                if raw_bytes[s : s + 5] != b"const":
                    raise RuntimeError(f"Expected 'const' at byte {s}, found {raw_bytes[s:s+12]!r}")
                edits.append((s, s + 5, b"local"))

        # 3. Strip AstLocal type annotations (`local x: T`, `function(a: T)`, `for k: T`)
        if t == "AstLocal" and node.get("luauType") is not None:
            _, vs_end = _loc_to_span(node["location"], line_offs)
            ty_end = max_loc_end(node["luauType"])
            nl_count = raw_bytes[vs_end:ty_end].count(b"\n")
            edits.append((vs_end, ty_end, b"\n" * nl_count))

        # 4. Strip function generics, varargAnnotation, returnAnnotation
        if t == "AstExprFunction":
            fn_s, fn_e = _loc_to_span(node["location"], line_offs)
            if node.get("generics") or node.get("genericPacks"):
                gspan = find_generics_span(fn_s, fn_e)
                if gspan:
                    edits.append((gspan[0], gspan[1], b""))
            va = node.get("varargAnnotation")
            if va is not None:
                va_s, _ = _loc_to_span(va["location"], line_offs)
                va_e = max_loc_end(va)
                col_pos = scan_back_to_colon(va_s)
                nl_count = raw_bytes[col_pos:va_e].count(b"\n")
                edits.append((col_pos, va_e, b"\n" * nl_count))
            ra = node.get("returnAnnotation")
            if ra is not None:
                ra_s, _ = _loc_to_span(ra["location"], line_offs)
                ra_e = max_loc_end(ra)
                col_pos = scan_back_to_colon(ra_s)
                nl_count = raw_bytes[col_pos:ra_e].count(b"\n")
                edits.append((col_pos, ra_e, b"\n" * nl_count))

        # 5. Strip type assertions (`expr :: Type` -> `expr`)
        if t == "AstExprTypeAssertion":
            _, expr_end = _loc_to_span(node["expr"]["location"], line_offs)
            node_end = max(_loc_to_span(node["location"], line_offs)[1], max_loc_end(node["annotation"]))
            nl_count = raw_bytes[expr_end:node_end].count(b"\n")
            edits.append((expr_end, node_end, b"\n" * nl_count))
            walk(node["expr"])
            return

        for k, v in node.items():
            if k in ("luauType", "returnAnnotation", "varargAnnotation", "annotation", "generics", "genericPacks"):
                continue
            walk(v)

    walk(ast["root"])

    edits.sort(key=lambda e: (e[0], -e[1]))
    filtered = []
    last_end = -1
    for s, e, rep in edits:
        if s < last_end:
            if e > last_end:
                raise RuntimeError(f"Overlapping AST strip spans: ({s}, {e}) vs {last_end}")
            continue
        filtered.append((s, e, rep))
        last_end = e

    out = bytearray()
    cur = 0
    for s, e, rep in filtered:
        out.extend(raw_bytes[cur:s])
        out.extend(rep)
        cur = e
    out.extend(raw_bytes[cur:])
    return bytes(out)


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


def bundle(
    repo_root: str,
    out_path: str,
    dev_mode: bool = False,
    luau_ast_path: str | None = None,
    strip: bool = True,
) -> dict:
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
    raw_bytes = full_text.encode("utf-8")

    if strip:
        ast_bin = find_luau_ast(luau_ast_path)
        if not ast_bin:
            raise FileNotFoundError(
                "Could not locate luau-ast for type & const stripping; pass --luau-ast or set LUAU_AST"
            )
        raw_bytes = strip_luau_types_and_const(raw_bytes, ast_bin)

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    with open(out_path, "wb") as f:
        f.write(raw_bytes)

    return {
        "output": os.path.abspath(out_path),
        "mode": "dev" if dev_mode else "prod",
        "modules": len(visited) + 1,  # +1 for @s/types
        "bytes": len(raw_bytes),
        "lines": raw_bytes.count(b"\n"),
        "sha256": hashlib.sha256(raw_bytes).hexdigest(),
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Bundle atlasbss-improved src/ into a single Luau file")
    ap.add_argument("--root", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))), help="Repo root")
    ap.add_argument("--luau-ast", "--verify-ast", dest="luau_ast", help="Path to luau-ast / luau-ast.exe")
    ap.add_argument("--no-strip", action="store_true", help="Skip stripping Luau types and const keywords")
    args = ap.parse_args()

    ast_bin = find_luau_ast(args.luau_ast)
    dist_dir = os.path.join(args.root, "dist")
    res_prod = bundle(args.root, os.path.join(dist_dir, "script.luau"), dev_mode=False, luau_ast_path=ast_bin, strip=not args.no_strip)
    res_dev = bundle(args.root, os.path.join(dist_dir, "dev.luau"), dev_mode=True, luau_ast_path=ast_bin, strip=not args.no_strip)

    checksums_path = os.path.join(dist_dir, "checksums.txt")
    with open(checksums_path, "w", encoding="utf-8", newline="\n") as f:
        for r in (res_prod, res_dev):
            f.write(f"{r['sha256']}  {os.path.basename(r['output'])}\n")

    for r in (res_prod, res_dev):
        print(f"[OK] {r['mode']:4s} -> {r['output']} | {r['modules']} modules | {r['bytes']:,} B | {r['lines']:,} lines | SHA-256 {r['sha256']}")
        if ast_bin:
            chk = subprocess.run([ast_bin, r["output"]], capture_output=True)
            if chk.returncode != 0:
                print(f"[FAIL] luau-ast failed on {r['output']}:\n{chk.stderr.decode('utf-8', errors='replace')[:800]}", file=sys.stderr)
                return 1
            print(f"[AST PASS] {os.path.basename(r['output'])} parsed cleanly with luau-ast")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
