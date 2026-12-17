---
description: Stylized low-poly cel-shaded visual pipeline and Blender-to-Godot asset standards
---

# Low-Poly & Cel-Shading Art Rules

1. **Dimensional Scale:** Model 1 Blender unit = 1 meter (`Metric`, scale `1.0`). Apply transforms (`Ctrl+A` / `bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)`) before exporting.
2. **Canonical Origins:**
   - Static architectural/prop meshes: origin at bottom-center `(0, 0, 0)` resting on `+Z` up in Blender (converted to `+Y` up on GLTF/GLB export).
   - Articulated modular parts: origin at pivot joint.
3. **Topology & Poly Budget:**
   - Props: `200 - 2,500` triangles.
   - Structural modules: `300 - 4,000` triangles.
   - Characters: `5,000 - 15,000` triangles cleanly weighted.
   - No NaN vertices, degenerate zero-area faces, or unapplied negative scales.
4. **UVs & Cel Shading:**
   - Every exported mesh MUST have valid UV coordinates (`TEXCOORD_0`) packed within `[0, 1]` or trimmed cleanly for crisp color bands.
   - Use shared cel shaders (`EchoBoundGame/shaders/cel_shaded.gdshader` or compatible stepped-diffuse materials) with crisp rim highlights and dark value-shifted outlines. Avoid noisy photoreal micro-normal maps that clash with cel bands.
5. **Mandatory GLB Export Format:** Export GLB (`export_format='GLB'`, `export_yup=True`, `export_apply=True`, tangents/normals valid) and pass `Tools/asset_factory/validate_glb.py`.
