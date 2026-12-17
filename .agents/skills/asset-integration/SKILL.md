---
name: asset-integration
description: Use when exporting GLB meshes from Blender 5.1, validating geometry/UVs/scale, generating collision, and wrapping prefabs in Godot 4.6.
---

# Asset Integration — ECHOBOUND

## End-to-End Asset Factory Pipeline
Always route new 3D props and environment kit pieces through `Tools/asset_factory/`:
1. **Blender Generation / Prep:**
   - Source `.blend` saved under `S:\ECHO BOUND\Models/.../`.
   - Exported `.glb` placed under `S:\ECHO BOUND\EchoBoundGame\assets/<category>/<asset_name>/<asset_name>.glb` (`snake_case`).
2. **Pre-Import GLB QA (`Tools/asset_factory/validate_glb.py`):**
   - Verifies finite non-NaN vertices, positive bounds within expected tolerances, origin alignment (floor at `Y = 0` after glTF `+Y` up transform), valid `TEXCOORD_0` UVs, material slot presence, and polycount budget.
3. **Godot Import & Reusable Wrapper Scene:**
   - Trigger headless Godot import (`--headless --editor --quit` or resource import pipeline) and instantiate into a wrapper `.tscn` (`StaticBody3D` / `Node3D` root -> `MeshInstance3D` -> `CollisionShape3D`).
   - Apply shared `cel_shaded.gdshader` overrides in the wrapper `.tscn` instead of editing imported GLB files manually.
4. **Validation Gate:** Confirm the `.tscn` instantiates cleanly in headless Godot with zero missing `res://` dependencies or parser warnings.
