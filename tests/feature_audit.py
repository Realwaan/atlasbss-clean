"""Report references to production controls. A reference does not prove live behavior."""

import re
from collections import defaultdict
from pathlib import Path


def runtime_keys(src: Path) -> set[str]:
    keys = set()
    bundle = (src.parent / "dist" / "script.luau").read_text(encoding="utf-8")
    included = set(re.findall(r'__ATLAS_MODS\["@s/([^"]+)"\] = function', bundle))
    if not included:
        raise ValueError("No production modules found")
    for path in src.rglob("*.luau"):
        alias = path.relative_to(src).with_suffix("").as_posix().removesuffix("/init")
        if alias not in included and alias != "main":
            continue
        parts = path.relative_to(src).parts
        if ("ui_schema" in parts or "schema" in parts or "mesh_data" in parts
                or "types" in parts or path.name.endswith(".types.luau")):
            continue
        code = path.read_text(encoding="utf-8")
        code = re.sub(r"--\[\[.*?\]\]|--[^\n]*", "", code, flags=re.S)
        for pattern in (
            r'\b(?:StateConfig|ConfigValues|Config\.(?:State|Values))(?:\.|\[")([a-z]\w*)',
            r'\b(?:GetUpdateEvent|OnChange|Subscribe|register_action|register_input_action)\(\s*"([a-z]\w*)"',
            r'\b(?:ConfigKey|Id)\s*=\s*"([a-z]\w*)"',
        ):
            keys.update(re.findall(pattern, code))
        if path.name == "22.planters.luau":
            # Expand the same numbered keys and nectar names used by the task loops.
            for mode, count in (("manual_planter", 3), ("cycles_cycle", 5)):
                if "planters_" + mode + "{" not in code:
                    continue
                for i in range(1, count + 1):
                    for suffix in re.findall(r'StateConfig\[prefix \.\. "(\w+)"', code):
                        if suffix == "field" or (suffix == "planter" and count == 5):
                            for j in range(1, 5 if count == 3 else 4):
                                keys.add(f"planters_{mode}{i}_{suffix}{j}")
                        else:
                            keys.add(f"planters_{mode}{i}_{suffix}")
            names = re.search(r'const NECTAR_KEYS = \{([^}]+)\}', code)
            if names:
                for name in re.findall(r'"(\w+)"', names[1]):
                    for suffix in re.findall(r'StateConfig\[`planters_nectar_\{key\}(\w*)`\]', code):
                        keys.add(f"planters_nectar_{name}{suffix}")
    return keys


def report(src: Path, output: str) -> None:
    tabs = defaultdict(list)
    for line in output.splitlines():
        if line.startswith("CONTROL\t"):
            _, tab, key = line.split("\t")
            tabs[tab].append(key)
    keys = runtime_keys(src)
    matched = total = 0
    for tab, ids in tabs.items():
        missing = [key for key in ids if key not in keys]
        matched += len(ids) - len(missing)
        total += len(ids)
        print(f"{tab}: {len(ids) - len(missing)}/{len(ids)} referenced")
        if missing:
            print("  No match: " + ", ".join(missing))
    print(f"Production control references: {matched}/{total} ({matched / total:.1%}). Static estimate only.")
