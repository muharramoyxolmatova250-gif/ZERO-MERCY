#!/usr/bin/env python3
"""Generate deterministic, fictional cyberpunk gameplay tiles for ZERO MERCY.

This is intentionally synthetic game data, NOT real OSM or measured DEM.
It is suitable for prototyping and runtime world generation. The 9K profile
describes rendering/material targets; it does not create 9K texture files.
"""
from __future__ import annotations

import argparse
import json
import math
import random
from pathlib import Path

COLUMNS, ROWS = 3600, 1800
TILE_COUNT = COLUMNS * ROWS
BATCH_SIZE = 256
PROFILE = {
    "visual_target": "9K_cinematic",
    "architecture": "ultra_detailed_cyberpunk",
    "pbr": True,
    "facade_layers": ["structural_frame", "glass_panels", "service_pipes",
                      "signage", "neon_strips", "balconies", "vents"],
    "lighting": ["emissive_neon", "volumetric_haze", "window_lights",
                 "street_lamps", "vehicle_lights"],
    "texture_target": "8192px_when_asset_pipeline_supports_it",
    "note": "Rendering target only; generated tile JSON contains geometry parameters, not 9K texture images."
}

def rng_for(tile_id: int) -> random.Random:
    return random.Random(((tile_id + 1) * 2654435761) & 0xFFFFFFFF)

def make_tile(tile_id: int) -> dict:
    if not 0 <= tile_id < TILE_COUNT:
        raise ValueError("tile_id outside global grid")
    rng = rng_for(tile_id)
    x, y = tile_id % COLUMNS, tile_id // COLUMNS
    west, south = -180.0 + x * 0.1, -90.0 + y * 0.1

    # Cyberpunk setting dominates. Even outer tiles retain infrastructure;
    # density varies by deterministic district classification.
    district = rng.choices(
        ["megacity_core", "high_density", "industrial_belt", "suburban_arcology", "wilderness_edge"],
        weights=[30, 35, 20, 12, 3], k=1
    )[0]
    density = {
        "megacity_core": 1.0, "high_density": 0.82,
        "industrial_belt": 0.72, "suburban_arcology": 0.48,
        "wilderness_edge": 0.18
    }[district]

    road_n = max(2, int(rng.randint(4, 12) * density))
    roads = []
    for i in range(road_n):
        kind = rng.choices(
            ["elevated_motorway", "multi_lane_avenue", "street", "service_lane", "pedestrian_skybridge"],
            weights=[12, 30, 32, 18, 8], k=1
        )[0]
        roads.append({
            "id": i, "kind": kind,
            "axis": rng.choice(["north_south", "east_west", "diagonal"]),
            "lanes": {"elevated_motorway": 6, "multi_lane_avenue": 4,
                      "street": 2, "service_lane": 1,
                      "pedestrian_skybridge": 0}[kind],
            "elevated": kind in ("elevated_motorway", "pedestrian_skybridge"),
            "neon_edge_lighting": True,
            "tunnel_segments": rng.random() < 0.22,
            "wear_level": round(rng.uniform(0.0, 0.65), 2)
        })

    building_n = max(3, int(rng.randint(28, 90) * density))
    buildings = []
    styles = ["megatower", "arcology", "residential_stack", "holographic_market",
              "industrial_foundry", "data_center", "transit_hub", "rooftop_garden"]
    for i in range(building_n):
        style = rng.choices(styles, weights=[22, 14, 18, 12, 12, 10, 8, 4], k=1)[0]
        floors = rng.choices([2, 5, 12, 24, 40, 65, 90, 120],
                             weights=[3, 8, 16, 22, 22, 16, 9, 4], k=1)[0]
        buildings.append({
            "id": i, "u": round(rng.random(), 5), "v": round(rng.random(), 5),
            "footprint_m": [round(rng.uniform(18, 110), 1), round(rng.uniform(18, 110), 1)],
            "floors": floors, "height_m": floors * round(rng.uniform(3.2, 4.4), 2),
            "style": style,
            "facade": rng.choice(["dark_glass", "titanium", "ceramic_composite", "carbon_fiber"]),
            "window_density": round(rng.uniform(0.35, 0.95), 2),
            "neon_colorway": rng.choice(["cyan_magenta", "violet_blue", "amber_red", "ice_white"]),
            "holographic_signage": rng.random() < 0.72,
            "roof_detail": rng.choice(["antenna_farm", "helipad", "HVAC", "solar_array", "drone_port"]),
            "damage": round(rng.uniform(0.0, 0.18), 2)
        })

    # Nature is present but deliberately sparse and mostly ornamental.
    tree_n = rng.randint(0, 5) if district != "wilderness_edge" else rng.randint(3, 10)
    trees = [{
        "u": round(rng.random(), 5), "v": round(rng.random(), 5),
        "species_style": rng.choice(["urban_ginkgo", "neon_bamboo", "engineered_pine"]),
        "height_m": round(rng.uniform(3.0, 13.0), 1),
        "bioluminescent_accents": rng.random() < 0.25
    } for _ in range(tree_n)]

    props_n = rng.randint(8, 24)
    props = [{
        "kind": rng.choice(["street_terminal", "drone_dock", "vending_pod",
                            "security_camera", "billboard", "charging_pylon",
                            "vent_stack", "barrier", "street_light"]),
        "u": round(rng.random(), 5), "v": round(rng.random(), 5),
        "emissive": True
    } for _ in range(props_n)]

    return {
        "tile_id": tile_id,
        "bounds_wsen": [round(west, 4), round(south, 4),
                        round(west + 0.1, 4), round(south + 0.1, 4)],
        "source": "ZERO_MERCY_FICTIONAL_PROCEDURAL_GAME_DATA",
        "is_real_osm": False, "is_measured_dem": False,
        "district": district, "density": density,
        "visual_profile": PROFILE,
        "terrain": {
            "type": "synthetic_gameplay_heightfield",
            "height_samples_m": 5,
            "surface": rng.choice(["asphalt", "concrete", "industrial_grate", "composite_pavement"])
        },
        "roads": roads, "buildings": buildings, "trees": trees,
        "street_props": props
    }

def make_batch(batch_index: int) -> dict:
    start = batch_index * BATCH_SIZE
    if batch_index < 0 or start >= TILE_COUNT:
        raise ValueError("batch index outside global grid")
    end = min(start + BATCH_SIZE, TILE_COUNT)
    return {
        "schema": "zero-mercy-cyberpunk-tile-batch-v1",
        "grid": {"columns": COLUMNS, "rows": ROWS, "tile_degrees": 0.1,
                 "total_tiles": TILE_COUNT},
        "batch_index": batch_index, "batch_size": end - start,
        "provenance": "FICTIONAL_GAME_DATA_NOT_REAL_WORLD_MAPPING",
        "tiles": [make_tile(i) for i in range(start, end)]
    }

def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--batch", type=int, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    data = make_batch(args.batch)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(data, separators=(",", ":")), encoding="utf-8")
    print(f"batch={args.batch} tiles={data['batch_size']} buildings={sum(len(t['buildings']) for t in data['tiles'])} trees={sum(len(t['trees']) for t in data['tiles'])}")

if __name__ == "__main__":
    main()
