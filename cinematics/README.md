# ZERO MERCY — Blender cinematics

This folder contains a procedural Blender scene and a GitHub Actions render pipeline.

## First cinematic: "The Last Hope"
- 3D cyberpunk city at night, wet street, neon, atmospheric rain and a slow camera push.
- Dara wears a pulled-up white hood, white outerwear, black trousers, white shoes and silver-white hair.
- This is a procedural proof-of-concept, not the final AAA character/asset pass. It uses generated geometry; production cinematics will need a properly modeled and rigged character, facial rig, authored city assets, sound design and dialogue.

## Render
Open Actions → ZERO MERCY Blender Cinematic Preview → Run workflow.
Choose 120 frames (5 seconds) at 960×540 for the first preview. The MP4 and Blender project are uploaded as a workflow artifact for 14 days.

The workflow installs Blender and FFmpeg on a hosted Ubuntu runner; Blender renders headlessly and FFmpeg encodes the frames into MP4. No local Blender installation is required.
