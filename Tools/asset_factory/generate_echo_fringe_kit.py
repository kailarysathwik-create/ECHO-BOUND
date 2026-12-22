"""Blender 5.1 procedural low-poly asset generator for District 04: Echo Fringe.

Restricted, weathered Helios research architecture with restrained Echo anomalies:
  - Deep graphite #202B35  (frames, dead barriers, consoles, pylons)
  - Concrete      #777B7B  (cracked blocks, plinths, jersey barriers)
  - Steel blue    #53636A  (research housings, cabinets)
  - Rust red      #8B463B  (weathered hazard stripes, oxidized joints)
  - Muted green   #394A45  (sparse urban overgrowth creeping along joints)
  - Echo cyan     #28B9E8  (rare anomalous diagnostic strip / monolith core)
  - Warm amber    #E9A45F  (dim inactive warning bezel)
"""

from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

BLEND_OUT = Path(r"S:\ECHO BOUND\Models\environments\echo_fringe_kit.blend")
GLB_DIR = Path(r"S:\ECHO BOUND\EchoBoundGame\assets\environments\echo_fringe")


def _hex(h: str, a: float = 1.0) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    vals = [pow(int(h[i : i + 2], 16) / 255.0, 2.2) for i in (0, 2, 4)]
    return (vals[0], vals[1], vals[2], a)


def _reset() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.scale_length = 1.0


def _make_mat(
    name: str, hex_col: str, rough: float = 0.85, metal: float = 0.15, emit: float = 0.0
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
            ("Specular IOR Level", 0.06),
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
        "graphite": _make_mat("M_Graphite", "#202B35", 0.68, 0.45),
        "steel": _make_mat("M_SteelBlue", "#53636A", 0.68, 0.32),
        "concrete": _make_mat("M_Concrete", "#777B7B", 0.94, 0.0),
        "mist": _make_mat("M_MistMetal", "#A9B7B8", 0.72, 0.20),
        "rust": _make_mat("M_RustRed", "#8B463B", 0.86, 0.10),
        "green": _make_mat("M_MutedGreen", "#394A45", 0.92, 0.0),
        "cyan_glow": _make_mat("M_Emissive_Cyan", "#28B9E8", 0.20, 0.0, emit=1.5),
        "amber": _make_mat("M_AmberPaint", "#E9A45F", 0.72, 0.05),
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


def _make_fringe_barrier(p: dict[str, bpy.types.Material]) -> None:
    """Weathered concrete checkpoint barrier with tilted rust rail & moss patch."""
    bm = bmesh.new()
    mats = [p["concrete"], p["rust"], p["graphite"], p["green"], p["amber"]]
    _add_box(bm, (3.20, 0.72, 0.34), (0.0, 0.0, 0.17), 0, 0.025)
    _add_box(bm, (2.96, 0.44, 0.62), (0.0, 0.0, 0.62), 0, 0.025)
    _add_box(bm, (2.98, 0.46, 0.14), (0.0, 0.0, 0.80), 1, 0.01)
    _add_box(bm, (1.10, 0.48, 0.10), (-0.65, 0.0, 0.94), 4, 0.008)
    _add_box(bm, (0.72, 0.62, 0.24), (1.18, -0.22, 0.14), 3, 0.04, (0.0, 0.0, 18.0))
    _add_box(bm, (0.14, 0.14, 0.56), (-1.28, 0.0, 1.15), 2, 0.008)
    _export("fringe_barrier", bm, mats)


def _make_echo_monolith(p: dict[str, bpy.types.Material]) -> None:
    """Mysterious research containment pylon with suspended inner Echo seam."""
    bm = bmesh.new()
    mats = [p["concrete"], p["graphite"], p["steel"], p["cyan_glow"], p["mist"]]
    _add_box(bm, (2.80, 2.80, 0.36), (0.0, 0.0, 0.18), 0, 0.03)
    _add_box(bm, (2.20, 2.20, 0.42), (0.0, 0.0, 0.56), 1, 0.025)
    # Four angled containment ribs framing a quiet cyan core gap
    for sx in (-0.72, 0.72):
        for sy in (-0.72, 0.72):
            _add_box(bm, (0.34, 0.34, 4.90), (sx, sy, 3.10), 2, 0.02)
    _add_box(bm, (1.92, 1.92, 0.44), (0.0, 0.0, 5.65), 1, 0.03)
    _add_box(bm, (0.36, 0.36, 4.30), (0.0, 0.0, 3.10), 3, 0.01, (0.0, 0.0, 45.0))
    for hz in (2.0, 3.1, 4.2):
        _add_box(bm, (1.56, 1.56, 0.14), (0.0, 0.0, hz), 4, 0.01)
    _export("fringe_echo_monolith", bm, mats)


def _make_dead_terminal(p: dict[str, bpy.types.Material]) -> None:
    """Old tilted research access terminal with obscured screen and loose cable pipe."""
    bm = bmesh.new()
    mats = [p["concrete"], p["graphite"], p["steel"], p["mist"], p["cyan_glow"], p["green"]]
    _add_box(bm, (1.28, 0.90, 0.16), (0.0, 0.0, 0.08), 0, 0.015)
    _add_box(bm, (0.88, 0.52, 1.52), (0.0, 0.0, 0.88), 2, 0.02, (0.0, 4.0, 0.0))
    _add_box(bm, (0.72, 0.08, 0.54), (0.0, -0.28, 1.30), 1, 0.01, (14.0, 4.0, 0.0))
    _add_box(bm, (0.58, 0.04, 0.10), (-0.04, -0.32, 1.38), 4, 0.004, (14.0, 4.0, 0.0))
    _add_box(bm, (0.58, 0.04, 0.24), (0.0, -0.32, 1.18), 3, 0.004, (14.0, 4.0, 0.0))
    _add_cyl(bm, 0.05, 0.05, 1.15, 8, (0.52, 0.18, 0.54), 1, (18.0, -24.0, 0.0))
    _add_box(bm, (0.48, 0.44, 0.22), (-0.42, -0.24, 0.18), 5, 0.03)
    _export("fringe_dead_terminal", bm, mats)


def _make_overgrown_planter(p: dict[str, bpy.types.Material]) -> None:
    """Cracked urban concrete planter reclaimed by muted-green overgrowth."""
    bm = bmesh.new()
    mats = [p["concrete"], p["graphite"], p["green"], p["rust"]]
    _add_box(bm, (2.40, 1.40, 0.54), (0.0, 0.0, 0.27), 0, 0.025)
    _add_box(bm, (0.95, 0.85, 0.62), (-0.55, 0.08, 0.72), 2, 0.05, (6.0, -4.0, 18.0))
    _add_box(bm, (1.12, 0.96, 0.48), (0.42, -0.05, 0.64), 2, 0.05, (-5.0, 8.0, -22.0))
    _add_box(bm, (0.64, 0.58, 0.46), (-0.25, 0.14, 1.08), 2, 0.04, (10.0, 6.0, 38.0))
    _add_box(bm, (0.55, 0.20, 0.26), (1.12, -0.45, 0.14), 3, 0.02, (0.0, 0.0, 12.0))
    _export("fringe_overgrowth_planter", bm, mats)


def main() -> None:
    _reset()
    GLB_DIR.mkdir(parents=True, exist_ok=True)
    BLEND_OUT.parent.mkdir(parents=True, exist_ok=True)
    pal = _palette()
    _make_fringe_barrier(pal)
    _make_echo_monolith(pal)
    _make_dead_terminal(pal)
    _make_overgrown_planter(pal)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))
    print(f"SAVED BLEND: {BLEND_OUT}")


if __name__ == "__main__":
    main()
