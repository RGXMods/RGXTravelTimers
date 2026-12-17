"""List Blizzard waypoint and sign evidence for dock QA, not a runtime route table."""

import argparse
import csv
import hashlib
import io
import json
import math
from collections import defaultdict
from pathlib import Path


TABLE_NAMES = ("TaxiPath", "TaxiPathNode", "TaxiNodes", "GameObjects")


def read_rows(tables, name):
    return csv.DictReader(io.StringIO(tables[name]))


def point(row, prefix):
    return [float(row[f"{prefix}_{axis}"]) for axis in range(3)]


def dock_signs(tables):
    signs = defaultdict(list)
    for row in read_rows(tables, "GameObjects"):
        name = row["Name_lang"].strip()
        if name.lower().startswith(("boat to ", "zeppelin landing")):
            signs[int(row["OwnerID"])].append({
                "gameObjectID": int(row["ID"]),
                "name": name,
                "position": point(row, "Pos"),
            })
    return signs


def candidate_paths(tables):
    taxi_names = {row["ID"]: row["Name_lang"] for row in read_rows(tables, "TaxiNodes")}
    signs = dock_signs(tables)
    waypoints = defaultdict(list)
    for row in read_rows(tables, "TaxiPathNode"):
        waypoints[row["PathID"]].append(row)

    candidates = []
    for path in sorted(read_rows(tables, "TaxiPath"), key=lambda row: int(row["ID"])):
        nodes = sorted(waypoints[path["ID"]], key=lambda row: int(row["NodeIndex"]))
        delayed = [row for row in nodes if int(row["Delay"]) > 0]
        if not delayed:
            continue

        stops = []
        for row in delayed:
            map_id = int(row["ContinentID"])
            pos = point(row, "Loc")
            nearby = [
                {**sign, "horizontalDistance": round(math.dist(pos[:2], sign["position"][:2]), 2)}
                for sign in signs[map_id]
            ]
            nearby.sort(key=lambda sign: (sign["horizontalDistance"], sign["gameObjectID"]))
            stops.append({
                "waypointID": int(row["ID"]),
                "index": int(row["NodeIndex"]),
                "mapID": map_id,
                "position": pos,
                "rawDelay": int(row["Delay"]),
                "rawFlags": int(row["Flags"]),
                "nearestSignpostsOnMap": nearby[:2],
            })

        source, destination = path["FromTaxiNode"], path["ToTaxiNode"]
        candidates.append({
            "pathID": int(path["ID"]),
            "sourceTaxiNode": {"id": int(source), "name": taxi_names.get(source)},
            "destinationTaxiNode": {"id": int(destination), "name": taxi_names.get(destination)},
            "mapIDs": sorted({int(row["ContinentID"]) for row in nodes}),
            "delayedWaypoints": stops,
        })
    return candidates


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("exports", type=Path, help="JSON keyed by build/table, containing the CSV exports")
    parser.add_argument("build", help="full client build to inspect")
    args = parser.parse_args()
    exports = json.loads(args.exports.read_text(encoding="utf-8"))
    missing = [name for name in TABLE_NAMES if not exports.get(f"{args.build}/{name}")]
    if missing:
        parser.error(f"missing {args.build} exports: {', '.join(missing)}")

    tables = {name: exports[f"{args.build}/{name}"] for name in TABLE_NAMES}
    report = {
        "build": args.build,
        "purpose": "QA candidates only; neither a route assignment nor a timetable",
        "tableSHA256": {name: hashlib.sha256(tables[name].encode()).hexdigest() for name in TABLE_NAMES},
        "paths": candidate_paths(tables),
    }
    print(json.dumps(report, indent=2, allow_nan=False))


if __name__ == "__main__":
    main()
