---
name: cel-shading
description: Use when writing, calibrating, or applying stylized toon shaders, crisp shadow bands, rim lights, and outlines in Godot 4.6.
---

# Cel Shading — ECHOBOUND

## Godot 4.6 `Forward+` Toon Pipeline
- **Shared Core Shader:** `EchoBoundGame/shaders/cel_shaded.gdshader` (plus stylized water shader in `EchoBoundGame/shaders/`). Inspect existing shader uniforms before introducing redundant shader variants.
- **Lighting & Shadow Banding:**
  - Use custom `light()` functions (`smoothstep` over tight shadow threshold `0.02 - 0.06`) for crisp 2-tone or 3-tone diffuse terminator bands.
  - Tint shadow regions slightly cool/desaturated rather than pure black (`0,0,0`) so silhouettes remain expressive.
  - Add view-dependent `Fresnel` rim highlight masked by `ATTENUATION` / directional alignment to separate characters from dark backdrops.
- **Outlines:**
  - Prefer inverted-hull next-pass outline materials (`cull_front` + vertex normal expansion scaled carefully for distance) OR clean screen-space depth/normal edge detection rather than heavy double-draw passes on dense foliage/city geometry.
  - Keep shader permutations low so `Forward+` doesn't stutter during gameplay.
