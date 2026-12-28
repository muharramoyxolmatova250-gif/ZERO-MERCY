#!/usr/bin/env python3
"""Rebuild ZERO MERCY synthetic tile batches 6400-8399.
These are procedural placeholders, NOT measured DEM or real OSM data.
Each batch contains 256 tiles with bounds, synthetic 5x5 height samples,
road seeds, and building seeds. Run: python build_batches_6400_8399.py
"""
import gzip, json, math, os, random
from pathlib import Path

OUT = Path("tools/geodata/generated_batches_6400_8399")
OUT.mkdir(parents=True, exist_ok=True)
BATCH_START, BATCH_END = 6400, 8399
TILES_PER_BATCH = 256
GRID_WIDTH = 3600
def tile_record(tile_id):
    x, y = tile_id % GRID_WIDTH, tile_id // GRID_WIDTH
    lon0, lat0 = -180.0 + x * 0.1, -90.0 + y * 0.1
    seed = tile_id * 7919 + 104729
    rng = random.Random(seed)
    terrain = []
    for gy in range(5):
        row = []
        for gx in range(5):
            # Synthetic deterministic relief, in arbitrary metres.
            wave = 180 * math.sin((x + gx/5) * 0.013) * math.cos((y + gy/5) * 0.017)
            row.append(round(wave + rng.uniform(-24, 24), 2))
        terrain.append(row)
    roads = [{"seed": rng.randrange(2**31), "kind": rng.choice(["arterial","local","service"]), "axis": rng.choice(["x","y","diagonal"])} for _ in range(4)]
    buildings = [{"seed": rng.randrange(2**31), "u": round(rng.random(),5), "v": round(rng.random(),5), "floors": rng.randint(1,60), "style": rng.choice(["cyberpunk","residential","commercial","industrial"])} for _ in range(8)]
    return {"tile_id":tile_id,"bounds":[round(lon0,4),round(lat0,4),round(lon0+0.1,4),round(lat0+0.1,4)],"terrain_samples_synthetic_m":terrain,"road_seeds":roads,"building_seeds":buildings,"is_real_osm":False,"is_measured_dem":False}
for batch in range(BATCH_START, BATCH_END+1):
    first = batch*TILES_PER_BATCH
    records = [tile_record(i) for i in range(first, first+TILES_PER_BATCH)]
    path = OUT / f"batch_{batch:05d}.json.gz"
    with gzip.open(path,"wt",encoding="utf-8") as f:
        json.dump({"batch":batch,"tiles":records},f,separators=(",",":"))
print(f"Generated {BATCH_END-BATCH_START+1} batches, {(BATCH_END-BATCH_START+1)*TILES_PER_BATCH} synthetic tiles.")
