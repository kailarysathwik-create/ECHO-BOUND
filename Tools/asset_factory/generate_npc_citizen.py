"""Blender 5.1 procedural stylized low-poly rigged NPC generator for ECHOBOUND.

Creates a sculpted, non-blocky cel-shaded city citizen/courier rigged mesh
with baked idle, walk, wave, and inspect actions exported to GLB.
"""

from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

BLEND_OUT = Path(r"S:\ECHO BOUND\Models\characters\npc_citizen.blend")
GLB_OUT = Path(r"S:\ECHO BOUND\EchoBoundGame\assets\characters\npc_citizen.glb")


def _reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def _make_mat(name: str, color: tuple[float, float, float, float], emit: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bc = bsdf.inputs.get("Base Color")
        if bc:
            bc.default_value = color
        rough = bsdf.inputs.get("Roughness")
        if rough:
            rough.default_value = 0.72
        if emit > 0.0:
            ec = bsdf.inputs.get("Emission Color")
            if ec:
                ec.default_value = color
            es = bsdf.inputs.get("Emission Strength")
            if es:
                es.default_value = emit
    return mat


def _add_taper_limb(
    bm: bmesh.types.BMesh,
    p0: Vector,
    p1: Vector,
    r0: tuple[float, float],
    r1: tuple[float, float],
    segs: int,
    rings: int,
    mat_idx: int,
    vcolor: tuple[float, float, float, float],
    vgroup_id: int,
    deform_layer: bmesh.types.BMLayerItem,
    color_layer: bmesh.types.BMLayerItem,
    mid_bulge: float = 1.0,
) -> None:
    """Build an organic smoothly-tapered multi-ring limb capsule along p0 -> p1."""
    axis = p1 - p0
    length = axis.length
    if length < 1e-4:
        return
    z_dir = axis.normalized()
    up_ref = Vector((0.0, 1.0, 0.0)) if abs(z_dir.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    x_dir = z_dir.cross(up_ref).normalized()
    y_dir = z_dir.cross(x_dir).normalized()

    ring_verts: list[list[bmesh.types.BMVert]] = []
    for ri in range(rings + 1):
        t = ri / rings
        # Smooth pinch at ends + optional organic muscle curve in middle
        bell = math.sin(t * math.pi)
        rx = r0[0] + (r1[0] - r0[0]) * t
        ry = r0[1] + (r1[1] - r0[1]) * t
        if mid_bulge != 1.0:
            s = 1.0 + (mid_bulge - 1.0) * bell
            rx *= s
            ry *= s
        center = p0.lerp(p1, t)
        verts_row: list[bmesh.types.BMVert] = []
        for si in range(segs):
            ang = (si / segs) * math.tau
            pt = center + x_dir * (math.cos(ang) * rx) + y_dir * (math.sin(ang) * ry)
            v = bm.verts.new(pt)
            v[deform_layer][vgroup_id] = 1.0
            verts_row.append(v)
        ring_verts.append(verts_row)

    for ri in range(rings):
        row_a = ring_verts[ri]
        row_b = ring_verts[ri + 1]
        for si in range(segs):
            ns = (si + 1) % segs
            f = bm.faces.new((row_a[si], row_a[ns], row_b[ns], row_b[si]))
            f.material_index = mat_idx
            f.smooth = True
            for loop in f.loops:
                loop[color_layer] = vcolor

    # Cap ends cleanly
    cap_bot = bm.verts.new(p0 - z_dir * (min(r0) * 0.25))
    cap_bot[deform_layer][vgroup_id] = 1.0
    cap_top = bm.verts.new(p1 + z_dir * (min(r1) * 0.25))
    cap_top[deform_layer][vgroup_id] = 1.0
    for si in range(segs):
        ns = (si + 1) % segs
        fb = bm.faces.new((cap_bot, ring_verts[0][ns], ring_verts[0][si]))
        fb.material_index = mat_idx
        fb.smooth = True
        for loop in fb.loops:
            loop[color_layer] = vcolor
        ft = bm.faces.new((cap_top, ring_verts[-1][si], ring_verts[-1][ns]))
        ft.material_index = mat_idx
        ft.smooth = True
        for loop in ft.loops:
            loop[color_layer] = vcolor


def _add_sculpted_head_and_hair(
    bm: bmesh.types.BMesh,
    head_idx: int,
    deform_layer: bmesh.types.BMLayerItem,
    color_layer: bmesh.types.BMLayerItem,
) -> None:
    """Create contoured stylized cranium, jawline, hair tufts, and curved visor."""
    skin_col = (0.86, 0.72, 0.62, 1.0)
    hair_col = (0.12, 0.14, 0.22, 1.0)
    visor_col = (0.20, 0.92, 0.96, 1.0)

    # 1. Contoured stylized head (sphere sculpted narrower at chin, taller profile)
    res = bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=10, radius=0.128)
    head_center = Vector((0.0, 0.0, 1.56))
    for v in res["verts"]:
        p = v.co.copy()
        if p.z < 0.0:
            # Taper softly to anime jawline/chin facing -Y forward
            jaw = 1.0 + p.z * 2.2
            p.x *= max(0.58, jaw)
            p.y *= 0.88
            if p.y < 0.0:
                p.y -= 0.015 * (-p.z * 4.0)
        p.z *= 1.15
        v.co = head_center + p
        v[deform_layer][head_idx] = 1.0
    for f in bm.faces:
        if all(v in res["verts"] for v in f.verts):
            f.material_index = 0
            f.smooth = True
            for loop in f.loops:
                loop[color_layer] = skin_col

    # 2. Stylized swept hair silhouette tufts
    hair_specs = [
        (Vector((0.0, 0.015, 1.635)), Vector((0.145, 0.145, 0.095)), Euler((0.18, 0.0, 0.0))),
        (Vector((0.0, 0.085, 1.57)), Vector((0.125, 0.09, 0.10)), Euler((0.35, 0.0, 0.0))),
        (Vector((-0.075, -0.07, 1.63)), Vector((0.06, 0.10, 0.055)), Euler((-0.35, 0.15, 0.35))),
        (Vector((0.075, -0.07, 1.63)), Vector((0.06, 0.10, 0.055)), Euler((-0.35, -0.15, -0.35))),
        (Vector((0.0, -0.105, 1.65)), Vector((0.07, 0.11, 0.05)), Euler((-0.42, 0.0, 0.0))),
    ]
    for pos, scl, rot in hair_specs:
        hr = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
        mat = Matrix.Translation(pos) @ rot.to_matrix().to_4x4() @ Matrix.Diagonal((*scl, 1.0))
        hset = set(hr["verts"])
        for v in hr["verts"]:
            v.co = mat @ v.co
            v[deform_layer][head_idx] = 1.0
        for f in bm.faces:
            if all(v in hset for v in f.verts):
                f.material_index = 3
                f.smooth = True
                for loop in f.loops:
                    loop[color_layer] = hair_col

    # 3. Wraparound courier visor
    _add_taper_limb(
        bm,
        Vector((-0.105, -0.11, 1.57)),
        Vector((0.105, -0.11, 1.57)),
        (0.022, 0.030),
        (0.022, 0.030),
        8,
        4,
        4,
        visor_col,
        head_idx,
        deform_layer,
        color_layer,
        mid_bulge=1.18,
    )


def build_npc_citizen() -> None:
    """Build stylized low-poly rigged Helios citizen NPC and export GLB + BLEND."""
    _reset_scene()
    BLEND_OUT.parent.mkdir(parents=True, exist_ok=True)
    GLB_OUT.parent.mkdir(parents=True, exist_ok=True)

    # Create Armature
    arm_data = bpy.data.armatures.new("NPC_Armature")
    arm_obj = bpy.data.objects.new("NPC_Rig", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    bones_spec = {
        "Hips": (Vector((0, 0, 0.90)), Vector((0, 0, 1.04)), None),
        "Chest": (Vector((0, 0, 1.04)), Vector((0, 0, 1.40)), "Hips"),
        "Head": (Vector((0, 0, 1.42)), Vector((0, 0, 1.72)), "Chest"),
        "UpperArm.L": (Vector((-0.21, 0, 1.36)), Vector((-0.26, 0, 1.12)), "Chest"),
        "ForeArm.L": (Vector((-0.26, 0, 1.12)), Vector((-0.29, 0, 0.84)), "UpperArm.L"),
        "UpperArm.R": (Vector((0.21, 0, 1.36)), Vector((0.26, 0, 1.12)), "Chest"),
        "ForeArm.R": (Vector((0.26, 0, 1.12)), Vector((0.29, 0, 0.84)), "UpperArm.R"),
        "Thigh.L": (Vector((-0.10, 0, 0.88)), Vector((-0.10, 0, 0.48)), "Hips"),
        "Shin.L": (Vector((-0.10, 0, 0.48)), Vector((-0.10, 0, 0.08)), "Thigh.L"),
        "Thigh.R": (Vector((0.10, 0, 0.88)), Vector((0.10, 0, 0.48)), "Hips"),
        "Shin.R": (Vector((0.10, 0, 0.48)), Vector((0.10, 0, 0.08)), "Thigh.R"),
    }
    ebones: dict[str, bpy.types.EditBone] = {}
    for bname, (head, tail, parent_name) in bones_spec.items():
        eb = arm_data.edit_bones.new(bname)
        eb.head = head
        eb.tail = tail
        if parent_name:
            eb.parent = ebones[parent_name]
        ebones[bname] = eb
    bpy.ops.object.mode_set(mode="OBJECT")

    # Create stylized Mesh
    mesh_data = bpy.data.meshes.new("NPC_Citizen_Mesh")
    mesh_obj = bpy.data.objects.new("CitizenMesh", mesh_data)
    bpy.context.collection.objects.link(mesh_obj)
    mesh_obj.parent = arm_obj
    mod = mesh_obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm_obj

    bone_order = list(bones_spec.keys())
    vgroup_map = {bname: mesh_obj.vertex_groups.new(name=bname).index for bname in bone_order}

    mats = [
        _make_mat("Skin", (0.86, 0.72, 0.62, 1.0)),
        _make_mat("Jacket", (0.92, 0.94, 0.97, 1.0)),  # neutral light base for instance tint!
        _make_mat("Pants", (0.14, 0.17, 0.25, 1.0)),
        _make_mat("Hair", (0.12, 0.14, 0.22, 1.0)),
        _make_mat("Visor", (0.20, 0.92, 0.96, 1.0), emit=1.6),
        _make_mat("Shoes", (0.88, 0.90, 0.94, 1.0)),
    ]
    for m in mats:
        mesh_data.materials.append(m)

    bm = bmesh.new()
    deform_layer = bm.verts.layers.deform.verify()
    color_layer = bm.loops.layers.color.verify()

    jacket_col = (0.92, 0.94, 0.98, 1.0)
    trim_col = (0.22, 0.26, 0.34, 1.0)
    pants_col = (0.15, 0.18, 0.27, 1.0)
    shoe_col = (0.88, 0.91, 0.96, 1.0)
    skin_col = (0.86, 0.72, 0.62, 1.0)

    # Neck + Sculpted Torso / Jacket Collar + Messenger Pack
    _add_taper_limb(
        bm, Vector((0, 0, 1.38)), Vector((0, 0, 1.49)),
        (0.06, 0.06), (0.052, 0.052), 8, 2, 0, skin_col, vgroup_map["Chest"], deform_layer, color_layer
    )
    _add_taper_limb(
        bm, Vector((0, 0, 0.92)), Vector((0, 0, 1.40)),
        (0.155, 0.105), (0.205, 0.125), 12, 5, 1, jacket_col, vgroup_map["Chest"], deform_layer, color_layer,
        mid_bulge=0.94,
    )
    # High stylized tech collar
    _add_taper_limb(
        bm, Vector((0, 0.01, 1.36)), Vector((0, 0.01, 1.46)),
        (0.115, 0.095), (0.125, 0.105), 10, 2, 1, trim_col, vgroup_map["Chest"], deform_layer, color_layer
    )
    # Compact backpack / courier satchel
    _add_taper_limb(
        bm, Vector((0, 0.155, 1.02)), Vector((0, 0.165, 1.30)),
        (0.11, 0.06), (0.10, 0.055), 8, 3, 2, trim_col, vgroup_map["Chest"], deform_layer, color_layer
    )
    # Hips / belt
    _add_taper_limb(
        bm, Vector((0, 0, 0.85)), Vector((0, 0, 0.96)),
        (0.145, 0.10), (0.155, 0.105), 10, 2, 2, pants_col, vgroup_map["Hips"], deform_layer, color_layer
    )

    # Arms + Gloves
    for side, sgn in [("L", -1.0), ("R", 1.0)]:
        _add_taper_limb(
            bm, Vector((sgn * 0.20, 0, 1.36)), Vector((sgn * 0.26, 0, 1.12)),
            (0.066, 0.064), (0.054, 0.054), 10, 3, 1, jacket_col,
            vgroup_map[f"UpperArm.{side}"], deform_layer, color_layer, mid_bulge=1.08
        )
        _add_taper_limb(
            bm, Vector((sgn * 0.26, 0, 1.12)), Vector((sgn * 0.285, -0.02, 0.89)),
            (0.052, 0.052), (0.042, 0.042), 10, 3, 0, skin_col,
            vgroup_map[f"ForeArm.{side}"], deform_layer, color_layer
        )
        _add_taper_limb(
            bm, Vector((sgn * 0.285, -0.02, 0.89)), Vector((sgn * 0.29, -0.03, 0.80)),
            (0.046, 0.036), (0.034, 0.026), 8, 2, 2, trim_col,
            vgroup_map[f"ForeArm.{side}"], deform_layer, color_layer
        )

    # Tapered Trousers + Sleek Sneakers
    for side, sgn in [("L", -1.0), ("R", 1.0)]:
        _add_taper_limb(
            bm, Vector((sgn * 0.10, 0, 0.88)), Vector((sgn * 0.10, 0, 0.48)),
            (0.088, 0.088), (0.068, 0.068), 10, 3, 2, pants_col,
            vgroup_map[f"Thigh.{side}"], deform_layer, color_layer, mid_bulge=1.06
        )
        _add_taper_limb(
            bm, Vector((sgn * 0.10, 0, 0.48)), Vector((sgn * 0.10, 0.01, 0.08)),
            (0.068, 0.068), (0.052, 0.052), 10, 3, 2, pants_col,
            vgroup_map[f"Shin.{side}"], deform_layer, color_layer, mid_bulge=1.08
        )
        # Sneaker running forward along -Y
        _add_taper_limb(
            bm, Vector((sgn * 0.10, 0.05, 0.052)), Vector((sgn * 0.10, -0.17, 0.045)),
            (0.054, 0.052), (0.046, 0.034), 8, 2, 5, shoe_col,
            vgroup_map[f"Shin.{side}"], deform_layer, color_layer, mid_bulge=1.08
        )

    _add_sculpted_head_and_hair(bm, vgroup_map["Head"], deform_layer, color_layer)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh_data)
    bm.free()

    # Floor align exactly at Z=0
    min_z = min((mesh_obj.matrix_world @ v.co).z for v in mesh_data.vertices)
    if abs(min_z) > 1e-4:
        for v in mesh_data.vertices:
            v.co.z -= min_z
        mesh_data.update()

    # Smart UV project so TEXCOORD_0 exists cleanly
    bpy.context.view_layer.objects.active = mesh_obj
    mesh_obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")

    _bake_actions(arm_obj)

    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=str(GLB_OUT),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_animations=True,
        export_nla_strips=True,
        export_def_bones=True,
    )
    print(f"NPC_GLB_READY={GLB_OUT} tris={sum(len(p.vertices) - 2 for p in mesh_data.polygons)}")


