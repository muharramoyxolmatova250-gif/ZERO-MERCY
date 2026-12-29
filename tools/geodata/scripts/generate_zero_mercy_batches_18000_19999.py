#!/usr/bin/env python3
"""Generate 2,000 compressed procedural ZERO MERCY tile batches (18000-19999)."""
import gzip, json, random
from pathlib import Path
OUT = Path("data/procedural_tiles/generated_from_zero_18000_19999")
OUT.mkdir(parents=True, exist_ok=True)
FIRST_BATCH, BATCH_COUNT, TILES_PER_BATCH = 18000, 2000, 256
COLS, ROWS = 800, 640
LAT_STEP, LON_STEP = 180.0 / ROWS, 360.0 / COLS
STYLES = ["commercial", "residential", "cyberpunk", "industrial", "mixed_use", "high_rise"]
for batch_id in range(FIRST_BATCH, FIRST_BATCH + BATCH_COUNT):
    tiles = []
    for offset in range(TILES_PER_BATCH):
        tid = batch_id * TILES_PER_BATCH + offset
        row, col = divmod(tid, COLS)
        south, west = -90.0 + row * LAT_STEP, -180.0 + col * LON_STEP
        rng = random.Random(tid + 987654321)
        tiles.append({
            "id": tid, "batch": batch_id, "grid": [row, col],
            "bounds": [round(south, 6), round(west, 6), round(south + LAT_STEP, 6), round(west + LON_STEP, 6)],
            "terrain_samples_5x5": [round(rng.random(), 4) for _ in range(25)],
            "roads": [{"axis": rng.choice(["x", "y"]), "offset": round(rng.random(), 4), "type": rng.choice(["local", "arterial", "highway"])} for _ in range(rng.randrange(5))],
            "building_seeds": [{"x": round(rng.random(), 4), "y": round(rng.random(), 4), "floors": rng.randint(1, 80), "style": rng.choice(STYLES), "seed": rng.randrange(2**32)} for _ in range(rng.randint(2, 8))],
            "is_real_osm": False, "is_measured_dem": False
        })
    payload = {"format": "zero-mercy-procedural-tile-batch-v1", "batch_id": batch_id, "tile_count": len(tiles), "tiles": tiles}
    with (OUT / f"batch_{batch_id:05d}.json.gz").open("wb") as raw:
        with gzip.GzipFile(fileobj=raw, mode="wb", mtime=0, compresslevel=6) as gz:
            gz.write(json.dumps(payload, separators=(",", ":"), ensure_ascii=False).encode())
files = sorted(OUT.glob("batch_*.json.gz"))
manifest = {"format":"zero-mercy-procedural-tile-batch-manifest-v1","first_batch":FIRST_BATCH,"last_batch":FIRST_BATCH+BATCH_COUNT-1,"batch_count":len(files),"tiles_per_batch":TILES_PER_BATCH,"tile_count":len(files)*TILES_PER_BATCH,"data_kind":"synthetic procedural data; not real OSM or measured DEM","files":[{"path":p.name,"bytes":p.stat().st_size} for p in files]}
(OUT / "manifest.json").write_text(json.dumps(manifest, indent=2))
print(f"Generated {len(files)} batches and {len(files)*TILES_PER_BATCH} procedural tiles.")
