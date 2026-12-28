#!/usr/bin/env python3
"""Generate 2,000 compressed procedural ZERO MERCY tile batches (4000-5999)."""
import gzip, json, random
from pathlib import Path

OUT = Path("data/procedural_tiles/generated_from_zero_4000_5999")
OUT.mkdir(parents=True, exist_ok=True)
FIRST_BATCH = 4000
BATCH_COUNT = 2000
TILES_PER_BATCH = 256
COLS = 800
ROWS = 640
LAT_STEP = 180.0 / ROWS
LON_STEP = 360.0 / COLS
STYLES = ["commercial", "residential", "cyberpunk", "industrial", "mixed_use", "high_rise"]

for batch_id in range(FIRST_BATCH, FIRST_BATCH + BATCH_COUNT):
    tiles = []
    for offset in range(TILES_PER_BATCH):
        tid = batch_id * TILES_PER_BATCH + offset
        row, col = divmod(tid, COLS)
        south, west = -90.0 + row * LAT_STEP, -180.0 + col * LON_STEP
        rng = random.Random(tid + 987654321)
        terrain = [round(rng.random(), 4) for _ in range(25)]
        roads = [{"axis": rng.choice(["x", "y"]), "offset": round(rng.random(), 4),
                  "type": rng.choice(["local", "arterial", "highway"])}
                 for _ in range(rng.randrange(5))]
        buildings = [{"x": round(rng.random(), 4), "y": round(rng.random(), 4),
                      "floors": rng.randint(1, 80), "style": rng.choice(STYLES),
                      "seed": rng.randrange(2**32)}
                     for _ in range(rng.randint(2, 8))]
        tiles.append({
            "id": tid, "batch": batch_id, "grid": [row, col],
            "bounds": [round(south, 6), round(west, 6),
                       round(south + LAT_STEP, 6), round(west + LON_STEP, 6)],
            "terrain_samples_5x5": terrain, "roads": roads,
            "building_seeds": buildings, "is_real_osm": False, "is_measured_dem": False
        })
    payload = {"format": "zero-mercy-procedural-tile-batch-v1",
               "batch_id": batch_id, "tile_count": len(tiles), "tiles": tiles}
    path = OUT / f"batch_{batch_id:04d}.json.gz"
    with path.open("wb") as raw:
        with gzip.GzipFile(fileobj=raw, mode="wb", mtime=0, compresslevel=6) as gz:
            gz.write(json.dumps(payload, separators=(",", ":"), ensure_ascii=False).encode("utf-8"))
print(f"Generated {BATCH_COUNT} gzip batch files; {BATCH_COUNT*TILES_PER_BATCH} procedural tiles.")

# Trigger generation workflow after workflow file registration.
