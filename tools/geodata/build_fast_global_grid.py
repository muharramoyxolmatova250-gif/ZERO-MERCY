#!/usr/bin/env python3
"""Rasterize a complete 0.1-degree (6,480,000-cell) Earth land/water mask."""
from __future__ import annotations
import json
import time
from pathlib import Path

import numpy as np
import rasterio
from rasterio.features import rasterize
from rasterio.transform import from_origin
from shapely.geometry import shape

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "data/geodata/world-110m.geojson"
META = ROOT / "data/world/fast_global_grid.json"
MASK = ROOT / "data/world/fast_global_land_mask.bin"
STEP = 0.1
WIDTH = 3600
HEIGHT = 1800
COUNT = WIDTH * HEIGHT

def main() -> int:
    started = time.perf_counter()
    if not SOURCE.is_file():
        raise SystemExit(f"Natural Earth polygons not found: {SOURCE}")
    data = json.loads(SOURCE.read_text(encoding="utf-8"))
    geometries = []
    for feature in data.get("features", []):
        geometry = feature.get("geometry")
        if geometry:
            try:
                geometries.append(shape(geometry))
            except Exception as exc:
                print(f"Skipping invalid feature geometry: {exc}")
    if not geometries:
        raise SystemExit("No usable Natural Earth polygon geometries.")

    # Rasterize all polygons in one GDAL operation instead of 6.48 million
    # Python-level point-in-polygon tests. The output rows run north-to-south;
    # reverse them before packing to preserve the game's south-to-north index.
    land_north_first = rasterize(
        ((geometry, 1) for geometry in geometries),
        out_shape=(HEIGHT, WIDTH),
        transform=from_origin(-180.0, 90.0, STEP, STEP),
        fill=0,
        all_touched=False,
        dtype="uint8",
    )
    land_south_first = land_north_first[::-1]
    land_count = int(np.count_nonzero(land_south_first))
    bits = np.packbits(land_south_first.reshape(-1), bitorder="little")
    MASK.parent.mkdir(parents=True, exist_ok=True)
    MASK.write_bytes(bits.tobytes())
    elapsed = max(time.perf_counter() - started, 1e-9)
    rate = COUNT / elapsed * 3600.0
    metadata = {
        "schema_version": 2,
        "name": "ZERO MERCY complete 0.1-degree global land/water grid",
        "source": "Natural Earth 1:110m country polygons",
        "resolution_degrees": STEP,
        "columns": WIDTH,
        "rows": HEIGHT,
        "cell_count": COUNT,
        "land_cell_count": land_count,
        "water_cell_count": COUNT - land_count,
        "mask_file": MASK.name,
        "mask_encoding": "row-major little-endian bitset; south-to-north rows; 1=land, 0=water",
        "mask_bytes": len(bits),
        "bounds": {"west": -180.0, "south": -90.0, "east": 180.0, "north": 90.0},
        "indexing": "index=y*3600+x; x=floor((longitude+180)/0.1); y=floor((latitude+90)/0.1)",
        "purpose": "Complete low-detail whole-Earth land/water scaffold. Detailed OSM roads/buildings and DEM elevation remain separate streamed layers.",
        "attribution": "Natural Earth public domain; country geometry source is Natural Earth 1:110m",
        "build_seconds": round(elapsed, 3),
        "cell_processing_rate_per_hour": round(rate, 1),
    }
    META.write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Built {COUNT:,} Earth cells: {land_count:,} land, {COUNT-land_count:,} water.")
    print(f"Packed mask: {len(bits):,} bytes; rasterization throughput: {rate:,.0f} cells/hour "
          f"({elapsed:.2f}s elapsed).", flush=True)
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
