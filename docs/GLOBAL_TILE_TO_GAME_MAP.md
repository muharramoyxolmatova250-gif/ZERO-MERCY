# ZERO MERCY — global tile runtime integration

## What the game now reads

The main gameplay scene starts `scripts/world/hybrid_earth_runtime.gd`. It owns two aligned layers:

1. **Cyberpunk tile layer:** `procedural_earth_streamer.gd` asks `ProceduralTileProvider` for the tiles around Dara. The provider reads the committed gzip JSON archives for batch indices 1600–2399 (tile IDs 409,600–614,399), decompresses one batch on demand, and caches that batch. The descriptor is normalized into runtime terrain, road, building, and prop data. For tile IDs without a committed archive, the provider creates deterministic procedural fallback data.
2. **Verified geography overlay:** when `data/world/region_tiles.json` exists, `region_streamer.gd` loads OSM GeoJSON and float32 DEM files that are actually present. The overlay is source-backed; missing files are not represented as real geography.

**Geographic limitation of the stored archive range:** IDs 409,600–614,399 are row-major global-grid IDs, not a globally scattered sample. They span grid rows 113–170 (approximately 78.7°S to 73.0°S), mostly Antarctica and the Southern Ocean. They therefore do not represent 204,800 evenly distributed cities around Earth. The runtime can generate any other global cell procedurally, and the separate OSM/DEM index supplies source-backed regional cells where available.

## Runtime geometry and budgets

- 0.1-degree global grid: 3,600 columns × 1,800 rows (6,480,000 logical cells).
- Only nearby tiles are instantiated; the procedural layer keeps a 3×3 neighborhood, queues at most two new chunks per frame, and unloads beyond its retention radius.
- Tile meshes include synthetic heightfield geometry and ground collision; roads are generated from each archived road descriptor; building footprints/heights become 3D structures with collision; roof neon and street props are rendered as game geometry.
- The OSM/DEM overlay has its own capped streaming budget (36 loaded regions, two region operations per frame).

## Verified data coverage in this repository snapshot

- Compressed cyberpunk descriptor archives: 800 batches × 256 = 204,800 stored descriptors for IDs 409,600–614,399. These are fictional game descriptors, **not** OSM or measured DEM.
- The runtime index contains 70,641 planned regional cells.
- A repository-tree check found 843 cells with both OSM GeoJSON and DEM files committed. The initial Andijan-area cells around the player spawn have OSM and DEM files.
- The index is a coverage plan, not proof that all 70,641 cells have data. The full 614,400-ID prefix is not stored as one contiguous archive; unarchived IDs are generated procedurally at runtime.

## Data provenance

- OSM-derived features: © OpenStreetMap contributors; follow ODbL 1.0 attribution/share-alike requirements.
- DEM files: use the source and license recorded by the geodata pipeline.
- Procedural descriptors and synthetic heightfields are game fiction and must never be labeled as measured terrain or real map features.

## Validation

The Godot CI workflow runs:
- the global tile provider test, including archived IDs 512,000 and 614,399;
- the hybrid runtime wiring test;
- the project import and headless startup smoke test.

A green CI run is required before calling the integration runtime-validated. Performance and visual quality still require a playable build and profiling on target hardware.
