#!/usr/bin/env python3
"""Reproducible lossless packer and bit-exact verifier for Atlas BSS navmesh data.

Packs `src/movement/pathfinding/mesh_data/waypoints.luau` and
`src/movement/pathfinding/mesh_data/connections.luau` using printable-ASCII
VLQ-64 delta encoding (ASCII 62..125, guaranteed free of `=`, `"`, `'`, and
control characters so `[=[...]=]` long strings are always delimiter-safe).

The packed modules decode on load into the exact runtime table shapes:
  - `waypoints`:   `{ [number]: Vector3 }`
  - `connections`: `{ [number]: { [number]: string } }`

Usage:
  python scripts/pack_navmesh.py             # pack working-tree mesh_data in place
  python scripts/pack_navmesh.py --verify    # bit-exact lossless check vs git HEAD
  python scripts/pack_navmesh.py --verify --bench  # also benchmark parse/compile/decode ms
"""

import argparse
import gzip
import json
import math
import os
import shutil
import statistics
import subprocess
import sys
import tempfile
import time

WP_REL = "src/movement/pathfinding/mesh_data/waypoints.luau"
CN_REL = "src/movement/pathfinding/mesh_data/connections.luau"

VLQ_OFFSET = 62  # ASCII '>' .. '}' (62..125): 64 contiguous printable chars, no '=' or quotes
VLQ_BASE = 32    # 5 payload bits (0..31) + bit 5 (32) continuation flag


def find_bin(explicit: str | None, env_key: str, name: str) -> str:
    candidates = [
        explicit,
        os.environ.get(env_key),
        shutil.which(name),
        os.path.join(r"d:\REA\Deobfuscator-Luraph-V15-improved\bin", name),
    ]
    for c in candidates:
        if c and os.path.isfile(c):
            return c
    raise FileNotFoundError(f"Could not locate {name}; pass explicit path or set {env_key}")


def git_show(repo_root: str, ref: str, rel_path: str) -> str:
    res = subprocess.run(
        ["git", "-C", repo_root, "show", f"{ref}:{rel_path}"],
        capture_output=True,
    )
    if res.returncode != 0:
        raise RuntimeError(
            f"git show {ref}:{rel_path} failed: {res.stderr.decode('utf-8', errors='replace').strip()}"
        )
    return res.stdout.decode("utf-8")


def lua_long_str(s: str) -> str:
    """Wrap arbitrary Luau source in a collision-free long bracket string."""
    for n in range(1, 12):
        eq = "=" * n
        close = f"]{eq}]"
        if close not in s and not s.endswith("]"):
            return f"[{eq}[\n{s}]{eq}]"
    raise RuntimeError("Could not find collision-free Luau long string delimiter")


def zigzag(n: int) -> int:
    return (n * 2) if n >= 0 else (-n * 2 - 1)


def encode_vlq64(values: list[int]) -> str:
    out = bytearray()
    for v in values:
        if v < 0:
            raise ValueError(f"VLQ-64 requires non-negative integer, got {v}")
        while True:
            chunk = v & (VLQ_BASE - 1)
            v >>= 5
            if v > 0:
                out.append(VLQ_OFFSET + (chunk | VLQ_BASE))
            else:
                out.append(VLQ_OFFSET + chunk)
                break
    return out.decode("ascii")


def strip_for_luau(repo_root: str, raw_bytes: bytes, ast_bin: str) -> bytes:
    scripts_dir = os.path.join(repo_root, "scripts")
    if scripts_dir not in sys.path:
        sys.path.insert(0, scripts_dir)
    import bundle as bundler

    return bundler.strip_luau_types_and_const(raw_bytes, ast_bin)


def check_plain_luau(ast_bin: str, raw_bytes: bytes) -> list[tuple[str, str]]:
    with tempfile.NamedTemporaryFile("wb", suffix=".luau", delete=False) as tf:
        tf.write(raw_bytes)
        tmp = tf.name
    try:
        r = subprocess.run([ast_bin, tmp], capture_output=True)
        if r.returncode != 0:
            raise RuntimeError(
                f"luau-ast parse failed:\n{r.stderr.decode('utf-8', errors='replace')[:800]}"
            )
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)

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


