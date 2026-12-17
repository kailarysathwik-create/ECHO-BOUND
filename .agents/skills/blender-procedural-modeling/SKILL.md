---
name: blender-procedural-modeling
description: Use when writing Blender 5.1 Python (bpy) procedural modeling, UV unwrap, material setup, and deterministic GLB export scripts.
---

# Blender Procedural Modeling — ECHOBOUND

## Execution Paths
- **Headless / Autonomous Batch (Default):**
  ```powershell
  & "C:\Program Files\Blender Foundation\Blender 5.1\blender.exe" -b --python "S:\ECHO BOUND\Tools\asset_factory\<script>.py" -- <args>
  ```
- **Interactive GUI Inspection:** Use `# blender` MCP (`execute_blender_code`, `get_scene_info`, `look`) when Blender 5.1 GUI addon server (`127.0.0.1:9876`) is running.

## Blender 5.1 `bpy` Best Practices
1. **Clean Scene Reset:** Start headless generators with `bpy.ops.wm.read_factory_settings(use_empty=True)` and set `scene.unit_settings.system = 'METRIC'`, `scale_length = 1.0`.
2. **Blender 5.x Node/Shader Compatibility:** Always verify socket names defensively (`bsdf.inputs.get("Base Color")`, `Metallic`, `Roughness`, `Emission Color` — avoid removed Blender 3.x `Emission` socket name without fallback).
3. **Bmesh First:** Build procedural geometry cleanly via `bmesh` (`bmesh.ops.bevel`, `inset_region`, `extrude_face_region`, `recalc_face_normals`) rather than brittle edit-mode selection toggles.
4. **Transform & Origin Discipline:**
   - Shift mesh vertices so bottom sits cleanly at `Z = 0` and X/Y bounds are centered around `(0, 0)` for floor props.
   - Apply rotation/scale (`transform_apply(location=False, rotation=True, scale=True)`).
5. **UV Unwrapping:** Always generate UVs (`smart_project(angle_limit=..., island_margin=0.02)` or explicit seams + `unwrap`) so `TEXCOORD_0` exists in GLB.
6. **Preserve Both `.blend` and `.glb`:** Save working source to `S:\ECHO BOUND\Models/.../*.blend` and export `.glb` (`export_format='GLB'`, `export_yup=True`, `export_apply=True`, `export_materials='EXPORT'`) to `S:\ECHO BOUND\EchoBoundGame\assets/.../`.
