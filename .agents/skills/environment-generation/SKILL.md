---
name: environment-generation
description: Use when building modular city kits, parkour greybox courses, CSG blockouts, or procedural level layout tools in ECHOBOUND.
---

# Environment Generation — ECHOBOUND

## Level Design & Traversal Metrics
Keep city geometry aligned to Kai's parkour constants so every gap feels fair and rhythmic:
- **Vaultable obstacles:** `0.6m - 1.25m` high, clean top landing clearance (`>= 1.0m` depth).
- **Ledge grab / climb:** `1.8m - 2.8m` vertical reach; flat outer collision faces (`>= 0.25m` bevel or flush top trim).
- **Wall-run panels:** Straight planar walls `>= 4.0m` wide, clean `90°` or slight bank normals, placed `1.5m - 5.5m` lateral gap from adjacent roofs.
- **Slide gaps:** `1.05m` under-clearance height (`>= 1.2m` width).

## Tooling Workflow
1. Rapid blockout via `csg_blockout` (`CSGBox3D` / stairs / ramps) or parametric generation in `levels/vertical_slice/city_generator.gd`.
2. Replace greybox modules with baked GLB kit pieces (`EchoBoundGame/assets/`) using `MultiMeshInstance3D` for repeated signage, vents, AC units, or crates to keep draw calls minimal.
3. Add explicit `StaticBody3D` / simple `BoxShape3D` / `ConvexPolygonShape3D` collision rather than slow `ConcavePolygonShape3D` trimeshes for rectangular props.
