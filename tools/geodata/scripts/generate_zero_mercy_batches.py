#!/usr/bin/env python3
"""Generate 2,000 real, compressed procedural tile-batch data files for ZERO MERCY."""
import gzip, json, math, os
from pathlib import Path

OUT = Path("data/procedural_tiles/generated_from_zero_0000_1999")
OUT.mkdir(parents=True, exist_ok=True)
BATCHES = 2000
TILES_PER_BATCH = 256
COLS = 800
ROWS = 640
LON_STEP = 360.0 / COLS
LAT_STEP = 180.0 / ROWS

for batch_id in range(BATCHES):
    tiles = []
    first = batch_id * TILES_PER_BATCH
    for offset in range(TILES_PER_BATCH):
        tid = first + offset
        row, col = divmod(tid, COLS)
        south = -90.0 + row * LAT_STEP
        west = -180.0 + col * LON_STEP
        seed = (tid * 1103515245 + 12345) & 0x7fffffff
        terrain = []
        for k in range(25):
            v = ((seed ^ (k * 2654435761)) & 0xffff) / 65535.0
            terrain.append(round(v, 4))
        roads = []
        if seed % 5 != 0:
            roads.append({"kind": ["arterial","street","service"][seed % 3],
                          "axis": "x" if seed % 2 == 0 else "y",
                          "seed": seed % 100000})
        buildings = []
        count = seed % 7
        for b in range(count):
            bs = (seed + b * 7919) & 0x7fffffff
            buildings.append({"x": round(((bs % 10000) / 10000), 4),
                              "y": round((((bs // 7) % 10000) / 10000), 4),
                              "floors": 1 + bs % 80,
                              "style": ["residential","commercial","industrial","cyberpunk"][bs % 4],
                              "seed": bs})
        tiles.append({
            "id": tid,
            "batch": batch_id,
            "grid": [row, col],
            "bounds": [round(south, 6), round(west, 6),
                       round(south + LAT_STEP, 6), round(west + LON_STEP, 6)],
            "terrain_samples_5x5": terrain,
            "roads": roads,
            "building_seeds": buildings,
            "is_real_osm": False,
            "is_measured_dem": False
        })
    payload = {"format":"zero-mercy-procedural-tile-batch-v1",
               "batch_id":batch_id, "tile_count":len(tiles), "tiles":tiles}
    path = OUT / f"batch_{batch_id:04d}.json.gz"
    with path.open("wb") as raw:
        with gzip.GzipFile(fileobj=raw, mode="wb", mtime=0, compresslevel=9) as gz:
            gz.write(json.dumps(payload, separators=(",",":"), ensure_ascii=False).encode("utf-8"))
print(f"Generated {BATCHES} gzip batch files; {BATCHES*TILES_PER_BATCH} procedural tiles.")

# Workflow activation commit.
