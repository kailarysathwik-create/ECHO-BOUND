"""Blender 5.1 procedural low-poly asset generator for District 02: Industrial Belt.

Locked Helios palette (heavy mechanical separation; zero wall glow):
  - Deep graphite #202B35  (trusses, handrails, support cradles, roller frames)
  - Steel blue    #53636A  (pipes, warehouse panels, stacks, cabinets)
  - Concrete      #777B7B  (pads, ballast, curb slabs)
  - Mist          #A9B7B8  (galvanized flanges, collars, vents)
  - Rust red      #8B463B  (oxidized drums, pipe collars, industrial stripes)
  - Muted green   #394A45  (cargo crates, utility housings)
  - Warm neutral  #C7C4B9  (pallet timber, stencils)
  - Warm amber    #E9A45F  (warning beacons & valve wheels)
  - Echo cyan     #28B9E8  (subtle diagnostic panel indicator only)
"""

from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

BLEND_OUT = Path(r"S:\ECHO BOUND\Models\environments\industrial_belt_kit.blend")
GLB_DIR = Path(r"S:\ECHO BOUND\EchoBoundGame\assets\environments\industrial_belt")


def _hex(h: str, a: float = 1.0) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    vals = [pow(int(h[i : i + 2], 16) / 255.0, 2.2) for i in (0, 2, 4)]
    return (vals[0], vals[1], vals[2], a)


def _reset() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.scale_length = 1.0


