# ZERO MERCY — Development Roadmap

The full vision is a long-term target. Each stage must become testable before the next one is treated as complete.

## Vision
- Cyberpunk re-imagining of the whole Earth.
- Dara / Soya as the protagonist; story choices affect the world.
- Dense cities, rural settlements, wilderness, oceans, mountains and roads.
- NPCs with routines, relationships, work, education and life stages.
- Diegetic phones, social feeds, news and television as simulated game systems.
- Driving, traversal and combat with original mechanics and a distinctive identity.
- A long branching campaign (approximately 70 hours is a design goal, not a current measured runtime).

## Milestones

### 0 — Project foundation (started)
- [x] Godot 4 project and main scene
- [x] Procedural neon city-block prototype
- [x] Basic third-person movement and camera
- [ ] Run and validate in Godot editor on target hardware

### 1 — Character and controls
- Replace capsule prototype with a production-quality Dara character.
- Create a proper skeleton, animation state machine and interaction system.
- Add accessibility and remappable controls.

### 2 — Earth data pipeline
- Import country polygons and coastlines.
- Process elevation tiles and hydrography.
- Import roads, buildings and settlements by region.
- Preserve attribution and source-license metadata.

### 3 — Planet-scale world
- Define a geographic tile grid and coordinate reference strategy.
- Convert source data into streamed Godot region assets.
- Add distance-based loading, unloading, caching and LOD.
- Validate seams, coordinates, memory use and traversal between regions.

### 4 — Cyberpunk locations
- Establish modular building, street, signage, lighting and interior kits.
- Create authored hero districts and procedural supporting districts.
- Add weather, day/night cycle and ambient city activity.

### 5 — Simulation
- Build NPC schedules and lightweight population simulation.
- Add persistent identities, relationships and selected life events.
- Simulate phone, social, news and TV content locally as game features.

### 6 — Vehicles and action
- Prototype vehicle physics and handling.
- Build original combat, enemy AI and stealth systems.
- Add missions, save/load and player progression.

### 7 — Story and polish
- Implement Dara's branching narrative and consequences.
- Performance profiling, streaming stress tests, accessibility and QA.
- Add scalable graphics presets; 9K is a high-end target, not a universal guarantee.

## Definition of done
A milestone is complete only when its feature exists in the repository, runs in the target engine, has been tested, and its limitations are documented.


## Visual realism standard — ZERO MERCY

The visual target is a high-end, grounded military-action presentation comparable in overall realism ambition to leading modern AAA shooters, while keeping ZERO MERCY's own cyberpunk identity and original assets. This is a target, not a claim that the current prototype already meets it.

### Characters
- Replace all capsule/blockout actors with original, production-quality human meshes and anatomically plausible proportions.
- Use detailed facial materials, layered skin roughness, believable eyes, hair, clothing folds, stitching, wear and dirt.
- Build a full-body animation set: locomotion, starts/stops, turns, crouch, prone, vaulting, weapon handling, hit reactions and contextual interactions.
- Use IK for feet, hands and weapon contact; avoid sliding feet and floating props.
- Add facial animation and dialogue lip-sync where story scenes require it.

### Weapons and combat presentation
- Create original, correctly proportioned weapon models with physically based metal, polymer, wood and glass materials.
- Model moving mechanisms and animate reloads, charging, recoil, magazine handling and weapon transitions as coherent hand-authored sequences.
- Ensure hands remain attached to grips and controls; use socket/IK alignment and contact checks.
- Add restrained muzzle flash, smoke, casing ejection, impact response, sound and camera feedback; effects must remain readable and performant.

### World, lighting and camera
- Use physically based materials, high-quality baked/real-time lighting as appropriate, contact shadows, reflection probes or screen-space alternatives, volumetric atmosphere where affordable, and weather/time-of-day variation.
- Use geometry and texture LODs, occlusion culling, impostors and region streaming so distant world detail does not consume near-field budgets.
- Keep a cinematic high-end preset, but provide scalable presets and dynamic resolution for lower-end hardware. A 9K output target is optional and hardware-dependent, never a baseline requirement.
- Validate visual quality with repeatable in-engine scenes, frame-time captures, memory budgets and screenshots on target hardware.

### Acceptance gates
- No placeholder capsule characters or primitive weapons in a milestone marked production-ready.
- Character locomotion and weapon animations pass visual contact/foot-sliding checks.
- Materials and lighting are reviewed in daylight, night, rain and interior test scenes.
- Performance is measured at defined hardware tiers before raising default quality.
- Use original or properly licensed models, textures, animations and audio; do not copy proprietary game assets.