def extract_tables(
    repo_root: str,
    wp_src: str,
    cn_src: str,
    luau_bin: str,
    ast_bin: str,
) -> tuple[list[tuple[int, float, float, float]], dict[int, dict[int, str]]]:
    """Evaluate Luau waypoint & connection modules to extract canonical runtime tables."""
    wp_clean = strip_for_luau(repo_root, wp_src.encode("utf-8"), ast_bin).decode("utf-8")
    cn_clean = strip_for_luau(repo_root, cn_src.encode("utf-8"), ast_bin).decode("utf-8")

    harness = f"""
Vector3 = {{
\tnew = function(x, y, z)
\t\treturn {{ X = x, Y = y, Z = z }}
\tend,
}}
local wp_fn, wp_err = loadstring({lua_long_str(wp_clean)})
assert(wp_fn, "waypoints load failed: " .. tostring(wp_err))
local wp = wp_fn()

local cn_fn, cn_err = loadstring({lua_long_str(cn_clean)})
assert(cn_fn, "connections load failed: " .. tostring(cn_err))
local cn = cn_fn()

local wp_ids = {{}}
for id in wp do
\tassert(type(id) == "number" and id == math.floor(id) and id >= 1, "invalid waypoint id: " .. tostring(id))
\ttable.insert(wp_ids, id)
end
table.sort(wp_ids)
print("WP_BEGIN")
for _, id in ipairs(wp_ids) do
\tlocal v = wp[id]
\tprint(string.format("%d %.17g %.17g %.17g", id, v.X, v.Y, v.Z))
end
print("WP_END")

local cn_ids = {{}}
for id in cn do
\tassert(type(id) == "number" and id == math.floor(id) and id >= 1, "invalid connection node id: " .. tostring(id))
\ttable.insert(cn_ids, id)
end
table.sort(cn_ids)
print("CN_BEGIN")
for _, id in ipairs(cn_ids) do
\tlocal row = cn[id]
\tlocal tos = {{}}
\tfor to in row do
\t\tassert(type(to) == "number" and to == math.floor(to) and to >= 1, "invalid target id: " .. tostring(to))
\t\ttable.insert(tos, to)
\tend
\ttable.sort(tos)
\tif #tos == 0 then
\t\tprint(string.format("E %d", id))
\telse
\t\tfor _, to in ipairs(tos) do
\t\t\tlocal lbl = row[to]
\t\t\tassert(type(lbl) == "string", "non-string edge label")
\t\t\tprint(string.format("G %d %d %s", id, to, lbl))
\t\tend
\tend
end
print("CN_END")
"""
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8", newline="\n") as tf:
        tf.write(harness)
        hp = tf.name
    try:
        res = subprocess.run([luau_bin, hp], capture_output=True, text=True)
        if res.returncode != 0:
            raise RuntimeError(f"Luau table extraction failed:\n{res.stderr}\n{res.stdout}")
    finally:
        if os.path.exists(hp):
            os.unlink(hp)

    wps: list[tuple[int, float, float, float]] = []
    edges: dict[int, dict[int, str]] = {}
    mode: str | None = None
    for line in res.stdout.splitlines():
        if line == "WP_BEGIN":
            mode = "WP"
            continue
        if line == "WP_END":
            mode = None
            continue
        if line == "CN_BEGIN":
            mode = "CN"
            continue
        if line == "CN_END":
            mode = None
            continue
        if mode == "WP":
            parts = line.split()
            wps.append((int(parts[0]), float(parts[1]), float(parts[2]), float(parts[3])))
        elif mode == "CN":
            if line.startswith("E "):
                u = int(line.split()[1])
                edges.setdefault(u, {})
            elif line.startswith("G "):
                parts = line.split(" ", 3)
                u = int(parts[1])
                v = int(parts[2])
                lbl = parts[3] if len(parts) > 3 else ""
                edges.setdefault(u, {})[v] = lbl
    return wps, edges


