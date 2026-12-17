"""GLB Asset QA Validator for ECHOBOUND Asset Factory.

Validates:
- Valid glTF 2.0 binary container & JSON via pygltflib
- Valid finite geometry via trimesh
- UV coordinates (TEXCOORD_0) present on all primitives
- Material slots >= 1
- Sensible meter bounds & floor-centered origin (Y_min ~= 0, X/Z centered ~= 0)
- Low-poly triangle budget
"""
import argparse
import json
import sys
from pathlib import Path

import numpy as np
import pygltflib
import trimesh


def validate_glb(
    glb_path: Path,
    min_tris: int = 12,
    max_tris: int = 5000,
    min_dim: float = 0.2,
    max_dim: float = 10.0,
    origin_tolerance: float = 0.025,
) -> dict:
    errors: list[str] = []

    if not glb_path.exists():
        raise FileNotFoundError(f"GLB file does not exist: {glb_path}")
    file_bytes = glb_path.stat().st_size
    if file_bytes < 128:
        errors.append(f"GLB file suspiciously small: {file_bytes} bytes")

    gltf = pygltflib.GLTF2().load(str(glb_path))
    if not gltf.meshes:
        errors.append("No meshes found in GLB")
    if not gltf.materials:
        errors.append("No materials found in GLB")

    missing_uv_primitives = 0
    primitive_count = 0
    for mesh in gltf.meshes or []:
        for prim in mesh.primitives or []:
            primitive_count += 1
            attrs = prim.attributes
            if getattr(attrs, "TEXCOORD_0", None) is None:
                missing_uv_primitives += 1
    if primitive_count == 0:
        errors.append("No mesh primitives found")
    if missing_uv_primitives > 0:
        errors.append(f"{missing_uv_primitives} primitive(s) missing TEXCOORD_0 UVs")

    loaded = trimesh.load(str(glb_path), force="mesh")
    if not isinstance(loaded, trimesh.Trimesh):
        errors.append(f"Expected Trimesh, got {type(loaded).__name__}")
        return {"ok": False, "errors": errors}

    verts = np.asarray(loaded.vertices)
    faces = np.asarray(loaded.faces)
    if verts.size == 0 or faces.size == 0:
        errors.append("Empty vertices or faces")
    if not np.all(np.isfinite(verts)):
        errors.append("Non-finite (NaN/Inf) vertex coordinates found")

    tri_count = int(len(faces))
    if tri_count < min_tris or tri_count > max_tris:
        errors.append(f"Triangle count {tri_count} outside budget [{min_tris}, {max_tris}]")

    bounds = loaded.bounds
    min_b, max_b = bounds[0], bounds[1]
    extents = loaded.extents

    for axis, val in zip(("X", "Y", "Z"), extents):
        if val < min_dim or val > max_dim:
            errors.append(f"Extent {axis}={val:.4f}m outside [{min_dim}, {max_dim}]")

    center_x = float((min_b[0] + max_b[0]) * 0.5)
    center_z = float((min_b[2] + max_b[2]) * 0.5)
    floor_y = float(min_b[1])

    if abs(center_x) > origin_tolerance:
        errors.append(f"Origin X offset {center_x:.4f}m exceeds tolerance {origin_tolerance}m")
    if abs(center_z) > origin_tolerance:
        errors.append(f"Origin Z offset {center_z:.4f}m exceeds tolerance {origin_tolerance}m")
    if abs(floor_y) > origin_tolerance:
        errors.append(f"Floor Y_min={floor_y:.4f}m exceeds tolerance {origin_tolerance}m")

    report = {
        "ok": len(errors) == 0,
        "path": str(glb_path),
        "bytes": file_bytes,
        "mesh_count": len(gltf.meshes or []),
        "primitive_count": primitive_count,
        "material_names": [m.name for m in (gltf.materials or [])],
        "vertices": int(len(verts)),
        "triangles": tri_count,
        "extents_m": [round(float(x), 4) for x in extents],
        "bounds_min_m": [round(float(x), 4) for x in min_b],
        "bounds_max_m": [round(float(x), 4) for x in max_b],
        "uv_present": missing_uv_primitives == 0,
        "errors": errors,
    }
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate ECHOBOUND GLB asset.")
    parser.add_argument("glb_path", type=Path)
    parser.add_argument("--max-tris", type=int, default=5000)
    args = parser.parse_args()

    report = validate_glb(args.glb_path, max_tris=args.max_tris)
    print(json.dumps(report, indent=2))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
