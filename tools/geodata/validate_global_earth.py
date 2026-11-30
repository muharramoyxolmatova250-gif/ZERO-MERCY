#!/usr/bin/env python3
"""Validate the committed global Natural Earth country layer for ZERO MERCY.

This is a data-integrity/coverage gate, not a claim that detailed streets,
buildings or elevation have been downloaded for every place on Earth.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

REQUIRED_CONTINENTS = {
    "Africa", "Asia", "Europe", "North America",
    "South America", "Oceania", "Antarctica",
}
ALLOWED_GEOMETRIES = {"Polygon", "MultiPolygon"}


def iter_positions(value):
    if not isinstance(value, list):
        return
    if len(value) >= 2 and all(isinstance(v, (int, float)) for v in value[:2]):
        yield value
        return
    for child in value:
        yield from iter_positions(child)


def validate(path: Path, minimum_features: int = 150) -> dict:
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("type") != "FeatureCollection":
        raise ValueError("Root GeoJSON type must be FeatureCollection")
    features = data.get("features")
    if not isinstance(features, list) or len(features) < minimum_features:
        raise ValueError(f"Expected at least {minimum_features} features; got {len(features) if isinstance(features, list) else 'invalid'}")

    continents: set[str] = set()
    names: set[str] = set()
    invalid = []
    west, south, east, north = 180.0, 90.0, -180.0, -90.0
    for index, feature in enumerate(features):
        props = feature.get("properties") or {}
        name = str(props.get("ADMIN") or props.get("NAME") or "").strip()
        continent = str(props.get("CONTINENT") or "").strip()
        geometry = feature.get("geometry") or {}
        kind = geometry.get("type")
        positions = list(iter_positions(geometry.get("coordinates")))
        if not name or kind not in ALLOWED_GEOMETRIES or len(positions) < 4:
            invalid.append(index)
            continue
        names.add(name)
        if continent in REQUIRED_CONTINENTS:
            continents.add(continent)
        for position in positions:
            lon, lat = float(position[0]), float(position[1])
            if not (-180.000001 <= lon <= 180.000001 and -90.000001 <= lat <= 90.000001):
                invalid.append(index)
                break
            west, south = min(west, lon), min(south, lat)
            east, north = max(east, lon), max(north, lat)

    missing = sorted(REQUIRED_CONTINENTS - continents)
    if invalid:
        raise ValueError(f"{len(set(invalid))} features have invalid names/geometries/coordinates; first indexes: {sorted(set(invalid))[:12]}")
    if missing:
        raise ValueError("Missing continent coverage: " + ", ".join(missing))
    if west > -170 or east < 170 or south > -80 or north < 80:
        raise ValueError(f"Geographic extent is not global enough: {(west, south, east, north)}")

    return {
        "file": str(path),
        "feature_count": len(features),
        "named_units": len(names),
        "continents": sorted(continents),
        "extent_wsen": [round(west, 5), round(south, 5), round(east, 5), round(north, 5)],
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("geojson", nargs="?", type=Path,
                        default=Path("data/geodata/world-110m.geojson"))
    parser.add_argument("--minimum-features", type=int, default=150)
    args = parser.parse_args()
    report = validate(args.geojson, args.minimum_features)
    print("PASS: global country-boundary data integrity")
    print(json.dumps(report, indent=2, ensure_ascii=False))
    print("NOTE: this validates country outlines only; it does not certify global streets, buildings, DEM or playable-world coverage.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