def pack_waypoints(wps: list[tuple[int, float, float, float]]) -> str:
    if not wps:
        return "return {}\n"

    wps_sorted = sorted(wps, key=lambda t: t[0])
    max_id = wps_sorted[-1][0]

    vals: list[int] = []
    float_overrides: list[tuple[int, float, float, float]] = []
    pi = px = py = pz = 0
    for wid, fx, fy, fz in wps_sorted:
        is_int = (
            math.isfinite(fx)
            and math.isfinite(fy)
            and math.isfinite(fz)
            and fx == math.trunc(fx)
            and fy == math.trunc(fy)
            and fz == math.trunc(fz)
        )
        if is_int:
            ix, iy, iz = int(fx), int(fy), int(fz)
        else:
            ix, iy, iz = int(math.floor(fx)), int(math.floor(fy)), int(math.floor(fz))
            float_overrides.append((wid, fx, fy, fz))
        vals.append(wid - pi)
        vals.append(zigzag(ix - px))
        vals.append(zigzag(iy - py))
        vals.append(zigzag(iz - pz))
        pi, px, py, pz = wid, ix, iy, iz

    payload = encode_vlq64(vals)
    assert "]=]" not in payload and "]=====]" not in payload

    override_block = ""
    if float_overrides:
        lines = [
            f"\twaypoints[{wid}] = new_vec3({fx:.17g}, {fy:.17g}, {fz:.17g})"
            for wid, fx, fy, fz in float_overrides
        ]
        override_block = "\n" + "\n".join(lines) + "\n"

    return (
        "-- Packed navmesh waypoints (lossless VLQ-64 delta encoding; generated by scripts/pack_navmesh.py)\n"
        f"const DATA = [=[{payload}]=]\n"
        "const byte = string.byte\n"
        "const new_vec3 = Vector3.new\n"
        f"const waypoints: {{ Vector3 }} = table.create({max_id})\n"
        "local pos, len = 1, #DATA\n"
        "local id, x, y, z = 0, 0, 0, 0\n"
        "\n"
        "const function read_more(first: number): number\n"
        "\tlocal v, mul = first - 32, 32\n"
        "\twhile true do\n"
        "\t\tconst b = byte(DATA, pos) - 62\n"
        "\t\tpos += 1\n"
        "\t\tif b < 32 then\n"
        "\t\t\treturn v + b * mul\n"
        "\t\tend\n"
        "\t\tv += (b - 32) * mul\n"
        "\t\tmul *= 32\n"
        "\tend\n"
        "end\n"
        "\n"
        "while pos <= len do\n"
        "\tlocal b = byte(DATA, pos) - 62\n"
        "\tpos += 1\n"
        "\tif b >= 32 then\n"
        "\t\tb = read_more(b)\n"
        "\tend\n"
        "\tid += b\n"
        "\n"
        "\tb = byte(DATA, pos) - 62\n"
        "\tpos += 1\n"
        "\tif b >= 32 then\n"
        "\t\tb = read_more(b)\n"
        "\tend\n"
        "\tx += if b % 2 == 0 then b * 0.5 else -(b + 1) * 0.5\n"
        "\n"
        "\tb = byte(DATA, pos) - 62\n"
        "\tpos += 1\n"
        "\tif b >= 32 then\n"
        "\t\tb = read_more(b)\n"
        "\tend\n"
        "\ty += if b % 2 == 0 then b * 0.5 else -(b + 1) * 0.5\n"
        "\n"
        "\tb = byte(DATA, pos) - 62\n"
        "\tpos += 1\n"
        "\tif b >= 32 then\n"
        "\t\tb = read_more(b)\n"
        "\tend\n"
        "\tz += if b % 2 == 0 then b * 0.5 else -(b + 1) * 0.5\n"
        "\n"
        "\twaypoints[id] = new_vec3(x, y, z)\n"
        "end\n"
        f"{override_block}\n"
        "return waypoints\n"
    )


