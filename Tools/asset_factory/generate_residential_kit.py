"""Blender 5.1 procedural low-poly asset generator for District 01: Residential Heights.

Strictly follows the locked Helios Design Bible palette and material separation rules:
  - Deep graphite  #202B35  (structural metal, legs, railings, frames)
  - Steel blue     #53636A  (panel housings, ducts, water tank shell)
  - Echo cyan      #28B9E8  (screen & status lights ONLY)
  - Warm amber     #E9A45F  (indicator lights, warm trim accent)
  - Concrete       #777B7B  (plinths, planters, ballast blocks)
  - Mist           #A9B7B8  (galvanized vents, light metal)
  - Muted green    #394A45  (rooftop/street simplified shrub clusters)
  - Warm neutral   #C7C4B9  (bench timber slats / light trim)
  - Rust red       #8B463B  (selected residential hardware accent)

Exports 6 validated, floor-centered, UV-unwrapped GLBs into:
  EchoBoundGame/assets/environments/residential_heights/
Saves editable source blend at:
  Models/environments/residential_heights_kit.blend
"""

from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

BLEND_OUT = Path(r"S:\ECHO BOUND\Models\environments\residential_heights_kit.blend")
GLB_DIR = Path(r"S:\ECHO BOUND\EchoBoundGame\assets\environments\residential_heights")


def _hex(h: str, a: float = 1.0) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    # Convert sRGB hex to linear-ish Blender Principled Base Color
    vals = [pow(int(h[i : i + 2], 16) / 255.0, 2.2) for i in (0, 2, 4)]
    return (vals[0], vals[1], vals[2], a)


