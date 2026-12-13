#!/usr/bin/env python3
"""Create deterministic 256-cell batches covering every cell of the 0.1° Earth grid.

This is a scheduling/index layer, not a claim that OSM/DEM source data exists for
all cells. Tile IDs are row-major and globally stable: y * 3600 + x.
"""
from __future__ import annotations
import argparse
import json
import math
from pathlib import Path

COLUMNS = 3600
ROWS = 1800
TOTAL = COLUMNS * ROWS
TILE_DEGREES = 0.1
DEFAULT_BATCH_SIZE = 256

def tile_record(index: int) -> dict:
    if not 0 <= index < TOTAL:
        raise ValueError(f"tile index out of range: {index}")
    y, x = divmod(index, COLUMNS)
    west = round(-180.0 + x * TILE_DEGREES, 6)
    south = round(-90.0 + y * TILE_DEGREES, 6)
    return {
        "index": index,
        "x": x,
        "y": y,
        "bbox": [west, south, round(west + TILE_DEGREES, 6), round(south + TILE_DEGREES, 6)],
    }

def batch_count(batch_size: int = DEFAULT_BATCH_SIZE) -> int:
    if batch_size < 1:
        raise ValueError("batch_size must be positive")
    return math.ceil(TOTAL / batch_size)

def get_batch(batch_index: int, batch_size: int = DEFAULT_BATCH_SIZE) -> dict:
    count = batch_count(batch_size)
    if not 0 <= batch_index < count:
        raise IndexError(f"batch index must be in [0, {count - 1}]")
    start = batch_index * batch_size
    stop = min(TOTAL, start + batch_size)
    return {
        "batch_index": batch_index,
        "batch_count": count,
        "batch_size": stop - start,
        "start_index": start,
        "end_index_exclusive": stop,
        "tiles": [tile_record(i) for i in range(start, stop)],
    }

def build_manifest(batch_size: int = DEFAULT_BATCH_SIZE) -> dict:
    count = batch_count(batch_size)
    last = get_batch(count - 1, batch_size)
    return {
        "schema_version": 1,
        "name": "ZERO MERCY all-Earth tile batch plan",
        "grid": {"columns": COLUMNS, "rows": ROWS, "tile_degrees": TILE_DEGREES,
                 "total_tiles": TOTAL, "indexing": "row-major: index=y*3600+x"},
        "batch_size": batch_size,
        "batch_count": count,
        "full_batches": TOTAL // batch_size,
        "last_batch_size": last["batch_size"],
        "coverage": "Every grid cell is assigned exactly once; this plan does not fabricate OSM or DEM data.",
    }

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--batch-size", type=int, default=DEFAULT_BATCH_SIZE)
    parser.add_argument("--batch-index", type=int, help="Emit one batch with tile IDs and geographic bounds")
    parser.add_argument("--output", type=Path, help="Write JSON to this path instead of stdout")
    args = parser.parse_args()
    result = get_batch(args.batch_index, args.batch_size) if args.batch_index is not None else build_manifest(args.batch_size)
    rendered = json.dumps(result, indent=2) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(rendered, encoding="utf-8")
    else:
        print(rendered, end="")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