def pack_connections(edges: dict[int, dict[int, str]]) -> str:
    if not edges:
        return "return {}\n"

    nodes = sorted(edges.keys())
    max_id = nodes[-1]

    # Compress node IDs into inclusive runs [start, end] so empty nodes are also preserved.
    runs: list[tuple[int, int]] = []
    run_start = prev = nodes[0]
    for u in nodes[1:]:
        if u == prev + 1:
            prev = u
        else:
            runs.append((run_start, prev))
            run_start = prev = u
    runs.append((run_start, prev))

    labels = sorted({lbl for adj in edges.values() for lbl in adj.values() if lbl != ""})
    label_idx = {lbl: idx + 1 for idx, lbl in enumerate(labels)}

    undir_vals: list[int] = []
    dir_vals: list[int] = []
    labeled_vals: list[int] = []

    prev_u_undir = prev_u_dir = prev_u_lbl = 0
    for u in nodes:
        adj = edges[u]
        us: list[int] = []
        ds: list[int] = []
        ls: list[tuple[int, int]] = []
        for v in sorted(adj.keys()):
            lbl = adj[v]
            if lbl == "":
                if u < v and v in edges and edges[v].get(u) == "":
                    us.append(v)
                elif u > v and v in edges and edges[v].get(u) == "":
                    continue
                else:
                    ds.append(v)
            else:
                ls.append((v, label_idx[lbl]))

        if us:
            undir_vals.append(u - prev_u_undir)
            prev_u_undir = u
            undir_vals.append(len(us))
            pv = u
            for v in us:
                undir_vals.append(v - pv)
                pv = v

        if ds:
            dir_vals.append(u - prev_u_dir)
            prev_u_dir = u
            dir_vals.append(len(ds))
            pv = 0
            for v in ds:
                dir_vals.append(v - pv)
                pv = v

        if ls:
            labeled_vals.append(u - prev_u_lbl)
            prev_u_lbl = u
            labeled_vals.append(len(ls))
            pv = 0
            for v, li in ls:
                labeled_vals.append(v - pv)
                labeled_vals.append(li)
                pv = v

    u_str = encode_vlq64(undir_vals)
    d_str = encode_vlq64(dir_vals)
    l_str = encode_vlq64(labeled_vals)
    for payload in (u_str, d_str, l_str):
        assert "]=]" not in payload and "]=====]" not in payload

    runs_lua = ", ".join(f"{a}, {b}" for a, b in runs)
    labels_lua = ", ".join(json.dumps(lbl) for lbl in labels)

    return (
        "-- Packed navmesh connections (lossless VLQ-64 symmetric+directed encoding; generated by scripts/pack_navmesh.py)\n"
        f"const NODE_RUNS = {{ {runs_lua} }}\n"
        f"const LABELS = {{ {labels_lua} }}\n"
        f"const UNDIR_DATA = [=[{u_str}]=]\n"
        f"const DIR_DATA = [=[{d_str}]=]\n"
        f"const LABEL_DATA = [=[{l_str}]=]\n"
        "\n"
        "const byte = string.byte\n"
        "const clone = table.clone\n"
        'const row_tmpl: { [number]: string } = { [100001] = "", [100002] = "", [100003] = "", [100004] = "", [100005] = "", [100006] = "", [100007] = "", [100008] = "" }\n'
        "table.clear(row_tmpl)\n"
        "\n"
        f"const connections: {{ [number]: {{ [number]: string }} }} = table.create({max_id})\n"
        "for i = 1, #NODE_RUNS, 2 do\n"
        "\tfor id = NODE_RUNS[i], NODE_RUNS[i + 1] do\n"
        "\t\tconnections[id] = clone(row_tmpl)\n"
        "\tend\n"
        "end\n"
        "\n"
        "const function read_more(s: string, pos: number, first: number): (number, number)\n"
        "\tlocal v, mul = first - 32, 32\n"
        "\twhile true do\n"
        "\t\tconst b = byte(s, pos) - 62\n"
        "\t\tpos += 1\n"
        "\t\tif b < 32 then\n"
        "\t\t\treturn v + b * mul, pos\n"
        "\t\tend\n"
        "\t\tv += (b - 32) * mul\n"
        "\t\tmul *= 32\n"
        "\tend\n"
        "end\n"
        "\n"
        "do\n"
        "\tlocal pos, len = 1, #UNDIR_DATA\n"
        "\tlocal from = 0\n"
        "\twhile pos <= len do\n"
        "\t\tlocal b = byte(UNDIR_DATA, pos) - 62\n"
        "\t\tpos += 1\n"
        "\t\tif b >= 32 then\n"
        "\t\t\tb, pos = read_more(UNDIR_DATA, pos, b)\n"
        "\t\tend\n"
        "\t\tfrom += b\n"
        "\n"
        "\t\tlocal count = byte(UNDIR_DATA, pos) - 62\n"
        "\t\tpos += 1\n"
        "\t\tif count >= 32 then\n"
        "\t\t\tcount, pos = read_more(UNDIR_DATA, pos, count)\n"
        "\t\tend\n"
        "\n"
        "\t\tlocal row = connections[from]\n"
        "\t\tlocal to = from\n"
        "\t\tfor _ = 1, count do\n"
        "\t\t\tb = byte(UNDIR_DATA, pos) - 62\n"
        "\t\t\tpos += 1\n"
        "\t\t\tif b >= 32 then\n"
        "\t\t\t\tb, pos = read_more(UNDIR_DATA, pos, b)\n"
        "\t\t\tend\n"
        "\t\t\tto += b\n"
        '\t\t\trow[to] = ""\n'
        '\t\t\tconnections[to][from] = ""\n'
        "\t\tend\n"
        "\tend\n"
        "end\n"
        "\n"
        "do\n"
        "\tlocal pos, len = 1, #DIR_DATA\n"
        "\tlocal from = 0\n"
        "\twhile pos <= len do\n"
        "\t\tlocal b = byte(DIR_DATA, pos) - 62\n"
        "\t\tpos += 1\n"
        "\t\tif b >= 32 then\n"
        "\t\t\tb, pos = read_more(DIR_DATA, pos, b)\n"
        "\t\tend\n"
        "\t\tfrom += b\n"
        "\n"
        "\t\tlocal count = byte(DIR_DATA, pos) - 62\n"
        "\t\tpos += 1\n"
        "\t\tif count >= 32 then\n"
        "\t\t\tcount, pos = read_more(DIR_DATA, pos, count)\n"
        "\t\tend\n"
        "\n"
        "\t\tlocal row = connections[from]\n"
        "\t\tlocal to = 0\n"
        "\t\tfor _ = 1, count do\n"
        "\t\t\tb = byte(DIR_DATA, pos) - 62\n"
        "\t\t\tpos += 1\n"
        "\t\t\tif b >= 32 then\n"
        "\t\t\t\tb, pos = read_more(DIR_DATA, pos, b)\n"
        "\t\t\tend\n"
        "\t\t\tto += b\n"
        '\t\t\trow[to] = ""\n'
        "\t\tend\n"
        "\tend\n"
        "end\n"
        "\n"
        "do\n"
        "\tlocal pos, len = 1, #LABEL_DATA\n"
        "\tlocal from = 0\n"
        "\twhile pos <= len do\n"
        "\t\tlocal b = byte(LABEL_DATA, pos) - 62\n"
        "\t\tpos += 1\n"
        "\t\tif b >= 32 then\n"
        "\t\t\tb, pos = read_more(LABEL_DATA, pos, b)\n"
        "\t\tend\n"
        "\t\tfrom += b\n"
        "\n"
        "\t\tlocal count = byte(LABEL_DATA, pos) - 62\n"
        "\t\tpos += 1\n"
        "\t\tif count >= 32 then\n"
        "\t\t\tcount, pos = read_more(LABEL_DATA, pos, count)\n"
        "\t\tend\n"
        "\n"
        "\t\tlocal row = connections[from]\n"
        "\t\tlocal to = 0\n"
        "\t\tfor _ = 1, count do\n"
        "\t\t\tb = byte(LABEL_DATA, pos) - 62\n"
        "\t\t\tpos += 1\n"
        "\t\t\tif b >= 32 then\n"
        "\t\t\t\tb, pos = read_more(LABEL_DATA, pos, b)\n"
        "\t\t\tend\n"
        "\t\t\tto += b\n"
        "\n"
        "\t\t\tlocal li = byte(LABEL_DATA, pos) - 62\n"
        "\t\t\tpos += 1\n"
        "\t\t\tif li >= 32 then\n"
        "\t\t\t\tli, pos = read_more(LABEL_DATA, pos, li)\n"
        "\t\t\tend\n"
        "\t\t\trow[to] = LABELS[li]\n"
        "\t\tend\n"
        "\tend\n"
        "end\n"
        "\n"
        "return connections\n"
    )