def _key_pose(arm: bpy.types.Object, frame: int, poses: dict[str, tuple[float, float, float]], loc_hips: tuple[float, float, float] | None = None) -> None:
    if loc_hips is not None:
        pb_h = arm.pose.bones["Hips"]
        pb_h.location = Vector(loc_hips)
        pb_h.keyframe_insert(data_path="location", frame=frame)
    for bname, rot_deg in poses.items():
        pb = arm.pose.bones[bname]
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
        pb.keyframe_insert(data_path="rotation_euler", frame=frame)


def _reset_pose(arm: bpy.types.Object) -> None:
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = Euler((0, 0, 0), "XYZ")
        pb.location = Vector((0, 0, 0))


def _push_nla(arm: bpy.types.Object, name: str, end_f: int, act: bpy.types.Action) -> None:
    act.use_fake_user = True
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, 1, act)
    strip.action_frame_start = 1.0
    strip.action_frame_end = float(end_f)


def _bake_actions(arm_obj: bpy.types.Object) -> None:
    arm_obj.animation_data_create()
    bpy.context.scene.render.fps = 30

    # 1. idle (48 frames)
    act_idle = bpy.data.actions.new("idle")
    arm_obj.animation_data.action = act_idle
    _reset_pose(arm_obj)
    for f, sway, head_yaw in [(1, 0.0, -4.0), (24, 2.0, 5.0), (49, 0.0, -4.0)]:
        _key_pose(
            arm_obj, f,
            {
                "Chest": (sway, 0.0, 0.0),
                "Head": (-sway, head_yaw, 0.0),
                "UpperArm.L": (2.0, 0.0, 6.0),
                "UpperArm.R": (-2.0, 0.0, -6.0),
                "ForeArm.L": (-10.0, 0.0, 0.0),
                "ForeArm.R": (-10.0, 0.0, 0.0),
            },
            loc_hips=(0.0, 0.0, 0.01 * math.sin((f / 48.0) * math.tau)),
        )
    _push_nla(arm_obj, "idle", 49, act_idle)

    # 2. walk (28 frames)
    act_walk = bpy.data.actions.new("walk")
    arm_obj.animation_data.action = act_walk
    _reset_pose(arm_obj)
    steps = [
        (1, 26.0, -24.0, 12.0, 22.0, -22.0, 20.0, 0.02),
        (8, 2.0, -6.0, 32.0, 12.0, 0.0, 0.0, -0.01),
        (15, -24.0, 26.0, 22.0, 12.0, 20.0, -22.0, 0.02),
        (22, -6.0, 2.0, 12.0, 32.0, 0.0, 0.0, -0.01),
        (29, 26.0, -24.0, 12.0, 22.0, -22.0, 20.0, 0.02),
    ]
    for f, tl, tr, sl, sr, al, ar, bob in steps:
        _key_pose(
            arm_obj, f,
            {
                "Hips": (0.0, 0.0, (tl - tr) * 0.12),
                "Chest": (4.0, 0.0, (tr - tl) * 0.15),
                "Thigh.L": (tl, 0.0, 0.0),
                "Thigh.R": (tr, 0.0, 0.0),
                "Shin.L": (sl, 0.0, 0.0),
                "Shin.R": (sr, 0.0, 0.0),
                "UpperArm.L": (al, 0.0, 5.0),
                "UpperArm.R": (ar, 0.0, -5.0),
                "ForeArm.L": (-18.0, 0.0, 0.0),
                "ForeArm.R": (-18.0, 0.0, 0.0),
            },
            loc_hips=(0.0, 0.0, bob),
        )
    _push_nla(arm_obj, "walk", 29, act_walk)

    # 3. wave (36 frames)
    act_wave = bpy.data.actions.new("wave")
    arm_obj.animation_data.action = act_wave
    _reset_pose(arm_obj)
    for f, wz in [(1, -18.0), (18, 22.0), (37, -18.0)]:
        _key_pose(
            arm_obj, f,
            {
                "Chest": (-2.0, -5.0, 0.0),
                "Head": (0.0, 8.0, 0.0),
                "UpperArm.R": (-135.0, 0.0, wz),
                "ForeArm.R": (-28.0, 0.0, wz * 0.6),
                "UpperArm.L": (4.0, 0.0, 6.0),
            },
        )
    _push_nla(arm_obj, "wave", 37, act_wave)

    # 4. inspect (40 frames)
    act_insp = bpy.data.actions.new("inspect")
    arm_obj.animation_data.action = act_insp
    _reset_pose(arm_obj)
    for f, hy in [(1, -12.0), (20, 14.0), (41, -12.0)]:
        _key_pose(
            arm_obj, f,
            {
                "Chest": (10.0, 0.0, 0.0),
                "Head": (12.0, hy, 0.0),
                "UpperArm.R": (-42.0, 0.0, 12.0),
                "ForeArm.R": (-62.0, 0.0, 0.0),
                "UpperArm.L": (-16.0, 0.0, 8.0),
            },
        )
    _push_nla(arm_obj, "inspect", 41, act_insp)
    arm_obj.animation_data.action = None


if __name__ == "__main__":
    build_npc_citizen()
