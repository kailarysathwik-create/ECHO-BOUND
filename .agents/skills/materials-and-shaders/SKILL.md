---
name: materials-and-shaders
description: Use when authoring Godot ShaderMaterials, Blender-to-Godot material mappings, trim sheets, or stylized surface response.
---

# Materials & Shaders — ECHOBOUND

## Blender -> Godot Material Bridge
- In Blender, name material slots intentionally using semantic tokens:
  - `M_Metal_Dark`, `M_Panel_Main`, `M_Trim_Accent`, `M_Emissive_Cyan`, etc.
  - Keep Roughness in stylized bands (`0.25 - 0.45` painted metal, `0.65 - 0.90` concrete/fabric) so toon specular highlights read predictably.
- In Godot, override imported GLB `StandardMaterial3D` slots cleanly via reusable `.tres` `ShaderMaterial` presets referencing `EchoBoundGame/shaders/cel_shaded.gdshader` inside wrapper `.tscn` prefabs rather than mutating imported `.glb` internals directly.
- Never load duplicate shader compilations per instance: share one `Shader` resource and pass per-variant `uniform` differences via `ShaderMaterial` presets or `instance_uniform`s (Godot 4.3+ instance uniforms cut draw/pipeline state switches).