def verify_against_ref(
    repo_root: str,
    ref: str,
    luau_bin: str,
    ast_bin: str,
    run_bench: bool = False,
) -> int:
    wp_path = os.path.join(repo_root, WP_REL)
    cn_path = os.path.join(repo_root, CN_REL)

    ref_wp = git_show(repo_root, ref, WP_REL)
    ref_cn = git_show(repo_root, ref, CN_REL)
    cur_wp = open(wp_path, "r", encoding="utf-8").read()
    cur_cn = open(cn_path, "r", encoding="utf-8").read()

    # 1. AST parse working-tree files & check bundle type/const stripping
    for label, path, src in (("waypoints.luau", wp_path, cur_wp), ("connections.luau", cn_path, cur_cn)):
        r = subprocess.run([ast_bin, path], capture_output=True)
        if r.returncode != 0:
            print(f"[FAIL] luau-ast failed on {label}:\n{r.stderr.decode('utf-8', errors='replace')[:600]}", file=sys.stderr)
            return 1
        stripped = strip_for_luau(repo_root, src.encode("utf-8"), ast_bin)
        bad = check_plain_luau(ast_bin, stripped)
        if bad:
            print(f"[FAIL] {label} still has unstripped type/const nodes after bundle strip: {bad[:5]}", file=sys.stderr)
            return 1
    print("[PASS] luau-ast strict parse + bundle type/const strip (0 leftover type/const nodes)")

    # 2. Prepare stripped versions for both default and --fflags=false Luau runtime equality checks
    ref_wp_s = strip_for_luau(repo_root, ref_wp.encode("utf-8"), ast_bin).decode("utf-8")
    ref_cn_s = strip_for_luau(repo_root, ref_cn.encode("utf-8"), ast_bin).decode("utf-8")
    cur_wp_s = strip_for_luau(repo_root, cur_wp.encode("utf-8"), ast_bin).decode("utf-8")
    cur_cn_s = strip_for_luau(repo_root, cur_cn.encode("utf-8"), ast_bin).decode("utf-8")

    verify_luau = f"""
Vector3 = {{
\tnew = function(x, y, z)
\t\treturn {{ X = x, Y = y, Z = z }}
\tend,
}}

local function load_mod(label, src)
\tlocal fn, err = loadstring(src, "=" .. label)
\tassert(fn, label .. " compile failed: " .. tostring(err))
\tlocal tbl = fn()
\tassert(type(tbl) == "table", label .. " did not return table")
\treturn tbl
end

local ref_wp = load_mod("ref_wp", {lua_long_str(ref_wp_s)})
local cur_wp = load_mod("cur_wp", {lua_long_str(cur_wp_s)})
local ref_cn = load_mod("ref_cn", {lua_long_str(ref_cn_s)})
local cur_cn = load_mod("cur_cn", {lua_long_str(cur_cn_s)})

-- Waypoints exact equality
local wp_ref_n, wp_cur_n = 0, 0
for id, rv in ref_wp do
\twp_ref_n += 1
\tlocal cv = cur_wp[id]
\tassert(cv ~= nil, "Missing waypoint id=" .. tostring(id))
\tassert(cv.X == rv.X and cv.Y == rv.Y and cv.Z == rv.Z,
\t\tstring.format("Waypoint mismatch id=%s: got (%.17g,%.17g,%.17g) expected (%.17g,%.17g,%.17g)",
\t\t\ttostring(id), cv.X, cv.Y, cv.Z, rv.X, rv.Y, rv.Z))
end
for id in cur_wp do
\twp_cur_n += 1
\tassert(ref_wp[id] ~= nil, "Extra waypoint id=" .. tostring(id))
end
assert(wp_ref_n == wp_cur_n, string.format("Waypoint count mismatch: %d vs %d", wp_cur_n, wp_ref_n))

-- Connections exact equality
local cn_ref_nodes, cn_cur_nodes = 0, 0
local cn_ref_edges, cn_cur_edges = 0, 0
local cn_plain, cn_labeled, cn_empty = 0, 0, 0
for from, ref_row in ref_cn do
\tcn_ref_nodes += 1
\tlocal cur_row = cur_cn[from]
\tassert(type(cur_row) == "table", "Missing connection node=" .. tostring(from))
\tlocal row_ref_n, row_cur_n = 0, 0
\tfor to, rlbl in ref_row do
\t\trow_ref_n += 1
\t\tcn_ref_edges += 1
\t\tlocal clbl = cur_row[to]
\t\tassert(clbl == rlbl,
\t\t\tstring.format("Edge mismatch [%s][%s]: got %q expected %q",
\t\t\t\ttostring(from), tostring(to), tostring(clbl), tostring(rlbl)))
\t\tif rlbl == "" then
\t\t\tcn_plain += 1
\t\telse
\t\t\tcn_labeled += 1
\t\tend
\tend
\tfor to in cur_row do
\t\trow_cur_n += 1
\t\tcn_cur_edges += 1
\t\tassert(ref_row[to] ~= nil, string.format("Extra edge [%s][%s]", tostring(from), tostring(to)))
\tend
\tassert(row_ref_n == row_cur_n, string.format("Degree mismatch at node %s: %d vs %d", tostring(from), row_cur_n, row_ref_n))
\tif row_ref_n == 0 then
\t\tcn_empty += 1
\t\tassert(next(cur_row) == nil, "Empty node row has phantom key: " .. tostring(from))
\tend
end
for from in cur_cn do
\tcn_cur_nodes += 1
\tassert(ref_cn[from] ~= nil, "Extra connection node=" .. tostring(from))
end
assert(cn_ref_nodes == cn_cur_nodes, string.format("Connection node count mismatch: %d vs %d", cn_cur_nodes, cn_ref_nodes))
assert(cn_ref_edges == cn_cur_edges, string.format("Connection edge count mismatch: %d vs %d", cn_cur_edges, cn_ref_edges))

print(string.format("EXACT_OK wp=%d/%d nodes=%d/%d edges=%d/%d plain=%d labeled=%d empty_nodes=%d",
\twp_cur_n, wp_ref_n, cn_cur_nodes, cn_ref_nodes, cn_cur_edges, cn_ref_edges, cn_plain, cn_labeled, cn_empty))
"""
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8", newline="\n") as tf:
        tf.write(verify_luau)
        vp = tf.name
    try:
        for mode_label, extra_flags in (("default", []), ("--fflags=false", ["--fflags=false"])):
            r = subprocess.run([luau_bin] + extra_flags + [vp], capture_output=True, text=True)
            if r.returncode != 0:
                print(f"[FAIL] Luau ({mode_label}) lossless verification failed:\n{r.stderr}\n{r.stdout}", file=sys.stderr)
                return 1
            out_line = r.stdout.strip().splitlines()[-1]
            if not out_line.startswith("EXACT_OK "):
                print(f"[FAIL] Unexpected Luau ({mode_label}) output: {r.stdout}", file=sys.stderr)
                return 1
            print(f"[PASS] Luau ({mode_label:14s}): {out_line}")
    finally:
        if os.path.exists(vp):
            os.unlink(vp)

    # Also verify unstripped src/ files execute cleanly directly in default Luau
    raw_exec = f"""
Vector3 = {{ new = function(x, y, z) return {{ X = x, Y = y, Z = z }} end }}
local f1, e1 = loadstring({lua_long_str(cur_wp)}, "=src_wp")
assert(f1, e1); assert(type(f1()) == "table")
local f2, e2 = loadstring({lua_long_str(cur_cn)}, "=src_cn")
assert(f2, e2); assert(type(f2()) == "table")
print("RAW_SRC_OK")
"""
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8", newline="\n") as tf:
        tf.write(raw_exec)
        rp = tf.name
    try:
        r = subprocess.run([luau_bin, rp], capture_output=True, text=True)
        if r.returncode != 0 or "RAW_SRC_OK" not in r.stdout:
            print(f"[FAIL] Unstripped src/ execution failed:\n{r.stderr}\n{r.stdout}", file=sys.stderr)
            return 1
        print("[PASS] Unstripped src/{waypoints,connections}.luau compile & execute cleanly in strict Luau")
    finally:
        if os.path.exists(rp):
            os.unlink(rp)

    # 3. Reproducibility / idempotency check
    wps, edges = extract_tables(repo_root, ref_wp, ref_cn, luau_bin, ast_bin)
    repacked_wp = pack_waypoints(wps)
    repacked_cn = pack_connections(edges)
    if repacked_wp != cur_wp:
        print("[FAIL] waypoints.luau does not match reproducible packer output from ref", file=sys.stderr)
        return 1
    if repacked_cn != cur_cn:
        print("[FAIL] connections.luau does not match reproducible packer output from ref", file=sys.stderr)
        return 1
    print(f"[PASS] Reproducible packer output matches working tree bit-for-bit (from {ref})")

    # 4. Size comparison summary
    for label, old_s, new_s in (
        ("waypoints.luau", ref_wp.encode("utf-8"), cur_wp.encode("utf-8")),
        ("connections.luau", ref_cn.encode("utf-8"), cur_cn.encode("utf-8")),
    ):
        old_gz = len(gzip.compress(old_s, compresslevel=9))
        new_gz = len(gzip.compress(new_s, compresslevel=9))
        raw_pct = (1.0 - len(new_s) / len(old_s)) * 100.0
        gz_pct = (1.0 - new_gz / old_gz) * 100.0
        print(
            f"[SIZE] {label:16s}: raw {len(old_s):7,d} B -> {len(new_s):6,d} B (-{raw_pct:.1f}%) | "
            f"gz9 {old_gz:6,d} B -> {new_gz:5,d} B (-{gz_pct:.1f}%)"
        )
    tot_old = len(ref_wp.encode("utf-8")) + len(ref_cn.encode("utf-8"))
    tot_new = len(cur_wp.encode("utf-8")) + len(cur_cn.encode("utf-8"))
    tot_old_gz = len(gzip.compress(ref_wp.encode("utf-8"), 9)) + len(gzip.compress(ref_cn.encode("utf-8"), 9))
    tot_new_gz = len(gzip.compress(cur_wp.encode("utf-8"), 9)) + len(gzip.compress(cur_cn.encode("utf-8"), 9))
    print(
        f"[SIZE] {'TOTAL':16s}: raw {tot_old:7,d} B -> {tot_new:6,d} B (-{(1 - tot_new / tot_old) * 100:.1f}%, -{tot_old - tot_new:,d} B) | "
        f"gz9 {tot_old_gz:6,d} B -> {tot_new_gz:5,d} B (-{(1 - tot_new_gz / tot_old_gz) * 100:.1f}%, -{tot_old_gz - tot_new_gz:,d} B)"
    )

    if run_bench:
        print("\n=== BENCHMARK (median of 7 runs) ===")
        for label, raw_src, stripped_src in (
            ("waypoints (ref)", ref_wp, ref_wp_s),
            ("waypoints (new)", cur_wp, cur_wp_s),
            ("connections (ref)", ref_cn, ref_cn_s),
            ("connections (new)", cur_cn, cur_cn_s),
        ):
            _bench_one(label, raw_src, stripped_src, luau_bin, ast_bin)

    return 0


