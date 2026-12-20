# ZERO MERCY

**An ambitious cyberpunk open-world project built with Godot 4.**

ZERO MERCY is planned as a planet-scale open-world game set on a cyberpunk version of Earth. The 9K target is an aspirational high-end mode; actual resolution and frame rate depend on hardware.

## Current development stage

Stage 1 — Core Game Foundation implementation is complete. Stage 2 — Real Earth geography foundation is implemented: a standalone globe scene, Natural Earth country-boundary downloader, WGS84-style coordinate helpers, and a regional OSM tile pipeline are in the repository. It includes a third-person controller, player health and stamina, a basic hitscan weapon, a live HUD, a data-driven prologue objective chain, a local save manager and a procedural cyberpunk blockout city.

**Verification note:** Stage 1 implementation is complete; automated Godot 4.3 headless validation and an end-to-end playtest are still required before runtime correctness is certified. The protagonist is currently a capsule blockout, not the final character model. See [docs/STAGE_1_CORE_FOUNDATION.md](docs/STAGE_1_CORE_FOUNDATION.md) for the acceptance checklist and known limitations.

## Run it

1. Install Godot 4.3 or newer.
2. Clone this repository and open the folder containing `project.godot`.
3. Press F5 to run the project.

Controls:
- `W A S D` — move
- Mouse — look around
- `Shift` — sprint (consumes stamina)
- `Space` — jump
- `E` — inspect the signal beacon when nearby
- Left mouse button — fire
- `R` — reload
- `Esc` — release the mouse; click to capture again

## 10-stage production roadmap

1. Core game foundation
2. Real Earth geography
3. Cyberpunk cities and infrastructure
4. Graphics, lighting and atmosphere
5. Living NPC simulation
6. Vehicles and connected-world devices
7. Combat and enemy AI
8. Main story and campaign
9. Integration, optimization and QA
10. Final release candidate

Each stage is announced as complete only after its implementation and acceptance checks are finished. A commit alone is not proof of runtime correctness.

## Project principles

- Stream Earth in regions rather than loading the entire planet at once.
- Keep quality scalable for different PCs.
- Use properly licensed and attributed geographic data.
- Never present placeholders as finished systems or real online services.

Stage 2 is a foundation, not a claim that all global street/building/terrain data has been downloaded or that seamless planet-wide gameplay is complete. See [docs/STAGE_2_EARTH_MAP.md](docs/STAGE_2_EARTH_MAP.md), [docs/ROADMAP.md](docs/ROADMAP.md), [docs/STAGE_1_CORE_FOUNDATION.md](docs/STAGE_1_CORE_FOUNDATION.md), and [docs/GLOBAL_TILE_PIPELINE.md](docs/GLOBAL_TILE_PIPELINE.md).


## World production progress

- Stage 2: Earth geography foundation includes a globe renderer, country-boundary source downloader, WGS84-style coordinate helpers, regional OSM preparation/streaming, and a DEM elevation import pipeline. Actual worldwide datasets are not bundled; full detailed Earth coverage, seamless globe-to-ground travel, and runtime validation remain open.
- Stage 3: A seeded cyberpunk district generator is integrated into the main gameplay scene, with neon road grids, variable-height towers, facade lights, rooftop details, and optional building collision. This is a visual foundation, not a finished city simulation or AAA environment.
- See [Stage 2 Earth map](docs/STAGE_2_EARTH_MAP.md), [DEM terrain import](docs/DEM_TERRAIN_IMPORT.md), and [Stage 3 cyberpunk cities](docs/STAGE_3_CYBERPUNK_CITIES.md).


## Latest world-building updates (2026-11-22)

- DEM conversion now preserves geographic placement relative to the configured longitude/latitude anchor; the Godot terrain loader applies that origin and can build collision from the terrain mesh.
- Cyberpunk facade windows are batched with MultiMesh to reduce object/draw-call overhead.
- OSM-derived roads now receive cyan/magenta neon strips, and imported OSM building meshes receive collision shapes.
- These changes improve the technical foundations for Stages 2 and 3. They do not mean the complete global map or a production-scale finished city has been delivered: actual source datasets still need to be downloaded, processed, visually checked, and profiled in Godot.


## Global tile runtime integration

The gameplay scene now uses a hybrid Earth runtime: committed cyberpunk descriptor batches are loaded on demand, nearby tiles are converted into 3D geometry, and verified OSM/DEM cells are overlaid when source files exist. Coverage and provenance limits are documented in [Global tile-to-game map integration](docs/GLOBAL_TILE_TO_GAME_MAP.md). This does not mean all 6.48 million cells have real OSM/DEM coverage.

## Global data acquisition and stage verification

See [Global Earth data acquisition](docs/GLOBAL_EARTH_DATA_ACQUISITION.md) for the Natural Earth country-boundary downloader, Geofabrik regional OSM workflow, DEM import steps, source licensing, and the acceptance checklist. The main scene's unreachable legacy city-generation code has been removed; the seeded NeoCity district generator is the active city path. Automated smoke tests exist for the globe, DEM terrain and district generator, but their GitHub Actions result must be checked before calling them passed. The repository does not yet contain complete planet-wide processed map data or a production-finished city simulation.


## Earth map and living city controls

- Press **M** during gameplay to open/close the 3D Earth overview. Mouse wheel zooms; the globe rotates automatically.
- Before viewing country landmasses, download Natural Earth data: `python tools/geodata/download_natural_earth.py --scale 110m`.
- The procedural NeoCity district spawns ambient pedestrians and four looping electric vehicles. These are foundational ambient agents, not a full life simulation or traffic AI.
- The headless stage test checks globe scene loading, DEM mesh/collision creation, city geometry, pedestrian and vehicle counts. A successful CI run is still required before treating this test as passed.


## Latest stage hardening

- The tile planner now derives a runtime grid-cell size from the geographic tile width at the anchor latitude; the Godot region streamer reads the same value from the generated index. This reduces key collisions between adjacent longitude tiles.
- The geographic pipeline test now asserts unique tile keys and runtime grid metadata.
- The Godot stage smoke test now also checks that pedestrian and vehicle agents actually move and that pressing M in the main gameplay scene opens the Earth overview.
- These are code-level acceptance checks. The project is not declared complete until the GitHub Actions run passes and real global source datasets have been downloaded, processed, visually inspected and profiled.
