# ZERO MERCY vehicle visual standard

The starter cyber coupe uses a layered real-time PBR setup:

- Metallic body paint with a clearcoat layer for tighter specular highlights.
- Coated cyan glazing with a lower roughness value.
- Emissive white headlamp lenses and red rear lamps.
- Forward SpotLight3D beams with shadows disabled to limit the per-vehicle shadow cost.
- Neon side sills and rear diffuser details.

This is a procedural prototype material pass, not a photogrammetry asset or a claim of ray-traced reflections. Final appearance still depends on the active WorldEnvironment, reflection probes, renderer, display resolution, and runtime hardware. The 9K profile remains a target preset, not native 9K rendering.