def _bench_one(label: str, raw_src: str, stripped_src: str, luau_bin: str, ast_bin: str) -> None:
    with tempfile.NamedTemporaryFile("wb", suffix=".luau", delete=False) as tf:
        tf.write(raw_src.encode("utf-8"))
        sp = tf.name
    ast_ms = []
    try:
        for _ in range(7):
            t0 = time.perf_counter()
            r = subprocess.run([ast_bin, sp], capture_output=True)
            ast_ms.append((time.perf_counter() - t0) * 1000.0)
            assert r.returncode == 0
    finally:
        if os.path.exists(sp):
            os.unlink(sp)

    harness = f"""
Vector3 = {{ new = function(x, y, z) return {{ X = x, Y = y, Z = z }} end }}
local src = {lua_long_str(stripped_src)}
local c_ms, d_ms = {{}}, {{}}
for i = 1, 9 do
\tlocal t0 = os.clock()
\tlocal fn, err = loadstring(src)
\tassert(fn, err)
\tlocal t1 = os.clock()
\tlocal res = fn()
\tlocal t2 = os.clock()
\tassert(type(res) == "table")
\tif i > 2 then
\t\ttable.insert(c_ms, (t1 - t0) * 1000)
\t\ttable.insert(d_ms, (t2 - t1) * 1000)
\tend
end
table.sort(c_ms)
table.sort(d_ms)
print(string.format("%.3f %.3f", c_ms[4], d_ms[4]))
"""
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8", newline="\n") as tf:
        tf.write(harness)
        hp = tf.name
    try:
        r_def = subprocess.run([luau_bin, hp], capture_output=True, text=True, check=True)
        r_ff = subprocess.run([luau_bin, "--fflags=false", hp], capture_output=True, text=True, check=True)
    finally:
        if os.path.exists(hp):
            os.unlink(hp)

    c_def, d_def = map(float, r_def.stdout.strip().split())
    c_ff, d_ff = map(float, r_ff.stdout.strip().split())
    print(
        f"[BENCH] {label:18s}: ast={statistics.median(ast_ms):5.1f} ms | "
        f"compile={c_def:5.2f} ms (ff={c_ff:5.2f}) | decode={d_def:5.2f} ms (ff={d_ff:5.2f}) | "
        f"cold={c_def + d_def:5.2f} ms"
    )