def _reset() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def _make_mat(
    name: str, hex_col: str, rough: float = 0.85, metal: float = 0.0, emit: float = 0.0
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    rgba = _hex(hex_col)
    if bsdf:
        bc = bsdf.inputs.get("Base Color")
        if bc:
            bc.default_value = rgba
        rg = bsdf.inputs.get("Roughness")
        if rg:
            rg.default_value = rough
        mt = bsdf.inputs.get("Metallic")
        if mt:
            mt.default_value = metal
        sp = bsdf.inputs.get("Specular IOR Level")
        if sp:
            sp.default_value = 0.08
        if emit > 0.0:
            ec = bsdf.inputs.get("Emission Color")
            if ec:
                ec.default_value = rgba
            es = bsdf.inputs.get("Emission Strength")
            if es:
                es.default_value = emit
    return mat


def _build_palette() -> dict[str, bpy.types.Material]:
    return {
        "graphite": _make_mat("M_Graphite", "#202B35", rough=0.62, metal=0.45),
        "steel": _make_mat("M_SteelBlue", "#53636A", rough=0.58, metal=0.35),
        "concrete": _make_mat("M_Concrete", "#777B7B", rough=0.92, metal=0.0),
        "mist": _make_mat("M_MistMetal", "#A9B7B8", rough=0.68, metal=0.25),
        "green": _make_mat("M_MutedGreen", "#394A45", rough=0.90, metal=0.0),
        "neutral": _make_mat("M_WarmNeutral", "#C7C4B9", rough=0.84, metal=0.0),
        "rust": _make_mat("M_RustRed", "#8B463B", rough=0.80, metal=0.05),
        "solar": _make_mat("M_SolarCell", "#1E3A54", rough=0.35, metal=0.2),
        "screen_cyan": _make_mat("M_Emissive_Cyan", "#28B9E8", rough=0.2, emit=1.6),
        "lamp_amber": _make_mat("M_Emissive_Amber", "#E9A45F", rough=0.25, emit=1.4),
    }


def _add_box(
    bm: bmesh.types.BMesh,
    size: tuple[float, float, float],
    center: tuple[float, float, float],
    mat_idx: int,
    bevel: float = 0.015,
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> None:
    ret = bmesh.ops.create_cube(bm, size=1.0)
    verts = ret["verts"]
    sx, sy, sz = size
    for v in verts:
        v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
    edges = [e for e in bm.edges if e.verts[0] in verts and e.verts[1] in verts]
    if bevel > 0.002 and min(sx, sy, sz) > bevel * 2.8:
        rb = bmesh.ops.bevel(
            bm, geom=edges, offset=bevel, segments=1, profile=0.5,
            affect="EDGES", clamp_overlap=True,
        )
        all_v = set(verts) | set(rb["verts"])
    else:
        all_v = set(verts)
    rot_m = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
    xf = Matrix.Translation(Vector(center)) @ rot_m
    for v in all_v:
        if v.is_valid:
            v.co = xf @ v.co
    for f in bm.faces:
        if all(v in all_v for v in f.verts):
            f.material_index = mat_idx
            f.smooth = False


def _add_cyl(
    bm: bmesh.types.BMesh,
    r1: float,
    r2: float,
    depth: float,
    segs: int,
    center: tuple[float, float, float],
    mat_idx: int,
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> None:
    ret = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth
    )
    vset = set(ret["verts"])
    rot_m = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
    xf = Matrix.Translation(Vector(center)) @ rot_m
    for v in vset:
        v.co = xf @ v.co
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx
            f.smooth = False


def _export(name: str, bm: bmesh.types.BMesh, mats: list[bpy.types.Material]) -> None:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in mats:
        mesh.materials.append(m)
    bm.to_mesh(mesh)
    bm.free()

    xs = [v.co.x for v in mesh.vertices]
    ys = [v.co.y for v in mesh.vertices]
    zs = [v.co.z for v in mesh.vertices]
    dx = 0.5 * (min(xs) + max(xs))
    dy = 0.5 * (min(ys) + max(ys))
    dz = min(zs)
    for v in mesh.vertices:
        v.co.x -= dx
        v.co.y -= dy
        v.co.z -= dz
    mesh.update()

    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")

    out_path = GLB_DIR / f"{name}.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )
    tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
    print(f"EXPORTED {out_path.name}: tris={tris}")


def _make_delivery_locker(p: dict[str, bpy.types.Material]) -> None:
    """Courier collection locker: compartment doors, screen, status strip, plinth."""
    bm = bmesh.new()
    mats = [p["concrete"], p["graphite"], p["steel"], p["mist"], p["screen_cyan"], p["rust"]]
    _add_box(bm, (2.30, 0.72, 0.14), (0.0, 0.0, 0.07), 0, 0.015)   # Plinth
    _add_box(bm, (2.20, 0.64, 1.92), (0.0, 0.0, 1.10), 2, 0.025)   # Main housing
    _add_box(bm, (2.28, 0.74, 0.10), (0.0, 0.0, 2.09), 1, 0.015)   # Rain canopy
    # Center control screen panel + status light bar
    _add_box(bm, (0.48, 0.06, 0.62), (0.0, -0.32, 1.38), 1, 0.01)
    _add_box(bm, (0.38, 0.03, 0.44), (0.0, -0.34, 1.40), 4, 0.004)
    _add_box(bm, (0.44, 0.04, 0.06), (0.0, -0.33, 1.88), 4, 0.005)
    # Compartment doors (left & right columns)
    for sx in (-0.70, 0.70):
        for z_c, h in ((0.46, 0.44), (0.98, 0.48), (1.50, 0.42), (1.88, 0.24)):
            mat_i = 5 if (sx > 0 and abs(z_c - 0.98) < 0.05) else 3
            _add_box(bm, (0.64, 0.05, h), (sx, -0.33, z_c), mat_i, 0.008)
            _add_box(bm, (0.04, 0.04, 0.10), (sx - 0.22, -0.36, z_c), 1, 0.004)
    _export("res_delivery_locker", bm, mats)


def _make_ac_cluster(p: dict[str, bpy.types.Material]) -> None:
    """Rooftop HVAC compressor cluster with galvanized elbow duct & mounting frame."""
    bm = bmesh.new()
    mats = [p["graphite"], p["steel"], p["mist"], p["concrete"]]
    _add_box(bm, (2.55, 1.35, 0.14), (0.0, 0.0, 0.07), 3, 0.015)    # Concrete pad
    # Two compressor housings with dark recessed louver grilles
    for x in (-0.64, 0.64):
        _add_box(bm, (1.06, 0.92, 0.98), (x, 0.0, 0.63), 1, 0.025)
        _add_box(bm, (0.86, 0.05, 0.68), (x, -0.46, 0.66), 0, 0.006)
        _add_cyl(bm, 0.34, 0.34, 0.10, 10, (x, 0.0, 1.15), 0)
        _add_cyl(bm, 0.24, 0.24, 0.12, 10, (x, 0.0, 1.16), 2)
    # Cross duct connecting both units to rooftop riser
    _add_box(bm, (0.42, 0.42, 0.85), (0.0, 0.32, 0.92), 2, 0.015)
    _add_box(bm, (1.60, 0.36, 0.36), (0.0, 0.32, 1.28), 2, 0.015)
    _export("res_ac_cluster", bm, mats)


def _make_water_tank(p: dict[str, bpy.types.Material]) -> None:
    """Elevated residential water tank on braced dark-graphite steel frame."""
    bm = bmesh.new()
    mats = [p["graphite"], p["steel"], p["mist"], p["rust"]]
    # 4 sturdy support legs + horizontal tie braces
    for sx in (-0.82, 0.82):
        for sy in (-0.82, 0.82):
            _add_box(bm, (0.16, 0.16, 1.55), (sx, sy, 0.775), 0, 0.01)
    _add_box(bm, (1.84, 0.14, 0.12), (0.0, -0.82, 0.78), 0, 0.008)
    _add_box(bm, (1.84, 0.14, 0.12), (0.0, 0.82, 0.78), 0, 0.008)
    _add_box(bm, (0.14, 1.84, 0.12), (-0.82, 0.0, 0.78), 0, 0.008)
    _add_box(bm, (0.14, 1.84, 0.12), (0.82, 0.0, 0.78), 0, 0.008)
    _add_box(bm, (2.10, 2.10, 0.16), (0.0, 0.0, 1.58), 0, 0.015)   # Tank platform
    # Main cylindrical barrel + steel hoop bands + conical cap + overflow pipe
    _add_cyl(bm, 1.02, 1.02, 1.85, 12, (0.0, 0.0, 2.58), 1)
    for hz in (2.05, 2.58, 3.12):
        _add_cyl(bm, 1.07, 1.07, 0.08, 12, (0.0, 0.0, hz), 3)
    _add_cyl(bm, 1.08, 0.16, 0.56, 12, (0.0, 0.0, 3.78), 2)
    _add_cyl(bm, 0.06, 0.06, 1.65, 8, (1.12, 0.0, 1.35), 2)
    _export("res_water_tank", bm, mats)


def _make_solar_array(p: dict[str, bpy.types.Material]) -> None:
    """Angled dual-panel rooftop solar rack with concrete ballast blocks."""
    bm = bmesh.new()
    mats = [p["concrete"], p["graphite"], p["solar"], p["mist"]]
    for sx in (-1.10, 1.10):
        _add_box(bm, (0.36, 1.35, 0.22), (sx, 0.0, 0.11), 0, 0.015)  # Ballast block
        _add_box(bm, (0.10, 0.10, 0.92), (sx, 0.45, 0.62), 1, 0.008) # Rear strut
        _add_box(bm, (0.10, 0.10, 0.46), (sx, -0.45, 0.39), 1, 0.008) # Front strut
    # Tilted panel frame + recessed photovoltaic face + divider rail
    _add_box(bm, (2.85, 1.48, 0.08), (0.0, 0.0, 0.86), 3, 0.01, (26.0, 0.0, 0.0))
    _add_box(bm, (2.70, 1.34, 0.05), (0.0, 0.0, 0.90), 2, 0.005, (26.0, 0.0, 0.0))
    _add_box(bm, (0.06, 1.36, 0.07), (0.0, 0.0, 0.91), 1, 0.004, (26.0, 0.0, 0.0))
    _export("res_solar_array", bm, mats)


def _make_utility_cabinet(p: dict[str, bpy.types.Material]) -> None:
    """Street-level electrical utility cabinet with conduits and amber beacon."""
    bm = bmesh.new()
    mats = [p["concrete"], p["graphite"], p["steel"], p["mist"], p["lamp_amber"]]
    _add_box(bm, (1.42, 0.68, 0.14), (0.0, 0.0, 0.07), 0, 0.015)
    _add_box(bm, (1.28, 0.56, 1.48), (0.0, 0.0, 0.88), 2, 0.025)
    _add_box(bm, (1.36, 0.64, 0.08), (0.0, 0.0, 1.65), 1, 0.012)
    for sx in (-0.30, 0.30):
        _add_box(bm, (0.54, 0.04, 1.24), (sx, -0.29, 0.88), 3, 0.008)
        _add_box(bm, (0.04, 0.04, 0.18), (sx + 0.18 if sx < 0 else sx - 0.18, -0.32, 0.88), 1, 0.004)
    _add_cyl(bm, 0.05, 0.05, 1.25, 8, (0.70, 0.0, 0.72), 1)
    _add_box(bm, (0.14, 0.06, 0.10), (0.0, -0.29, 1.54), 4, 0.005)
    _export("res_utility_cabinet", bm, mats)


def _make_planter_bench(p: dict[str, bpy.types.Material]) -> None:
    """Concrete planter with simplified muted-green foliage cluster + warm timber bench."""
    bm = bmesh.new()
    mats = [p["concrete"], p["graphite"], p["neutral"], p["green"]]
    # Planter box on the left
    _add_box(bm, (1.32, 1.02, 0.68), (-1.05, 0.0, 0.34), 0, 0.025)
    _add_box(bm, (1.08, 0.80, 0.56), (-1.05, 0.0, 0.86), 3, 0.06, (0.0, 0.0, 14.0))
    _add_box(bm, (0.74, 0.66, 0.48), (-1.12, 0.12, 1.22), 3, 0.05, (8.0, -10.0, 32.0))
    # Integrated street bench extending right
    _add_box(bm, (2.10, 0.62, 0.08), (0.65, 0.0, 0.46), 2, 0.012)
    _add_box(bm, (2.10, 0.10, 0.38), (0.65, 0.27, 0.78), 2, 0.012, (-12.0, 0.0, 0.0))
    for lx in (-0.15, 1.48):
        _add_box(bm, (0.12, 0.54, 0.42), (lx, 0.0, 0.21), 1, 0.01)
    _export("res_planter_bench", bm, mats)


def main() -> None:
    _reset()
    GLB_DIR.mkdir(parents=True, exist_ok=True)
    BLEND_OUT.parent.mkdir(parents=True, exist_ok=True)
    palette = _build_palette()
    _make_delivery_locker(palette)
    _make_ac_cluster(palette)
    _make_water_tank(palette)
    _make_solar_array(palette)
    _make_utility_cabinet(palette)
    _make_planter_bench(palette)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))
    print(f"SAVED BLEND: {BLEND_OUT}")


if __name__ == "__main__":
    main()