def _make_mat(
    name: str, hex_col: str, rough: float = 0.78, metal: float = 0.25, emit: float = 0.0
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
            ("Specular IOR Level", 0.08),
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
        "graphite": _make_mat("M_Graphite", "#202B35", 0.58, 0.55),
        "steel": _make_mat("M_SteelBlue", "#53636A", 0.55, 0.45),
        "concrete": _make_mat("M_Concrete", "#777B7B", 0.92, 0.0),
        "mist": _make_mat("M_MistMetal", "#A9B7B8", 0.62, 0.35),
        "rust": _make_mat("M_RustRed", "#8B463B", 0.75, 0.15),
        "green": _make_mat("M_MutedGreen", "#394A45", 0.85, 0.10),
        "neutral": _make_mat("M_WarmNeutral", "#C7C4B9", 0.88, 0.0),
        "amber": _make_mat("M_AmberPaint", "#E9A45F", 0.62, 0.10),
        "amber_glow": _make_mat("M_Emissive_Amber", "#E9A45F", 0.25, 0.0, emit=1.3),
        "cyan_glow": _make_mat("M_Emissive_Cyan", "#28B9E8", 0.20, 0.0, emit=1.3),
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


def _make_pipeline_segment(p: dict[str, bpy.types.Material]) -> None:
    """Heavy cylindrical horizontal pipe with flange collars, valve wheel, and cradle."""
    bm = bmesh.new()
    mats = [p["steel"], p["graphite"], p["mist"], p["rust"], p["amber"]]
    _add_cyl(bm, 0.56, 0.56, 6.2, 10, (0.0, 0.0, 1.35), 0, (0.0, 90.0, 0.0))
    for fx in (-2.9, -1.0, 1.0, 2.9):
        mi = 3 if abs(fx) > 2.0 else 2
        _add_cyl(bm, 0.68, 0.68, 0.18, 10, (fx, 0.0, 1.35), mi, (0.0, 90.0, 0.0))
    # Support cradles anchoring the pipe cleanly to deck/roof
    for sx in (-2.1, 2.1):
        _add_box(bm, (0.48, 1.48, 0.18), (sx, 0.0, 0.09), 1, 0.015)
        for sy in (-0.52, 0.52):
            _add_box(bm, (0.28, 0.20, 1.05), (sx, sy, 0.64), 1, 0.012)
        _add_box(bm, (0.34, 1.32, 0.16), (sx, 0.0, 0.86), 1, 0.012)
    # Valve stem + amber handwheel
    _add_cyl(bm, 0.07, 0.07, 0.42, 8, (0.0, -0.66, 1.35), 1, (90.0, 0.0, 0.0))
    _add_cyl(bm, 0.28, 0.28, 0.07, 10, (0.0, -0.88, 1.35), 4, (90.0, 0.0, 0.0))
    _export("ind_pipeline_segment", bm, mats)


def _make_cargo_pallet(p: dict[str, bpy.types.Material]) -> None:
    """Loading bay pallet stacked with metal drums and industrial supply crate."""
    bm = bmesh.new()
    mats = [p["neutral"], p["graphite"], p["rust"], p["green"], p["amber"]]
    _add_box(bm, (1.85, 1.35, 0.08), (0.0, 0.0, 0.16), 0, 0.008)
    for sx in (-0.75, 0.0, 0.75):
        _add_box(bm, (0.14, 1.32, 0.12), (sx, 0.0, 0.06), 0, 0.006)
    # Two stacked industrial drums + strapped green crate
    for dx, dy, mi in ((-0.46, -0.26, 2), (-0.46, 0.34, 4)):
        _add_cyl(bm, 0.26, 0.26, 0.86, 10, (dx, dy, 0.63), mi)
        _add_cyl(bm, 0.28, 0.28, 0.05, 10, (dx, dy, 0.48), 1)
        _add_cyl(bm, 0.28, 0.28, 0.05, 10, (dx, dy, 0.82), 1)
    _add_box(bm, (0.86, 0.82, 0.74), (0.38, 0.02, 0.57), 3, 0.02)
    _add_box(bm, (0.88, 0.08, 0.76), (0.38, 0.02, 0.57), 1, 0.006)
    _export("ind_cargo_pallet", bm, mats)


def _make_bollard_cluster(p: dict[str, bpy.types.Material]) -> None:
    """Three beveled steel bollards with amber safety rings on a concrete curb pad."""
    bm = bmesh.new()
    mats = [p["concrete"], p["graphite"], p["amber"], p["amber_glow"]]
    _add_box(bm, (2.60, 0.58, 0.12), (0.0, 0.0, 0.06), 0, 0.015)
    for bx in (-0.90, 0.0, 0.90):
        _add_cyl(bm, 0.13, 0.12, 0.92, 8, (bx, 0.0, 0.58), 1)
        _add_cyl(bm, 0.138, 0.138, 0.14, 8, (bx, 0.0, 0.84), 2)
        _add_cyl(bm, 0.11, 0.08, 0.07, 8, (bx, 0.0, 1.07), 3 if bx == 0.0 else 1)
    _export("ind_bollard_cluster", bm, mats)


def _make_exhaust_stack(p: dict[str, bpy.types.Material]) -> None:
    """Heavy cooling exhaust stack with louver plinth, ducts, and rust band."""
    bm = bmesh.new()
    mats = [p["concrete"], p["steel"], p["graphite"], p["mist"], p["rust"], p["amber_glow"]]
    _add_box(bm, (2.90, 2.90, 0.24), (0.0, 0.0, 0.12), 0, 0.02)
    _add_box(bm, (2.30, 2.30, 1.85), (0.0, 0.0, 1.16), 1, 0.03)
    for side_y in (-1.16, 1.16):
        _add_box(bm, (1.65, 0.06, 1.15), (0.0, side_y, 1.24), 2, 0.008)
    _add_cyl(bm, 0.86, 0.72, 3.60, 10, (0.0, 0.0, 3.85), 3)
    _add_cyl(bm, 0.90, 0.90, 0.28, 10, (0.0, 0.0, 4.95), 4)
    _add_cyl(bm, 0.82, 0.82, 0.14, 10, (0.0, 0.0, 5.70), 2)
    _add_box(bm, (0.20, 0.20, 0.16), (0.86, 0.0, 5.42), 5, 0.005)
    _export("ind_exhaust_stack", bm, mats)


def _make_catwalk_section(p: dict[str, bpy.types.Material]) -> None:
    """Steel maintenance catwalk module with side handrails and truss brackets."""
    bm = bmesh.new()
    mats = [p["graphite"], p["steel"], p["mist"], p["amber"]]
    _add_box(bm, (4.80, 1.95, 0.14), (0.0, 0.0, 0.07), 1, 0.012)
    # Anti-slip amber toe-board trim
    for sy in (-0.96, 0.96):
        _add_box(bm, (4.80, 0.06, 0.12), (0.0, sy, 0.20), 3, 0.005)
        _add_box(bm, (4.80, 0.07, 0.07), (0.0, sy, 1.08), 0, 0.006)
        _add_box(bm, (4.80, 0.05, 0.05), (0.0, sy, 0.62), 2, 0.005)
        for px in (-2.2, -0.75, 0.75, 2.2):
            _add_box(bm, (0.08, 0.08, 1.02), (px, sy, 0.60), 0, 0.006)
    # Underside I-beam ribs
    for rx in (-1.8, 0.0, 1.8):
        _add_box(bm, (0.18, 1.92, 0.24), (rx, 0.0, -0.10), 0, 0.01)
    _export("ind_catwalk_section", bm, mats)


def _make_control_box(p: dict[str, bpy.types.Material]) -> None:
    """Heavy industrial power distribution cabinet with warning beacon and cyan meter."""
    bm = bmesh.new()
    mats = [p["concrete"], p["steel"], p["graphite"], p["mist"], p["amber_glow"], p["cyan_glow"]]
    _add_box(bm, (1.65, 0.76, 0.16), (0.0, 0.0, 0.08), 0, 0.015)
    _add_box(bm, (1.42, 0.62, 1.72), (0.0, 0.0, 1.02), 1, 0.025)
    _add_box(bm, (1.52, 0.70, 0.12), (0.0, 0.0, 1.94), 2, 0.012)
    _add_box(bm, (0.48, 0.05, 0.34), (-0.30, -0.32, 1.38), 2, 0.006)
    _add_box(bm, (0.38, 0.03, 0.24), (-0.30, -0.34, 1.38), 5, 0.004)
    _add_box(bm, (0.52, 0.05, 0.96), (0.32, -0.32, 1.00), 3, 0.008)
    _add_cyl(bm, 0.07, 0.07, 1.48, 8, (0.78, 0.0, 0.88), 2)
    _add_box(bm, (0.20, 0.14, 0.14), (0.0, 0.0, 2.07), 4, 0.008)
    _export("ind_control_box", bm, mats)


def main() -> None:
    _reset()
    GLB_DIR.mkdir(parents=True, exist_ok=True)
    BLEND_OUT.parent.mkdir(parents=True, exist_ok=True)
    pal = _palette()
    _make_pipeline_segment(pal)
    _make_cargo_pallet(pal)
    _make_bollard_cluster(pal)
    _make_exhaust_stack(pal)
    _make_catwalk_section(pal)
    _make_control_box(pal)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))
    print(f"SAVED BLEND: {BLEND_OUT}")


if __name__ == "__main__":
    main()