def main() -> int:
    ap = argparse.ArgumentParser(description="Pack and verify Atlas BSS navmesh waypoint & connection tables")
    ap.add_argument("--root", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))), help="Repo root")
    ap.add_argument("--luau", help="Path to luau / luau.exe")
    ap.add_argument("--luau-ast", dest="luau_ast", help="Path to luau-ast / luau-ast.exe")
    ap.add_argument("--ref", default="HEAD", help="Git ref to verify against (default: HEAD)")
    ap.add_argument("--from-ref", dest="from_ref", help="Pack from git ref instead of working tree")
    ap.add_argument("--verify", action="store_true", help="Verify working tree matches --ref bit-for-bit in Luau")
    ap.add_argument("--bench", action="store_true", help="With --verify, also benchmark parse/compile/decode ms")
    args = ap.parse_args()

    repo_root = os.path.abspath(args.root)
    luau_bin = find_bin(args.luau, "LUAU", "luau.exe" if os.name == "nt" else "luau")
    ast_bin = find_bin(args.luau_ast, "LUAU_AST", "luau-ast.exe" if os.name == "nt" else "luau-ast")

    if args.verify:
        return verify_against_ref(repo_root, args.ref, luau_bin, ast_bin, run_bench=args.bench)

    wp_path = os.path.join(repo_root, WP_REL)
    cn_path = os.path.join(repo_root, CN_REL)
    if args.from_ref:
        wp_src = git_show(repo_root, args.from_ref, WP_REL)
        cn_src = git_show(repo_root, args.from_ref, CN_REL)
    else:
        wp_src = open(wp_path, "r", encoding="utf-8").read()
        cn_src = open(cn_path, "r", encoding="utf-8").read()

    wps, edges = extract_tables(repo_root, wp_src, cn_src, luau_bin, ast_bin)
    packed_wp = pack_waypoints(wps)
    packed_cn = pack_connections(edges)

    with open(wp_path, "w", encoding="utf-8", newline="\n") as f:
        f.write(packed_wp)
    with open(cn_path, "w", encoding="utf-8", newline="\n") as f:
        f.write(packed_cn)

    print(
        f"[PACK] waypoints.luau:   {len(wp_src.encode('utf-8')):,d} B -> {len(packed_wp.encode('utf-8')):,d} B "
        f"({len(wps)} waypoints)"
    )
    print(
        f"[PACK] connections.luau: {len(cn_src.encode('utf-8')):,d} B -> {len(packed_cn.encode('utf-8')):,d} B "
        f"({len(edges)} nodes, {sum(len(v) for v in edges.values())} edges)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
