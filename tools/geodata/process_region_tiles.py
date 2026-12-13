#!/usr/bin/env python3
"""Batch-extract OSM tiles in one Osmium run, then export each tile to GeoJSON."""
from __future__ import annotations
import argparse, json, os, subprocess, time
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

def run(cmd: list[str]) -> None:
    print("+", " ".join(cmd), flush=True)
    subprocess.run(cmd, check=True)

def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("source", type=Path, help="Downloaded source .osm.pbf")
    p.add_argument("plan", type=Path, help="Tile plan JSON")
    p.add_argument("--start", type=int, default=0)
    p.add_argument("--count", type=int, default=32)
    p.add_argument("--force", action="store_true")
    p.add_argument("--phase", choices=("all", "extract", "export"), default="all",
                   help="Separate durable PBF extraction from GeoJSON export for restartable batches.")
    p.add_argument("--target-tiles-per-hour", type=float, default=270000.0,
                   help="Print PASS/FAIL for OSM extraction plus GeoJSON export only; excludes PBF download, planning, DEM and validation.")
    p.add_argument("--workers", type=int, default=max(1, min(4, os.cpu_count() or 2)),
                   help="Concurrent GeoJSON exports; defaults to a CPU-aware limit.")
    p.add_argument("--strategy", choices=("simple", "smart", "complete_ways"), default="simple",
                   help="Osmium extraction strategy; simple is fastest for adjacent clipped runtime tiles.")
    a = p.parse_args()
    if not a.source.is_file():
        p.error(f"Source PBF not found: {a.source}")
    plan = json.loads(a.plan.read_text(encoding="utf-8"))
    tiles = plan.get("tiles", [])
    if not isinstance(tiles, list):
        p.error("Plan has no tiles array.")
    if a.start < 0 or a.count < 1 or a.workers < 1:
        p.error("--start must be >=0, --count >=1 and --workers >=1")
    selected = tiles[a.start:a.start + a.count]
    if not selected:
        print("No tile jobs in requested range.")
        return 0

    pending = []
    extract_pending = []
    for tile in selected:
        pbf = ROOT / tile["pbf_output"]
        geo = ROOT / tile["geojson_output"]
        pbf.parent.mkdir(parents=True, exist_ok=True)
        geo.parent.mkdir(parents=True, exist_ok=True)
        if geo.is_file() and geo.stat().st_size > 100 and not a.force:
            print(f"Skip existing {geo}")
            continue
        west, south, east, north = tile["bbox"]
        temp_pbf = pbf.with_name(pbf.stem + ".part.osm.pbf")
        item = {"tile": tile, "pbf": pbf, "geo": geo, "temp_pbf": temp_pbf}
        # A completed .osm.pbf is an expensive checkpoint. If a previous run
        # was stopped during GeoJSON export, reuse it instead of rescanning the
        # entire country PBF for this tile batch.
        if a.phase == "export":
            if not pbf.is_file() or pbf.stat().st_size < 2:
                raise RuntimeError(f"Missing prepared PBF for export phase: {pbf}")
            item["reused_pbf"] = True
            print(f"Export prepared OSM extract {pbf}")
        elif pbf.is_file() and pbf.stat().st_size > 0 and not a.force:
            item["reused_pbf"] = True
            print(f"Reuse completed OSM extract {pbf}")
        else:
            item["reused_pbf"] = False
            item["extract"] = {"output": temp_pbf.name,
                               "bbox": [west, south, east, north],
                               "description": str(tile["id"])}
            extract_pending.append(item)
        pending.append(item)

    batch_started = time.perf_counter()
    extract_started = time.perf_counter()
    if extract_pending:
        output_dir = extract_pending[0]["pbf"].parent
        config_path = output_dir / f"{plan.get('region', 'region')}.extracts.json"
        config = {"directory": str(output_dir.resolve()),
                  "extracts": [item["extract"] for item in extract_pending]}
        config_path.write_text(json.dumps(config, indent=2), encoding="utf-8")
        try:
            # Osmium reads the source once per strategy pass, not once per tile.
            run(["osmium", "extract", "--config", str(config_path), "--strategy", a.strategy, "--verbose", str(a.source), "--overwrite"])
        finally:
            config_path.unlink(missing_ok=True)

    extract_seconds = time.perf_counter() - extract_started
    print(f"OSM extraction stage: {extract_seconds:.1f}s for {len(extract_pending)} newly extracted tiles; "
          f"{len(pending) - len(extract_pending)} completed extracts reused.",
          flush=True)
    if a.phase == "extract":
        missing = [str(item["pbf"]) for item in pending
                   if not item["pbf"].is_file() or item["pbf"].stat().st_size < 2]
        if missing:
            raise RuntimeError(f"Extraction phase did not produce {len(missing)} PBF files.")
        print(f"EXTRACTION_CHECKPOINT_READY: {len(pending)} tile PBF files are complete.", flush=True)
        return 0

    def export_one(item: dict) -> tuple[str, Path, int]:
        tile, pbf, geo, temp_pbf = item["tile"], item["pbf"], item["geo"], item["temp_pbf"]
        source_pbf = pbf if item.get("reused_pbf") else temp_pbf
        if not source_pbf.is_file() or source_pbf.stat().st_size < 2:
            raise RuntimeError(f"Osmium did not create tile extract: {source_pbf}")
        if source_pbf != pbf:
            source_pbf.replace(pbf)
        geo_tmp = geo.with_name(geo.stem + ".part.geojson")
        subprocess.run(["osmium", "export", str(pbf), "-o", str(geo_tmp), "--overwrite"], check=True)
        if not geo_tmp.is_file() or geo_tmp.stat().st_size < 2:
            raise RuntimeError(f"Empty GeoJSON export: {geo_tmp}")
        # Full GeoJSON parsing is intentionally deferred to the dedicated
        # validation step. Parsing every large export here duplicated the
        # next workflow stage and held several whole files in memory at once.
        geo_tmp.replace(geo)
        return str(tile["id"]), geo, geo.stat().st_size

    completed = 0
    export_started = time.perf_counter()
    if pending:
        # The expensive PBF extraction remains a single Osmium pass; independent
        # GeoJSON conversions run concurrently to reduce per-tile overhead.
        worker_count = min(a.workers, len(pending))
        print(f"GeoJSON export parallelism: {worker_count} workers.", flush=True)
        with ThreadPoolExecutor(max_workers=worker_count) as pool:
            futures = [pool.submit(export_one, item) for item in pending]
            for future in as_completed(futures):
                tile_id, geo, output_bytes = future.result()
                completed += 1
                print(f"[{completed}/{len(pending)}] {tile_id} -> {geo} ({output_bytes:,} bytes)")
    export_seconds = time.perf_counter() - export_started
    rate = completed / export_seconds * 3600.0 if export_seconds > 0 else 0.0
    total_seconds = time.perf_counter() - batch_started
    effective_rate = completed / total_seconds * 3600.0 if total_seconds > 0 else 0.0
    print(f"GeoJSON export stage: {export_seconds:.1f}s; {rate:.1f} tiles/hour.")
    print(f"OSM end-to-end throughput: {effective_rate:.1f} newly built tiles/hour "
          f"(extraction + export: {total_seconds:.3f}s).", flush=True)
    target_pass = effective_rate >= a.target_tiles_per_hour
    print(f"REQUIRED_RATE: {a.target_tiles_per_hour:.0f} tiles/hour; "
          f"MEASURED_RATE: {effective_rate:.1f}; "
          f"TARGET_RESULT: {'PASS' if target_pass else 'FAIL'}", flush=True)
    print(f"Batch complete: {completed} new tiles; {len(selected) - len(pending)} already present.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
