#!/usr/bin/env python3
"""Generate 2,000 compressed ZERO MERCY procedural tile batches (8000-9999)."""
import gzip, json, random
from pathlib import Path

OUT = Path("data/procedural_tiles/generated_from_zero_8000_9999")
OUT.mkdir(parents=True, exist_ok=True)
STYLES = ["commercial", "residential", "cyberpunk", "industrial", "mixed_use", "high_rise"]
for batch_id in range(8000, 10000):
    tiles = []
    for offset in range(256):
        tid = batch_id * 256 + offset
        row, col = divmod(tid, 800)
        south, west = -90.0 + row * (180.0 / 640), -180.0 + col * (360.0 / 800)
        rng = random.Random(tid + 987654321)
        tiles.append({
            "id": tid, "batch": batch_id, "grid": [row, col],
            "bounds": [round(south, 6), round(west, 6), round(south + 180.0/640, 6), round(west + 360.0/800, 6)],
            "terrain_samples_5x5": [round(rng.random(), 4) for _ in range(25)],
            "roads": [{"axis": rng.choice(["x", "y"]), "offset": round(rng.random(), 4), "type": rng.choice(["local", "arterial", "highway"])} for _ in range(rng.randrange(5))],
            "building_seeds": [{"x": round(rng.random(), 4), "y": round(rng.random(), 4), "floors": rng.randint(1, 80), "style": rng.choice(STYLES), "seed": rng.randrange(2**32)} for _ in range(rng.randint(2, 8))],
            "is_real_osm": False, "is_measured_dem": False
        })
    payload = {"format": "zero-mercy-procedural-tile-batch-v1", "batch_id": batch_id, "tile_count": 256, "tiles": tiles}
    with (OUT / f"batch_{batch_id:04d}.json.gz").open("wb") as raw:
        with gzip.GzipFile(fileobj=raw, mode="wb", mtime=0, compresslevel=6) as gz:
            gz.write(json.dumps(payload, separators=(",", ":")).encode())
files = sorted(OUT.glob("batch_*.json.gz"))
manifest = {"format": "zero-mercy-procedural-tile-batch-manifest-v1", "first_batch": 8000, "last_batch": 9999, "batch_count": len(files), "tiles_per_batch": 256, "tile_count": len(files)*256, "data_kind": "synthetic procedural data; not real OSM or measured DEM", "files": [{"path": p.name, "bytes": p.stat().st_size} for p in files]}
(OUT / "manifest.json").write_text(json.dumps(manifest, indent=2))
print(f"Generated {len(files)} batches / {len(files)*256} tiles.")
