"""Extract numeric route times from the pinned MIT-licensed InFlight Defaults.lua.

Usage: python3 tools/import-reference-times.py /path/to/InFlight/Defaults.lua
"""
import re
import sys
from pathlib import Path

PIN = "38c6a71a612f9dc0b0fa756f985bc518f21d36e4"


def extract(text, name):
    table = {}
    match = re.search(r"^local " + name + r" = \{\n(.*?)^\}", text, re.M | re.S)
    if not match:
        raise ValueError(f"missing table: {name}")
    faction = source = None
    for line in match.group(1).splitlines():
        m = re.match(r'^  \["(Alliance|Horde)"\] = \{', line)
        if m:
            faction, source = m.group(1), None
            table[faction] = {}
            continue
        m = re.match(r"^    \[(.*?)\] = \{", line)
        if m:
            source = int(m.group(1)) if m.group(1).isdigit() else None
            if faction and source is not None:
                table[faction][source] = {}
            continue
        m = re.match(r"^      \[(\d+)\] = (\d+),", line)
        if m and faction and source is not None:
            target, seconds = map(int, m.groups())
            if 1 <= seconds <= 3600 and source != target:
                table[faction][source][target] = seconds
    if set(table) != {"Alliance", "Horde"}:
        raise ValueError("expected both factions")
    return table


def main():
    text = Path(sys.argv[1]).read_text(encoding="utf-8")
    classic = extract(text, "global_classic")
    forever = extract(text, "global_forever")
    merged = {f: {s: dict(d) for s, d in paths.items()} for f, paths in classic.items()}
    for faction, paths in forever.items():
        for source, destinations in paths.items():
            merged[faction].setdefault(source, {}).update(destinations)
    print("-- Generated reference durations (seconds) from InFlight, MIT License.")
    print("-- Copyright (c) 2009-2024 TotalPackage, 2022 Deranjata, 2025-2026 LudiusMaximus")
    print("-- Source: https://github.com/LudiusMaximus/InFlight/tree/" + PIN)
    print("-- See LICENSE.InFlight.txt. The RGX timer and UI are independent.")
    print("local _, ns = ...")
    print("ns.referenceTimes = {")
    for flavor, table in (("classic-era", classic), ("forever", merged)):
        print(f'    ["{flavor}"] = {{')
        for faction, paths in sorted(table.items()):
            print(f'        ["{faction}"] = {{')
            for source, destinations in sorted(paths.items()):
                if destinations:
                    values = ", ".join(f"[{target}] = {seconds}" for target, seconds in sorted(destinations.items()))
                    print(f"            [{source}] = {{ {values} }},")
            print("        },")
        print("    },")
    print("}")


if __name__ == "__main__":
    main()
