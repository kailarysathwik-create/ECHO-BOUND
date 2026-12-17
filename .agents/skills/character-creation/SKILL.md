---
name: character-creation
description: Use when sculpting, retopologizing, UV-mapping, or customizing stylized low-poly playable characters and NPCs in ECHOBOUND.
---

# Character Creation — ECHOBOUND

## Visual & Technical Standards
- **Proportions & Silhouette:** Stylized heroic athletic proportions readable at third-person camera distance (tall legs for vault/stride clarity, bold jacket/scarf/hood silhouettes, minimal high-frequency surface noise).
- **Scale & Facing:** `~1.75m - 1.85m` standing height in Blender (`+Z` up, character facing `-Y` in Blender -> `-Z` forward in Godot `+Y` up!).
- **Topology:**
  - Clean edge loops around shoulders, elbows, hips, knees, ankles, and waist (`3+` loops per bending joint) to prevent collapsing geometry during parkour rolls, slides, and wall-runs.
  - Budget: `6,000 - 14,000` triangles for hero characters; `3,000 - 7,000` triangles for NPCs.
- **Material Slots:** Split crisp material zones (`Skin`, `Jacket`, `Pants`, `Trim/Accent`, `Emissive`) with flat/palette textures or vertex/UV trims so cel-shading bands stay clean without texture shimmer.
- **Preservation Rule:** Do NOT overwrite `CHARACTERS/` master sources or `EchoBoundGame/entities/player/` character meshes without explicit instruction; prototype new variants in `Models/characters/` first.
