"""Blender 5.1 procedural stylized low-poly architectural & furniture generator
for KAI'S DEN (Stages 4-6): Residential Heights Rooftop Loft.

Generates and exports 4 clean, beveled, UV-unwrapped cel-ready GLB kits:
  1. loft_shell_details.glb   - ceiling I-beams, HVAC vent duct, panoramic mullions, door casing
  2. loft_workstation_kit.glb - reclaimed desk, curved & vertical screens, keyboard/mouse, chair, lamp, headphones, notes
  3. loft_living_kit.glb      - metal bedframe, rumpled blanket, pillow, nightstand, clock, radio, kitchenette set
  4. loft_courier_entrance_kit.glb - courier rack/shelf/parcels/repair kit/jacket/shoes/gloves, keypad, shoe rack, utility box
Preserves source blend at Models/environments/kais_den_assets.blend.
"""

from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

BLEND_OUT = Path(r"S:\ECHO BOUND\Models\environments\kais_den_assets.blend")
GLB_DIR = Path(r"S:\ECHO BOUND\EchoBoundGame\assets\environments\kais_den")


def _reset() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def _make_mat(
    name: str, color: tuple[float, float, float, float], rough: float = 0.82, emit: float = 0.0
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bc = bsdf.inputs.get("Base Color")
        if bc:
            bc.default_value = color
        rg = bsdf.inputs.get("Roughness")
        if rg:
            rg.default_value = rough
        sp = bsdf.inputs.get("Specular IOR Level")
        if sp:
            sp.default_value = 0.08
        if emit > 0.0:
            ec = bsdf.inputs.get("Emission Color")
            if ec:
                ec.default_value = color
            es = bsdf.inputs.get("Emission Strength")
            if es:
                es.default_value = emit
    return mat


def _add_beveled_box(
    bm: bmesh.types.BMesh,
    size: tuple[float, float, float],
    center: tuple[float, float, float],
    mat_idx: int,
    bevel: float = 0.012,
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> list[bmesh.types.BMVert]:
    """Create a chamfered low-poly box centered at `center` with `rot_deg`."""
    ret = bmesh.ops.create_cube(bm, size=1.0)
    verts = ret["verts"]
    sx, sy, sz = size
    for v in verts:
        v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
    edges = [e for e in bm.edges if e.verts[0] in verts and e.verts[1] in verts]
    if bevel > 0.001 and min(sx, sy, sz) > bevel * 2.8:
        res_b = bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel,
            segments=1,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
        all_v = set(verts) | set(res_b["verts"])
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
    return [v for v in all_v if v.is_valid]


def _add_cyl(
    bm: bmesh.types.BMesh,
    r1: float,
    r2: float,
    depth: float,
    segs: int,
    center: tuple[float, float, float],
    mat_idx: int,
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    smooth: bool = True,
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
            f.smooth = smooth


def _finalize_and_export(
    name: str,
    bm: bmesh.types.BMesh,
    mats: list[bpy.types.Material],
    out_path: Path,
    ground_at_zero: bool = True,
    center_xy: bool = True,
) -> None:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in mats:
        mesh.materials.append(m)
    bm.to_mesh(mesh)
    bm.free()

    if len(mesh.vertices) > 0:
        xs = [v.co.x for v in mesh.vertices]
        ys = [v.co.y for v in mesh.vertices]
        zs = [v.co.z for v in mesh.vertices]
        dx = 0.5 * (min(xs) + max(xs)) if center_xy else 0.0
        dy = 0.5 * (min(ys) + max(ys)) if center_xy else 0.0
        dz = min(zs) if ground_at_zero else 0.0
        if abs(dx) > 1e-4 or abs(dy) > 1e-4 or abs(dz) > 1e-4:
            for v in mesh.vertices:
                v.co.x -= dx
                v.co.y -= dy
                v.co.z -= dz
            mesh.update()
        n_xs = [v.co.x for v in mesh.vertices]
        n_ys = [v.co.y for v in mesh.vertices]
        n_zs = [v.co.z for v in mesh.vertices]
        print(
            f"BOUNDS {out_path.name}: "
            f"godot_min=({min(n_xs):.3f},{min(n_zs):.3f},{-max(n_ys):.3f}) "
            f"godot_max=({max(n_xs):.3f},{max(n_zs):.3f},{-min(n_ys):.3f}) "
            f"shift=({dx:.3f},{dy:.3f},{dz:.3f})"
        )

    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")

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


def _build_shell_details(mats: dict[str, bpy.types.Material]) -> None:
    """Export loft_shell_details.glb (local to loft origin at floor center 0,0,0)."""
    # Note: In Blender X=X, Y=-Z_godot, Z=Y_godot. Let's build in Blender (X, Y=-Z, Z=Y_up)
    # Wait: export_yup=True maps Blender (X, Y, Z) -> Godot (X, Z, -Y)!
    # So Godot X = Blender X, Godot Y_up = Blender Z, Godot Z = -Blender Y (Blender -Y = South, +Y = North)!
    bm = bmesh.new()
    m_list = [mats["Graphite"], mats["ConcreteLight"], mats["VentMetal"], mats["ConduitDark"]]

    # 1. Three beveled I-beam ceiling rafters spanning N-S; side columns avoid blocking door & window
    for bx in (-2.6, 0.0, 2.6):
        _add_beveled_box(bm, (0.24, 6.0, 0.05), (bx, 0.0, 2.98), 0, 0.008)  # bottom flange
        _add_beveled_box(bm, (0.10, 6.0, 0.22), (bx, 0.0, 3.09), 0, 0.006)  # web
        _add_beveled_box(bm, (0.24, 6.0, 0.05), (bx, 0.0, 3.18), 0, 0.008)  # top flange
    for bx in (-2.76, 2.76):
        _add_beveled_box(bm, (0.16, 0.14, 2.96), (bx, 2.94, 1.48), 0, 0.010)
        _add_beveled_box(bm, (0.24, 0.24, 0.05), (bx, 2.94, 0.025), 0, 0.008)
    for bx in (-2.2, 2.2):
        _add_beveled_box(bm, (0.16, 0.14, 2.96), (bx, -2.94, 1.48), 0, 0.010)
        _add_beveled_box(bm, (0.24, 0.24, 0.05), (bx, -2.94, 0.025), 0, 0.008)

    # 2. Corner steel vertical structural columns (4 corners)
    for cx in (-3.88, 3.88):
        for cy in (-2.88, 2.88):
            _add_beveled_box(bm, (0.22, 0.22, 3.18), (cx, cy, 1.59), 0, 0.014)

    # 3. Overhead HVAC ventilation trunk along South ceiling (Godot Z=+1.9 -> Blender Y=-1.9)
    _add_beveled_box(bm, (7.6, 0.42, 0.28), (0.0, -1.9, 2.92), 2, 0.018)
    for gx in (-2.2, 0.0, 2.2):
        _add_beveled_box(bm, (0.48, 0.04, 0.14), (gx, -1.68, 2.92), 0, 0.005)
    # Branch duct elbow to East kitchenette
    _add_beveled_box(bm, (0.34, 1.2, 0.24), (3.1, -1.3, 2.92), 2, 0.015)

    # 4. Exposed electrical/water conduit runs along West/East walls
    for cz in (2.35, 2.48):
        _add_cyl(bm, 0.024, 0.024, 5.8, 8, (-3.96, 0.0, cz), 3, (90.0, 0.0, 0.0), False)
        _add_cyl(bm, 0.022, 0.022, 5.8, 8, (3.96, 0.0, cz), 3, (90.0, 0.0, 0.0), False)

    # 5. Deep panoramic window inner casing & sill ledge at North (symmetric +/-3.06m)
    _add_beveled_box(bm, (5.72, 0.28, 0.08), (0.0, 2.92, 0.80), 0, 0.012)  # deep sill
    _add_beveled_box(bm, (5.72, 0.24, 0.10), (0.0, 2.94, 2.81), 0, 0.012)  # header
    for mx in (-2.78, -0.92, 0.92, 2.78):
        _add_beveled_box(bm, (0.09, 0.18, 2.04), (mx, 2.96, 1.80), 0, 0.010)

    # 6. Concrete floor maintenance patch plates + base skirting trim (symmetric N/S)
    _add_beveled_box(bm, (1.45, 1.15, 0.010), (-1.4, -0.5, 0.005), 1, 0.003)
    _add_beveled_box(bm, (1.10, 0.90, 0.010), (1.8, 0.7, 0.005), 2, 0.003)
    _add_beveled_box(bm, (0.06, 5.9, 0.10), (-3.97, 0.0, 0.05), 0, 0.008)
    _add_beveled_box(bm, (0.06, 5.9, 0.10), (3.97, 0.0, 0.05), 0, 0.008)
    _add_beveled_box(bm, (7.86, 0.08, 0.09), (0.0, -3.02, 0.045), 0, 0.006)

    _finalize_and_export(
        "LoftShellDetails",
        bm,
        m_list,
        GLB_DIR / "loft_shell_details.glb",
        ground_at_zero=False,
        center_xy=False,
    )


def _build_workstation_kit(mats: dict[str, bpy.types.Material]) -> None:
    """Export loft_workstation_kit.glb (origin on floor center, faces +X / +Y_right)."""
    # Author centered at (0,0,0) facing -Y (Godot +Z), placed at desk spot rotated +90 deg Y in Godot
    bm = bmesh.new()
    m_list = [
        mats["WoodDark"],       # 0
        mats["Graphite"],       # 1
        mats["ScreenCyan"],     # 2 (Main screen)
        mats["ScreenAmber"],    # 3 (Secondary vertical)
        mats["ClothCharcoal"],  # 4 (Chair cushion/pad)
        mats["PaperNote"],      # 5 (Notes)
        mats["AmberAccent"],    # 6 (Lamp shade glow)
    ]

    # Reclaimed dark wood tabletop (1.85m wide along X, 0.82m deep along Y, top at Z=0.76)
    _add_beveled_box(bm, (1.86, 0.82, 0.055), (0.0, 0.0, 0.735), 0, 0.010)
    # Welded steel A-frame supports + crossbar + under-desk cable tray
    for lx in (-0.82, 0.82):
        _add_beveled_box(bm, (0.055, 0.72, 0.05), (lx, 0.0, 0.025), 1, 0.008)
        _add_beveled_box(bm, (0.055, 0.06, 0.71), (lx, 0.30, 0.36), 1, 0.008)
        _add_beveled_box(bm, (0.055, 0.06, 0.71), (lx, -0.30, 0.36), 1, 0.008)
        _add_beveled_box(bm, (0.055, 0.72, 0.045), (lx, 0.0, 0.69), 1, 0.008)
    _add_beveled_box(bm, (1.60, 0.14, 0.07), (0.0, 0.25, 0.58), 1, 0.008)  # cable tray
    # PC Tower / Workstation Box under right desk corner
    _add_beveled_box(bm, (0.24, 0.48, 0.46), (0.64, 0.05, 0.26), 1, 0.014)
    _add_beveled_box(bm, (0.02, 0.03, 0.30), (0.64, -0.195, 0.26), 2, 0.004)  # subtle status strip

    # Curved 3-segment Main Monitor on articulated steel stand arm
    _add_beveled_box(bm, (0.24, 0.20, 0.025), (-0.06, 0.22, 0.775), 1, 0.006)
    _add_beveled_box(bm, (0.05, 0.05, 0.34), (-0.06, 0.24, 0.94), 1, 0.006)
    # Center panel + angled left/right wings = convincing curved display
    _add_beveled_box(bm, (0.44, 0.035, 0.42), (-0.06, 0.14, 1.04), 1, 0.006)
    _add_beveled_box(bm, (0.41, 0.012, 0.38), (-0.06, 0.12, 1.04), 2, 0.003)
    _add_beveled_box(bm, (0.28, 0.035, 0.42), (-0.40, 0.09, 1.04), 1, 0.006, (0.0, 0.0, -16.0))
    _add_beveled_box(bm, (0.25, 0.012, 0.38), (-0.39, 0.072, 1.04), 2, 0.003, (0.0, 0.0, -16.0))
    _add_beveled_box(bm, (0.28, 0.035, 0.42), (0.28, 0.09, 1.04), 1, 0.006, (0.0, 0.0, 16.0))
    _add_beveled_box(bm, (0.25, 0.012, 0.38), (0.27, 0.072, 1.04), 2, 0.003, (0.0, 0.0, 16.0))

    # Secondary Vertical Display on left angled inward
    _add_beveled_box(bm, (0.14, 0.14, 0.02), (0.58, 0.18, 0.77), 1, 0.005)
    _add_beveled_box(bm, (0.04, 0.04, 0.38), (0.58, 0.20, 0.96), 1, 0.005)
    _add_beveled_box(bm, (0.34, 0.035, 0.56), (0.58, 0.12, 1.10), 1, 0.006, (0.0, 0.0, 22.0))
    _add_beveled_box(bm, (0.30, 0.012, 0.52), (0.568, 0.102, 1.10), 3, 0.003, (0.0, 0.0, 22.0))

    # Mechanical Keyboard + Mouse + Desk Mat + Headphones
    _add_beveled_box(bm, (0.76, 0.32, 0.006), (-0.06, -0.14, 0.765), 4, 0.002)
    _add_beveled_box(bm, (0.38, 0.13, 0.022), (-0.12, -0.13, 0.78), 1, 0.005)
    _add_beveled_box(bm, (0.35, 0.10, 0.010), (-0.12, -0.13, 0.793), 4, 0.002)  # keys
    _add_beveled_box(bm, (0.07, 0.11, 0.028), (0.19, -0.14, 0.782), 1, 0.008)  # mouse
    # Headphones resting on right front desk corner
    _add_cyl(bm, 0.045, 0.045, 0.03, 10, (-0.66, -0.18, 0.795), 4, (0.0, 90.0, 15.0), True)
    _add_cyl(bm, 0.045, 0.045, 0.03, 10, (-0.54, -0.18, 0.795), 4, (0.0, 90.0, -15.0), True)
    _add_beveled_box(bm, (0.13, 0.025, 0.025), (-0.60, -0.18, 0.855), 1, 0.006)

    # Articulated Architect Desk Lamp (on left edge)
    _add_cyl(bm, 0.085, 0.075, 0.025, 10, (-0.78, 0.18, 0.775), 1, (0.0, 0.0, 0.0), False)
    _add_beveled_box(bm, (0.025, 0.025, 0.34), (-0.76, 0.18, 0.94), 1, 0.004, (-12.0, -10.0, 0.0))
    _add_beveled_box(bm, (0.022, 0.022, 0.28), (-0.66, 0.10, 1.15), 1, 0.004, (28.0, 38.0, 0.0))
    _add_cyl(bm, 0.035, 0.085, 0.11, 10, (-0.54, 0.04, 1.18), 1, (15.0, 28.0, 0.0), False)
    _add_cyl(bm, 0.048, 0.048, 0.03, 8, (-0.53, 0.03, 1.14), 6, (15.0, 28.0, 0.0), True)

    # Handwritten sticky notes & small wall shelf behind desk
    _add_beveled_box(bm, (0.20, 0.24, 0.008), (-0.42, -0.22, 0.768), 5, 0.002, (0.0, 0.0, 12.0))
    _add_beveled_box(bm, (0.16, 0.16, 0.008), (0.36, -0.24, 0.768), 5, 0.002, (0.0, 0.0, -18.0))
    _add_beveled_box(bm, (1.40, 0.22, 0.035), (0.0, 0.30, 1.62), 0, 0.006)  # small storage shelf
    _add_beveled_box(bm, (0.24, 0.16, 0.12), (-0.38, 0.30, 1.70), 1, 0.008)  # shelf box
    _add_beveled_box(bm, (0.18, 0.14, 0.16), (0.28, 0.30, 1.72), 4, 0.008)  # manuals stack

    # Modified Ergonomic Desk Chair placed slightly angled in front of desk (Y = -0.82)
    cy = -0.80
    _add_cyl(bm, 0.035, 0.035, 0.30, 8, (0.0, cy, 0.23), 1, (0.0, 0.0, 0.0), False)
    for leg_i in range(5):
        ang = (leg_i / 5.0) * math.tau
        lx = math.cos(ang) * 0.16
        ly = cy + math.sin(ang) * 0.16
        _add_beveled_box(bm, (0.30, 0.04, 0.035), (lx, ly, 0.07), 1, 0.006, (0.0, 0.0, math.degrees(ang)))
        _add_cyl(bm, 0.025, 0.025, 0.04, 8, (lx * 1.65 - 0.0, cy + math.sin(ang) * 0.26, 0.025), 4, (90.0, 0.0, 0.0))
    _add_beveled_box(bm, (0.50, 0.48, 0.085), (0.0, cy, 0.43), 4, 0.020)  # seat cushion
    _add_beveled_box(bm, (0.06, 0.06, 0.34), (0.0, cy - 0.22, 0.60), 1, 0.008, (-12.0, 0.0, 0.0))
    _add_beveled_box(bm, (0.46, 0.075, 0.48), (0.0, cy - 0.24, 0.78), 4, 0.020, (-8.0, 0.0, 0.0))
    # Armrests
    for sx in (-0.26, 0.26):
        _add_beveled_box(bm, (0.04, 0.26, 0.04), (sx, cy + 0.02, 0.62), 1, 0.008)
        _add_beveled_box(bm, (0.03, 0.04, 0.16), (sx, cy, 0.52), 1, 0.005)

    _finalize_and_export("LoftWorkstation", bm, m_list, GLB_DIR / "loft_workstation_kit.glb")


def _build_living_kit(mats: dict[str, bpy.types.Material]) -> None:
    """Export loft_living_kit.glb: Sleeping area set + Kitchenette hero set (separate blend export cleanly)."""
    # Actually let's split Sleeping & Kitchenette cleanly into TWO compact GLBs:
    # loft_bed_set.glb and loft_kitchen_set.glb so exact corner placement has zero collision offset!
    bm_b = bmesh.new()
    m_b = [
        mats["Graphite"],       # 0 frame
        mats["ClothCharcoal"],  # 1 blanket
        mats["ClothLight"],     # 2 pillow
        mats["WoodDark"],       # 3 nightstand
        mats["ScreenCyan"],     # 4 clock display
        mats["AmberAccent"],    # 5 radio accent / personal compass
    ]
    # Single bed (1.06m W x 2.06m L) centered at (0,0)
    _add_beveled_box(bm_b, (1.06, 2.06, 0.08), (0.0, 0.0, 0.20), 0, 0.012)
    for bx in (-0.48, 0.48):
        for by in (-0.98, 0.98):
            _add_beveled_box(bm_b, (0.06, 0.06, 0.20), (bx, by, 0.10), 0, 0.008)
    _add_beveled_box(bm_b, (1.06, 0.05, 0.55), (0.0, -1.01, 0.46), 0, 0.010)  # low headboard
    _add_beveled_box(bm_b, (0.98, 1.96, 0.16), (0.0, 0.0, 0.31), 2, 0.024)    # mattress
    # Rumpled dark charcoal blanket draped slightly diagonally across lower 70%
    _add_beveled_box(bm_b, (1.02, 1.44, 0.11), (0.02, 0.24, 0.40), 1, 0.026, (0.0, 0.0, 2.5))
    # Untidy angled pillow near headboard
    _add_beveled_box(bm_b, (0.62, 0.36, 0.12), (-0.06, -0.76, 0.44), 2, 0.032, (6.0, 0.0, -8.0))

    # Bedside table to the right (+X = +0.88, -Y = -0.78)
    nx, ny = 0.88, -0.78
    _add_beveled_box(bm_b, (0.48, 0.48, 0.045), (nx, ny, 0.48), 3, 0.008)
    _add_beveled_box(bm_b, (0.44, 0.44, 0.14), (nx, ny, 0.38), 3, 0.008)  # cubby shelf
    for lx in (-0.20, 0.20):
        for ly in (-0.20, 0.20):
            _add_beveled_box(bm_b, (0.04, 0.04, 0.46), (nx + lx, ny + ly, 0.23), 0, 0.006)
    # Digital clock + Compact tabletop radio + Personal brass courier compass
    _add_beveled_box(bm_b, (0.16, 0.07, 0.085), (nx - 0.10, ny - 0.08, 0.545), 0, 0.008)
    _add_beveled_box(bm_b, (0.13, 0.01, 0.05), (nx - 0.10, ny - 0.042, 0.545), 4, 0.002)
    _add_beveled_box(bm_b, (0.18, 0.10, 0.12), (nx + 0.10, ny - 0.10, 0.56), 0, 0.010)
    _add_cyl(bm_b, 0.035, 0.035, 0.025, 10, (nx + 0.06, ny + 0.12, 0.515), 5, (0.0, 0.0, 0.0), True)
    _finalize_and_export("LoftBedSet", bm_b, m_b, GLB_DIR / "loft_bed_set.glb")

    # Compact Kitchenette Unit (2.5m total along Blender Y -> wall mount in SE corner!)
    bm_k = bmesh.new()
    m_k = [
        mats["Graphite"],       # 0 counter cabinet
        mats["CounterSteel"],   # 1 countertop / sink / fridge
        mats["WoodDark"],       # 2 upper cabinets / utensils
        mats["ConduitDark"],    # 3 induction cooktop / coffee body
        mats["AmberAccent"],    # 4 mug / food box
        mats["ScreenCyan"],     # 5 water bottle / power indicator
    ]
    # Base counter (width X=0.66, length Y=1.84, height Z=0.88)
    _add_beveled_box(bm_k, (0.64, 1.84, 0.84), (0.0, 0.0, 0.42), 0, 0.012)
    _add_beveled_box(bm_k, (0.68, 1.88, 0.045), (0.0, 0.0, 0.865), 1, 0.008)
    # Recessed Sink + Gooseneck Faucet (at Y = +0.52)
    _add_beveled_box(bm_k, (0.44, 0.48, 0.025), (-0.02, 0.52, 0.892), 0, 0.006)
    _add_cyl(bm_k, 0.018, 0.015, 0.24, 8, (0.20, 0.52, 1.00), 1, (0.0, 0.0, 0.0), False)
    _add_beveled_box(bm_k, (0.14, 0.03, 0.03), (0.13, 0.52, 1.12), 1, 0.006)
    # Two-zone Induction Cooktop (at Y = -0.35)
    _add_beveled_box(bm_k, (0.46, 0.56, 0.025), (-0.02, -0.35, 0.895), 3, 0.008)
    # Mini Fridge placed cleanly next to counter (at Y = +1.30)
    _add_beveled_box(bm_k, (0.64, 0.64, 1.04), (0.0, 1.30, 0.52), 1, 0.020)
    _add_beveled_box(bm_k, (0.03, 0.04, 0.42), (-0.33, 1.08, 0.64), 0, 0.005)
    # Drip Coffee Machine + Coffee Mug + Food Container + Insulated Water Bottle
    _add_beveled_box(bm_k, (0.22, 0.24, 0.34), (0.10, 0.06, 1.055), 3, 0.012)
    _add_cyl(bm_k, 0.055, 0.055, 0.12, 10, (-0.02, 0.06, 0.96), 1, (0.0, 0.0, 0.0), True)
    _add_cyl(bm_k, 0.042, 0.038, 0.10, 10, (-0.16, -0.08, 0.94), 4, (0.0, 0.0, 0.0), True)
    _add_beveled_box(bm_k, (0.18, 0.14, 0.09), (-0.14, -0.68, 0.935), 4, 0.010)
    _add_cyl(bm_k, 0.038, 0.036, 0.22, 10, (-0.18, 0.22, 1.00), 5, (0.0, 0.0, 0.0), True)
    # Two Upper Cabinets mounted above counter (Z = 1.78..2.38, wall back +X = 0.15)
    _add_beveled_box(bm_k, (0.36, 0.78, 0.62), (0.16, -0.36, 2.08), 2, 0.012)
    _add_beveled_box(bm_k, (0.36, 0.78, 0.62), (0.16, 0.50, 2.08), 2, 0.012)
    _finalize_and_export("LoftKitchenSet", bm_k, m_k, GLB_DIR / "loft_kitchen_set.glb")


def _build_courier_and_entrance_kits(mats: dict[str, bpy.types.Material]) -> None:
    """Export loft_courier_corner.glb and loft_entrance_set.glb."""
    bm_c = bmesh.new()
    m_c = [
        mats["Graphite"],       # 0 shelf / pegboard frame
        mats["WoodDark"],       # 1 shelf boards / parcels
        mats["AmberAccent"],    # 2 courier jacket shoulder accent / parcel tape / repair box
        mats["ClothCharcoal"],  # 3 hung courier jacket / gloves
        mats["ClothLight"],     # 4 parkour sneakers soles
    ]
    # Industrial steel shelving rack (W_x=0.46, L_y=1.28, H_z=1.52) against East wall
    for sx in (-0.20, 0.20):
        for sy in (-0.60, 0.60):
            _add_beveled_box(bm_c, (0.045, 0.045, 1.52), (sx, sy, 0.76), 0, 0.006)
    for sz in (0.14, 0.72, 1.32):
        _add_beveled_box(bm_c, (0.46, 1.26, 0.035), (0.0, 0.0, sz), 1, 0.006)
    # Pegboard backplate above/beside rack holding backpack hook & hung courier jacket
    _add_beveled_box(bm_c, (0.04, 1.20, 1.05), (0.21, 0.0, 1.65), 0, 0.008)
    _add_beveled_box(bm_c, (0.16, 0.05, 0.04), (0.12, 0.36, 1.82), 0, 0.004)  # raised backpack hook
    # Hung Courier Windbreaker Jacket (next to backpack hook at Y=-0.26)
    _add_beveled_box(bm_c, (0.11, 0.42, 0.62), (0.10, -0.26, 1.56), 3, 0.018)
    _add_beveled_box(bm_c, (0.12, 0.14, 0.24), (0.09, -0.44, 1.72), 2, 0.010)
    _add_beveled_box(bm_c, (0.12, 0.14, 0.24), (0.09, -0.08, 1.72), 2, 0.010)
    # Delivery Parcels stacked toward left shelf side (leaving backpack clear on right)
    _add_beveled_box(bm_c, (0.36, 0.42, 0.24), (-0.02, -0.34, 1.46), 1, 0.010)
    _add_beveled_box(bm_c, (0.28, 0.28, 0.18), (0.0, 0.06, 1.43), 1, 0.010)
    _add_beveled_box(bm_c, (0.37, 0.06, 0.02), (-0.02, -0.34, 1.58), 2, 0.002)  # amber seal tape
    # Repair Kit Box + Utility Gloves on mid shelf (Z=0.74)
    _add_beveled_box(bm_c, (0.32, 0.42, 0.18), (-0.02, 0.26, 0.85), 2, 0.012)
    _add_beveled_box(bm_c, (0.16, 0.12, 0.05), (-0.04, -0.22, 0.78), 3, 0.008)
    _add_beveled_box(bm_c, (0.16, 0.12, 0.05), (-0.04, -0.38, 0.78), 3, 0.008)
    # Pair of stylized Parkour Sneakers on bottom shelf (Z=0.16)
    for py in (-0.28, -0.08):
        _add_beveled_box(bm_c, (0.28, 0.11, 0.04), (-0.02, py, 0.18), 4, 0.008)
        _add_beveled_box(bm_c, (0.24, 0.10, 0.09), (0.0, py, 0.24), 3, 0.012)
        _add_beveled_box(bm_c, (0.10, 0.105, 0.03), (-0.02, py, 0.23), 2, 0.004)
    _finalize_and_export("LoftCourierCorner", bm_c, m_c, GLB_DIR / "loft_courier_corner.glb")

    # Entrance Door Assembly + Digital Keypad + Utility Panel + Shoe Storage + Hooks
    bm_e = bmesh.new()
    m_e = [
        mats["Graphite"],       # 0 frame/door steel
        mats["VentMetal"],      # 1 recessed panel / utility panel
        mats["ScreenCyan"],     # 2 access keypad glow
        mats["WoodDark"],       # 3 shoe storage
    ]
    # Heavy Industrial Door Frame (open center so hinged door swings cleanly in Godot!)
    _add_beveled_box(bm_e, (0.12, 0.16, 2.30), (-0.60, 0.0, 1.15), 0, 0.010)  # left jamb
    _add_beveled_box(bm_e, (0.12, 0.16, 2.30), (0.60, 0.0, 1.15), 0, 0.010)   # right jamb
    _add_beveled_box(bm_e, (1.32, 0.18, 0.10), (0.0, 0.0, 2.30), 0, 0.010)    # header lintel
    _add_beveled_box(bm_e, (1.20, 0.16, 0.03), (0.0, 0.0, 0.015), 1, 0.004)   # threshold plate
    # Digital Access Panel to the right (+0.78)
    _add_beveled_box(bm_e, (0.18, 0.06, 0.28), (0.78, -0.04, 1.35), 0, 0.008)
    _add_beveled_box(bm_e, (0.12, 0.02, 0.14), (0.78, -0.065, 1.39), 2, 0.003)
    # Utility Breaker Box + Wall Hooks on side
    _add_beveled_box(bm_e, (0.36, 0.10, 0.48), (1.18, -0.03, 1.48), 1, 0.010)
    for hx in (-0.90, -1.06, -1.22):
        _add_cyl(bm_e, 0.015, 0.015, 0.06, 8, (hx, -0.04, 1.52), 0, (90.0, 0.0, 0.0))
    # Compact Shoe Storage Bench (at X=-1.08)
    _add_beveled_box(bm_e, (0.88, 0.36, 0.38), (-1.08, -0.14, 0.19), 3, 0.012)
    _add_beveled_box(bm_e, (0.80, 0.30, 0.03), (-1.08, -0.14, 0.20), 0, 0.005)
    _finalize_and_export("LoftEntranceSet", bm_e, m_e, GLB_DIR / "loft_entrance_set.glb")


def main() -> None:
    _reset()
    BLEND_OUT.parent.mkdir(parents=True, exist_ok=True)
    GLB_DIR.mkdir(parents=True, exist_ok=True)

    mats = {
        "Graphite": _make_mat("GraphiteMetal", (0.18, 0.20, 0.24, 1.0), 0.72),
        "ConcreteLight": _make_mat("ConcretePatch", (0.27, 0.28, 0.33, 1.0), 0.90),
        "VentMetal": _make_mat("VentMetal", (0.30, 0.33, 0.38, 1.0), 0.70),
        "ConduitDark": _make_mat("ConduitDark", (0.12, 0.13, 0.16, 1.0), 0.78),
        "WoodDark": _make_mat("WoodDark", (0.34, 0.22, 0.14, 1.0), 0.84),
        "ScreenCyan": _make_mat("ScreenCyan", (0.14, 0.86, 0.98, 1.0), 0.30, emit=1.6),
        "ScreenAmber": _make_mat("ScreenAmber", (0.96, 0.62, 0.16, 1.0), 0.30, emit=1.4),
        "ClothCharcoal": _make_mat("ClothCharcoal", (0.20, 0.21, 0.25, 1.0), 0.92),
        "ClothLight": _make_mat("ClothLight", (0.72, 0.74, 0.78, 1.0), 0.92),
        "PaperNote": _make_mat("PaperNote", (0.86, 0.80, 0.58, 1.0), 0.88),
        "AmberAccent": _make_mat("AmberAccent", (0.92, 0.56, 0.14, 1.0), 0.68),
        "CounterSteel": _make_mat("CounterSteel", (0.48, 0.52, 0.58, 1.0), 0.58),
    }

    _build_shell_details(mats)
    _build_workstation_kit(mats)
    _build_living_kit(mats)
    _build_courier_and_entrance_kits(mats)

    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))
    print(f"SAVED_DEN_BLEND={BLEND_OUT}")


if __name__ == "__main__":
    main()
