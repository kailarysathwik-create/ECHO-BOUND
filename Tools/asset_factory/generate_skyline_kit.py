"""Blender 5.1 procedural low-poly asset generator for District 03: Skyline District.

Locked Helios palette (clean corporate glass/metal architectural separation):
  - Deep graphite #202B35  (structural ribs, transit piers, beacon masts)
  - Steel blue    #53636A  (brushed metal cladding, plaza curbs, canopies)
  - Mist          #A9B7B8  (light composite cladding, helipad ring, signage backing)
  - Concrete      #777B7B  (transit deck, planters)
  - Muted green   #394A45  (rooftop garden hedges)
  - Echo cyan     #28B9E8  (transit signal strips, signage trim ONLY)
  - Warm amber    #E9A45F  (lobby light bar & commercial indicator ONLY)
"""

from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

BLEND_OUT = Path(r"S:\ECHO BOUND\Models\environments\skyline_district_kit.blend")
GLB_DIR = Path(r"S:\ECHO BOUND\EchoBoundGame\assets\environments\skyline_district")


def _hex(h: str, a: float = 1.0) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    vals = [pow(int(h[i : i + 2], 16) / 255.0, 2.2) for i in (0, 2, 4)]
    return (vals[0], vals[1], vals[2], a)


def _reset() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.scale_length = 1.0


def _make_mat(
    name: str, hex_col: str, rough: float = 0.55, metal: float = 0.35, emit: float = 0.0
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    if not mat.node_tree:
        mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    rgba = _hex(hex_col)
    if bsdf:
        for key, val in (
            ("Base Color", rgba),
            ("Roughness", rough),
            ("Metallic", metal),
            ("Specular IOR Level", 0.12),
        ):
            inp = bsdf.inputs.get(key)
            if inp:
                inp.default_value = val
        if emit > 0.0:
            ec = bsdf.inputs.get("Emission Color")
            es = bsdf.inputs.get("Emission Strength")
            if ec:
                ec.default_value = rgba
            if es:
                es.default_value = emit
    return mat


def _palette() -> dict[str, bpy.types.Material]:
    return {
        "graphite": _make_mat("M_Graphite", "#202B35", 0.48, 0.58),
        "steel": _make_mat("M_SteelBlue", "#53636A", 0.42, 0.48),
        "concrete": _make_mat("M_Concrete", "#777B7B", 0.88, 0.0),
        "mist": _make_mat("M_MistMetal", "#A9B7B8", 0.50, 0.30),
        "glass": _make_mat("M_CorpGlass", "#26465C", 0.18, 0.25),
        "green": _make_mat("M_MutedGreen", "#394A45", 0.88, 0.0),
        "cyan_glow": _make_mat("M_Emissive_Cyan", "#28B9E8", 0.20, 0.0, emit=1.25),
        "amber_glow": _make_mat("M_Emissive_Amber", "#E9A45F", 0.25, 0.0, emit=1.15),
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


def _make_sky_pylon(p: dict[str, bpy.types.Material]) -> None:
    """Architectural plaza info totem with dark glass screen and restrained cyan strip."""
    bm = bmesh.new()
    mats = [p["concrete"], p["graphite"], p["steel"], p["cyan_glow"], p["mist"]]
    _add_box(bm, (1.10, 0.80, 0.18), (0.0, 0.0, 0.09), 0, 0.02)
    _add_box(bm, (0.86, 0.42, 3.20), (0.0, 0.0, 1.78), 2, 0.025)
    _add_box(bm, (0.94, 0.48, 0.18), (0.0, 0.0, 3.44), 1, 0.015)
    for sy in (-0.22, 0.22):
        _add_box(bm, (0.64, 0.04, 1.85), (0.0, sy, 2.05), 1, 0.008)
        _add_box(bm, (0.52, 0.03, 0.14), (0.0, sy * 1.06, 2.86), 3, 0.004)
        _add_box(bm, (0.54, 0.03, 0.56), (0.0, sy * 1.06, 1.65), 4, 0.004)
    _export("sky_info_totem", bm, mats)


def _make_roof_dish(p: dict[str, bpy.types.Material]) -> None:
    """Sleek corporate rooftop relay dish & communication mast."""
    bm = bmesh.new()
    mats = [p["concrete"], p["graphite"], p["mist"], p["steel"], p["cyan_glow"]]
    _add_box(bm, (1.60, 1.60, 0.22), (0.0, 0.0, 0.11), 0, 0.02)
    _add_cyl(bm, 0.28, 0.20, 1.85, 8, (0.0, 0.0, 1.14), 1)
    _add_cyl(bm, 1.05, 0.28, 0.34, 12, (0.0, -0.32, 2.25), 2, (56.0, 0.0, 0.0))
    _add_cyl(bm, 0.06, 0.06, 0.90, 8, (0.0, -0.68, 2.50), 3, (56.0, 0.0, 0.0))
    _add_box(bm, (0.14, 0.14, 0.14), (0.0, -0.98, 2.75), 4, 0.006)
    _export("sky_comm_dish", bm, mats)


def _make_plaza_garden(p: dict[str, bpy.types.Material]) -> None:
    """Minimalist geometric skyline plaza planter with trimmed muted-green hedge."""
    bm = bmesh.new()
    mats = [p["concrete"], p["graphite"], p["green"], p["amber_glow"]]
    _add_box(bm, (3.60, 1.40, 0.56), (0.0, 0.0, 0.28), 0, 0.025)
    _add_box(bm, (3.70, 1.48, 0.08), (0.0, 0.0, 0.56), 1, 0.01)
    _add_box(bm, (3.10, 0.96, 0.52), (0.0, 0.0, 0.82), 2, 0.04)
    _add_box(bm, (0.90, 0.62, 0.72), (-0.75, 0.0, 1.18), 2, 0.04)
    _add_box(bm, (2.80, 0.06, 0.08), (0.0, -0.72, 0.18), 3, 0.005)
    _export("sky_plaza_garden", bm, mats)


def _make_transit_shelter(p: dict[str, bpy.types.Material]) -> None:
    """Cantilevered elevated transit passenger canopy with glass wall & route sign."""
    bm = bmesh.new()
    mats = [p["graphite"], p["steel"], p["glass"], p["mist"], p["cyan_glow"]]
    for px in (-2.4, 2.4):
        _add_box(bm, (0.28, 0.36, 2.85), (px, 0.68, 1.425), 0, 0.015)
        _add_box(bm, (0.24, 1.45, 0.16), (px, 0.14, 2.82), 1, 0.01)
    _add_box(bm, (5.80, 2.15, 0.14), (0.0, -0.02, 2.94), 3, 0.015)
    _add_box(bm, (4.60, 0.08, 2.15), (0.0, 0.68, 1.48), 2, 0.008)
    _add_box(bm, (1.80, 0.06, 0.22), (0.0, -0.96, 2.88), 4, 0.005)
    _add_box(bm, (2.20, 0.48, 0.08), (0.0, 0.32, 0.46), 1, 0.01)
    _export("sky_transit_shelter", bm, mats)


def main() -> None:
    _reset()
    GLB_DIR.mkdir(parents=True, exist_ok=True)
    BLEND_OUT.parent.mkdir(parents=True, exist_ok=True)
    pal = _palette()
    _make_sky_pylon(pal)
    _make_roof_dish(pal)
    _make_plaza_garden(pal)
    _make_transit_shelter(pal)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))
    print(f"SAVED BLEND: {BLEND_OUT}")


if __name__ == "__main__":
    main()
