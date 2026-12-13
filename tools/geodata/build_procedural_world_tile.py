#!/usr/bin/env python3
"""Deterministic procedural world tiles for ZERO MERCY.

This creates GAMEPLAY PLACEHOLDER terrain, roads and building seeds.
It is not real OSM or measured DEM data. Replace/overlay it with licensed
real-world source data when available.

Grid: 0.1 degree, 3600 x 1800, row-major IDs, batches of 256.
"""
from __future__ import annotations

import argparse
import json
import math
import random
from pathlib import Path

COLUMNS, ROWS = 3600, 1800
TILE_DEGREES = 0.1
TILE_COUNT = COLUMNS * ROWS
BATCH_SIZE = 256


def tile_bounds(tile_id: int) -> tuple[float, float, float, float]:
    if not 0 <= tile_id < TILE_COUNT:
        raise ValueError(f"tile_id out of range: {tile_id}")
    x, y = tile_id % COLUMNS, tile_id // COLUMNS
    west = -180.0 + x * TILE_DEGREES
    south = -90.0 + y * TILE_DEGREES
    return west, south, west + TILE_DEGREES, south + TILE_DEGREES


def hash_seed(tile_id: int, salt: int = 0) -> int:
    return ((tile_id + 1) * 2654435761 + salt * 2246822519) & 0xFFFFFFFF


def synthetic_height(lat: float, lon: float) -> int:
    """Stylized continuous height field in metres; deliberately synthetic."""
    a = math.sin(math.radians(lon * 1.7 + lat * 0.6))
    b = math.cos(math.radians(lat * 2.3 - lon * 0.35))
    c = math.sin(math.radians((lon + lat) * 4.1))
    broad = 900 * a * b + 420 * c
    ridge = 650 * abs(math.sin(math.radians(lon * 3.0 - lat * 1.4)))
    polar = max(0.0, (abs(lat) - 72.0) * 18.0)
    return int(max(-3500, min(6200, broad + ridge - polar - 150)))


def build_tile(tile_id: int, samples: int = 5) -> dict:
    west, south, east, north = tile_bounds(tile_id)
    rng = random.Random(hash_seed(tile_id))
    heights = []
    for row in range(samples):
        lat = south + (row + 0.5) * (north - south) / samples
        heights.append([
            synthetic_height(
                lat,
                west + (col + 0.5) * (east - west) / samples
            )
            for col in range(samples)
        ])

    # Stable procedural street/building seeds. Geometry is generated at runtime.
    road_count = rng.randint(0, 5)
    roads = []
    for i in range(road_count):
        roads.append({
            "seed": rng.randrange(0, 2**31),
            "type": rng.choice(["avenue", "street", "service"]),
            "axis": rng.choice(["north_south", "east_west", "diagonal"]),
        })

    building_count = rng.randint(0, 18)
    buildings = []
    for _ in range(building_count):
        buildings.append({
            "seed": rng.randrange(0, 2**31),
            "u": round(rng.random(), 5),
            "v": round(rng.random(), 5),
            "floors": rng.choices([1, 2, 4, 8, 16, 30, 55],
                                  weights=[8, 12, 20, 24, 20, 12, 4])[0],
            "style": rng.choice(["industrial", "residential", "neon_tower",
                                 "market", "arcology"]),
        })

    return {
        "tile_id": tile_id,
        "bounds_wsen": [round(west, 4), round(south, 4),
                        round(east, 4), round(north, 4)],
        "source": "ZERO_MERCY_PROCEDURAL_PLACEHOLDER",
        "is_real_osm": False,
        "is_measured_dem": False,
        "terrain": {"units": "metres_synthetic", "samples": heights},
        "roads": roads,
        "building_seeds": buildings,
    }


def build_batch(batch_index: int, samples: int = 5) -> dict:
    if batch_index < 0:
        raise ValueError("batch_index must be >= 0")
    start = batch_index * BATCH_SIZE
    if start >= TILE_COUNT:
        raise ValueError(f"batch_index out of range: {batch_index}")
    end = min(start + BATCH_SIZE, TILE_COUNT)
    return {
        "schema": "zero-mercy-procedural-batch-v1",
        "grid": {"columns": COLUMNS, "rows": ROWS,
                 "tile_degrees": TILE_DEGREES, "tile_count": TILE_COUNT},
        "batch_index": batch_index,
        "batch_size": end - start,
        "tiles": [build_tile(tile_id, samples) for tile_id in range(start, end)],
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--batch", type=int, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--samples", type=int, default=5)
    args = parser.parse_args()
    if not 2 <= args.samples <= 17:
        parser.error("--samples must be between 2 and 17")
    payload = build_batch(args.batch, args.samples)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")
    print(f"created batch={args.batch} tiles={payload['batch_size']} file={args.out}")


if __name__ == "__main__":
    main()
