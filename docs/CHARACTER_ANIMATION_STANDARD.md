# ZERO MERCY character animation standard

## Combat feel
- Weapon firing combines a fast weapon-hand impulse with a short, separate camera impulse.
- Recoil returns smoothly while mouse-look remains independent.
- Aim and reload transitions use eased motion rather than instant pose changes.

## Facial performance
`scripts/characters/facial_animation_controller.gd` drives imported face meshes with authored blend shapes. It supports neutral, happy, angry, sad, surprised and fear presets, a talking/jaw input, and randomized blinking. Missing face meshes are handled safely.

The current prototype characters are procedural geometric stand-ins. They do not yet contain scanned human heads, facial topology, skin shading, or authored facial blend shapes. The controller becomes visibly expressive only after a rigged face asset with matching blend-shape names is integrated. This is not a claim that the current prototype already matches a modern AAA game's facial animation.

## Performance
- Only nearby, active characters should run full-rate facial updates.
- Distant NPCs should use reduced update rates and simplified face materials.
- Imported animation clips and blend-shape counts must be profiled on target laptops before enabling them for crowds.
