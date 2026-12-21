"""Blender 5.1 stylized anime low-poly rigged NPC generator for ECHOBOUND.

Derives a clean ~5k-tri sculpted humanoid citizen mesh from kai_refined.blend
(removing Kai's satchel silhouette, lifting & cropping hair for an open anime
face, generating a crisp 1024x1024 painted face/skin texture, and separating
semantic Skirt/SkinFace, Jacket, Pants, Hair, and Shoes slots) bound to the
11-bone NPC_Rig with smooth idle, walk, wave, and inspect animations.
"""

from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Quaternion, Vector

KAI_REF_BLEND = Path(r"S:\ECHO BOUND\Models\characters\kai_refined.blend")
BLEND_OUT = Path(r"S:\ECHO BOUND\Models\characters\npc_citizen.blend")
GLB_OUT = Path(r"S:\ECHO BOUND\EchoBoundGame\assets\characters\npc_citizen.glb")
TEX_OUT = Path(r"S:\ECHO BOUND\EchoBoundGame\assets\characters\npc_citizen_albedo.png")
PREVIEW_DIR = Path(
    r"C:\Users\GOPI GUNDLAPLLI\.gemini\antigravity\brain"
    r"\2bdd3b49-6e40-4f90-ab6c-d04d077d61ca\scratch"
)

NPC_GROUP_MAP: dict[str, str] = {
    "Hips": "Hips",
    "Spine": "Hips",
    "Spine1": "Chest",
    "Spine2": "Chest",
    "Neck": "Chest",
    "Head": "Head",
    "LeftShoulder": "Chest",
    "LeftArm": "UpperArm.L",
    "LeftForeArm": "ForeArm.L",
    "LeftHand": "ForeArm.L",
    "RightShoulder": "Chest",
    "RightArm": "UpperArm.R",
    "RightForeArm": "ForeArm.R",
    "RightHand": "ForeArm.R",
    "LeftUpLeg": "Thigh.L",
    "LeftLeg": "Shin.L",
    "LeftFoot": "Shin.L",
    "LeftToeBase": "Shin.L",
    "RightUpLeg": "Thigh.R",
    "RightLeg": "Shin.R",
    "RightFoot": "Shin.R",
    "RightToeBase": "Shin.R",
}


def _sstep(edge0: float, edge1: float, val: np.ndarray) -> np.ndarray:
    t = np.clip((val - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _blend(base: np.ndarray, color: tuple[float, float, float], alpha: np.ndarray) -> np.ndarray:
    col = np.array(color, dtype=np.float32).reshape(1, 1, 3)
    a = np.clip(alpha, 0.0, 1.0)[:, :, None]
    return base * (1.0 - a) + col * a


def _aim_bone_in_pose(arm_obj: bpy.types.Object, pbone_name: str, tgt_world: Vector) -> None:
    pb = arm_obj.pose.bones.get(pbone_name)
    if not pb:
        return
    bpy.context.view_layer.update()
    cur = (arm_obj.matrix_world @ pb.tail - arm_obj.matrix_world @ pb.head).normalized()
    tgt = tgt_world.normalized()
    if cur.length < 1e-5 or tgt.length < 1e-5:
        return
    rot_w = cur.rotation_difference(tgt)
    mw = arm_obj.matrix_world @ pb.matrix
    loc, rot, _scale = mw.decompose()
    rm = (rot_w @ rot).to_matrix().to_4x4()
    rm.translation = loc
    pb.matrix = arm_obj.matrix_world.inverted() @ rm
    bpy.context.view_layer.update()


def _create_citizen_face_texture() -> bpy.types.Image:
    """Paint a 1024x1024 warm skin + crisp anime eyes/brows/mouth UV map for SkinFace."""
    size = 1024
    skin = (0.87, 0.70, 0.58)
    rgb = np.zeros((size, size, 3), dtype=np.float32)
    rgb[:, :] = skin

    # Invert refine_kai_blender.py face UV rect: u=[0.04..0.48], v=[0.75..0.98]
    u_grid = np.linspace(0.0, 1.0, size, dtype=np.float32)[None, :]
    v_grid = np.linspace(0.0, 1.0, size, dtype=np.float32)[:, None]
    in_face = (u_grid >= 0.035) & (u_grid <= 0.485) & (v_grid >= 0.745) & (v_grid <= 0.985)
    x = ((u_grid - 0.04) / 0.44) * 0.150 - 0.075
    z = ((v_grid - 0.75) / 0.23) * 0.110 + 1.545
    ax = np.abs(x)
    ff = in_face.astype(np.float32)

    # Slight warm anime cheek / nose-bridge blush
    cheek_d = np.hypot((ax - 0.030) / 0.014, (z - 1.594) / 0.007)
    rgb = _blend(rgb, (0.86, 0.61, 0.53), ff * _sstep(1.1, 0.2, cheek_d) * 0.35)

    for sx in (-1.0, 1.0):
        dx = x - sx * 0.0245
        dz = z - (1.613 + 0.0014 * ((ax - 0.024) / 0.010))
        d_sclera = np.hypot(dx / 0.0118, dz / 0.0064)
        rgb = _blend(rgb, (0.97, 0.98, 0.99), ff * _sstep(1.06, 0.86, d_sclera))

        lash_arc = np.abs(dz - (0.0052 - 0.0020 * (dx / 0.0122) ** 2))
        a_lash = ff * _sstep(0.0130, 0.0104, np.abs(dx)) * _sstep(0.0024, 0.0008, lash_arc)
        rgb = _blend(rgb, (0.06, 0.06, 0.09), a_lash)

        d_iris = np.hypot(dx / 0.0060, (dz - 0.0002) / 0.0055)
        rgb = _blend(rgb, (0.20, 0.31, 0.45), ff * _sstep(1.06, 0.86, d_iris))
        d_pupil = np.hypot(dx / 0.0029, dz / 0.0029)
        rgb = _blend(rgb, (0.05, 0.05, 0.07), ff * _sstep(1.06, 0.84, d_pupil))
        d_glint = np.hypot((x - (sx * 0.0245 + 0.0024)) / 0.0019, (dz - 0.0022) / 0.0019)
        rgb = _blend(rgb, (0.99, 0.99, 1.0), ff * _sstep(1.08, 0.65, d_glint))

        brow_z = 1.629 + 0.0020 * ((ax - 0.014) / 0.022)
        a_brow = (
            ff
            * _sstep(0.0110, 0.0140, x * sx)
            * _sstep(0.0390, 0.0350, x * sx)
            * _sstep(0.0028, 0.0012, np.abs(z - brow_z))
        )
        rgb = _blend(rgb, (0.15, 0.12, 0.11), a_brow)

    a_nose = ff * _sstep(0.0046, 0.0018, ax) * _sstep(0.0032, 0.0012, np.abs(z - 1.596))
    rgb = _blend(rgb, (0.72, 0.50, 0.40), a_nose)
    smile_curve = 1.576 + 0.0012 * (ax / 0.013) ** 2
    a_mouth = ff * _sstep(0.0135, 0.0095, ax) * _sstep(0.0018, 0.0007, np.abs(z - smile_curve))
    rgb = _blend(rgb, (0.50, 0.28, 0.23), a_mouth)

    out_rgba = np.ones((size, size, 4), dtype=np.float32)
    out_rgba[:, :, :3] = np.clip(rgb, 0.0, 1.0)
    img = bpy.data.images.new("NPCCitizenAlbedo", width=size, height=size, alpha=False)
    img.colorspace_settings.name = "sRGB"
    img.pixels.foreach_set(out_rgba.ravel())
    img.filepath_raw = str(TEX_OUT)
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def _make_mat(
    name: str, color: tuple[float, float, float, float], tex: bpy.types.Image | None = None
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Roughness"].default_value = 0.88
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.0
        if tex:
            t_node = nt.nodes.new("ShaderNodeTexImage")
            t_node.image = tex
            nt.links.new(t_node.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            bsdf.inputs["Base Color"].default_value = color
    return mat


def _fold_vertex_groups(mesh_obj: bpy.types.Object) -> None:
    accum: dict[int, dict[str, float]] = {}
    for v in mesh_obj.data.vertices:
        row: dict[str, float] = {}
        for g in v.groups:
            src = mesh_obj.vertex_groups[g.group].name
            tgt = NPC_GROUP_MAP.get(src)
            if not tgt:
                if "LeftHand" in src or "LeftForeArm" in src:
                    tgt = "ForeArm.L"
                elif "RightHand" in src or "RightForeArm" in src:
                    tgt = "ForeArm.R"
                elif "Left" in src:
                    tgt = "UpperArm.L" if "Arm" in src else "Thigh.L"
                elif "Right" in src:
                    tgt = "UpperArm.R" if "Arm" in src else "Thigh.R"
                else:
                    tgt = "Chest"
            row[tgt] = row.get(tgt, 0.0) + float(g.weight)
        tot = sum(row.values())
        if tot > 1e-5:
            for k in row:
                row[k] /= tot
        accum[v.index] = row

    mesh_obj.vertex_groups.clear()
    bones = [
        "Hips", "Chest", "Head",
        "UpperArm.L", "ForeArm.L",
        "UpperArm.R", "ForeArm.R",
        "Thigh.L", "Shin.L",
        "Thigh.R", "Shin.R",
    ]
    vmap = {b: mesh_obj.vertex_groups.new(name=b) for b in bones}
    for vi, weights in accum.items():
        for b, w in weights.items():
            if b in vmap and w > 0.001:
                vmap[b].add([vi], w, "REPLACE")


def _build_npc_armature(joints: dict[str, tuple[Vector, Vector]]) -> bpy.types.Object:
    arm_data = bpy.data.armatures.new("NPC_Armature")
    arm_obj = bpy.data.objects.new("NPC_Rig", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    specs = [
        ("Hips", joints["Hips"][0], joints["Spine1"][0], None),
        ("Chest", joints["Spine1"][0], joints["Head"][0] - Vector((0, 0, 0.04)), "Hips"),
        ("Head", joints["Head"][0], joints["Head"][0] + Vector((0, 0, 0.24)), "Chest"),
        ("UpperArm.L", joints["LeftArm"][0], joints["LeftForeArm"][0], "Chest"),
        ("ForeArm.L", joints["LeftForeArm"][0], joints["LeftHand"][0], "UpperArm.L"),
        ("UpperArm.R", joints["RightArm"][0], joints["RightForeArm"][0], "Chest"),
        ("ForeArm.R", joints["RightForeArm"][0], joints["RightHand"][0], "UpperArm.R"),
        ("Thigh.L", joints["LeftUpLeg"][0], joints["LeftLeg"][0], "Hips"),
        ("Shin.L", joints["LeftLeg"][0], joints["LeftFoot"][0], "Thigh.L"),
        ("Thigh.R", joints["RightUpLeg"][0], joints["RightLeg"][0], "Hips"),
        ("Shin.R", joints["RightLeg"][0], joints["RightFoot"][0], "Thigh.R"),
    ]
    ebones: dict[str, bpy.types.EditBone] = {}
    for bname, h, t, pname in specs:
        eb = arm_data.edit_bones.new(bname)
        eb.head = h
        eb.tail = t if (t - h).length > 0.02 else h + Vector((0, 0, 0.12))
        eb.roll = 0.0
        if pname:
            eb.parent = ebones[pname]
        ebones[bname] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def _key_pose(
    arm: bpy.types.Object,
    frame: int,
    poses: dict[str, tuple[float, float, float]],
    loc_hips: tuple[float, float, float] | None = None,
) -> None:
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

    act_idle = bpy.data.actions.new("idle")
    arm_obj.animation_data.action = act_idle
    _reset_pose(arm_obj)
    for f, sway, hy in [(1, 0.0, -3.5), (24, 1.8, 4.0), (49, 0.0, -3.5)]:
        _key_pose(
            arm_obj, f,
            {
                "Chest": (sway, 0.0, 0.0),
                "Head": (-sway, hy, 0.0),
                "UpperArm.L": (2.0, 0.0, 5.0),
                "UpperArm.R": (2.0, 0.0, -5.0),
                "ForeArm.L": (-10.0, 0.0, 0.0),
                "ForeArm.R": (-10.0, 0.0, 0.0),
            },
            loc_hips=(0.0, 0.0, 0.008 * math.sin((f / 48.0) * math.tau)),
        )
    _push_nla(arm_obj, "idle", 49, act_idle)

    act_walk = bpy.data.actions.new("walk")
    arm_obj.animation_data.action = act_walk
    _reset_pose(arm_obj)
    steps = [
        (1, 24.0, -22.0, 10.0, 20.0, -18.0, 16.0, 0.015),
        (8, 2.0, -6.0, 28.0, 10.0, 0.0, 0.0, -0.010),
        (15, -22.0, 24.0, 20.0, 10.0, 16.0, -18.0, 0.015),
        (22, -6.0, 2.0, 10.0, 28.0, 0.0, 0.0, -0.010),
        (29, 24.0, -22.0, 10.0, 20.0, -18.0, 16.0, 0.015),
    ]
    for f, tl, tr, sl, sr, al, ar, bob in steps:
        _key_pose(
            arm_obj, f,
            {
                "Hips": (0.0, 0.0, (tl - tr) * 0.12),
                "Chest": (3.5, 0.0, (tr - tl) * 0.14),
                "Thigh.L": (tl, 0.0, 0.0),
                "Thigh.R": (tr, 0.0, 0.0),
                "Shin.L": (sl, 0.0, 0.0),
                "Shin.R": (sr, 0.0, 0.0),
                "UpperArm.L": (al, 0.0, 3.0),
                "UpperArm.R": (ar, 0.0, -3.0),
                "ForeArm.L": (-16.0, 0.0, 0.0),
                "ForeArm.R": (-16.0, 0.0, 0.0),
            },
            loc_hips=(0.0, 0.0, bob),
        )
    _push_nla(arm_obj, "walk", 29, act_walk)

    act_wave = bpy.data.actions.new("wave")
    arm_obj.animation_data.action = act_wave
    _reset_pose(arm_obj)
    for f, wz in [(1, -14.0), (18, 18.0), (37, -14.0)]:
        _key_pose(
            arm_obj, f,
            {
                "Chest": (-2.0, -4.0, 0.0),
                "Head": (0.0, 6.0, 0.0),
                "UpperArm.R": (-118.0, 0.0, wz),
                "ForeArm.R": (-24.0, 0.0, wz * 0.5),
                "UpperArm.L": (3.0, 0.0, 4.0),
            },
        )
    _push_nla(arm_obj, "wave", 37, act_wave)

    act_insp = bpy.data.actions.new("inspect")
    arm_obj.animation_data.action = act_insp
    _reset_pose(arm_obj)
    for f, hy in [(1, -10.0), (20, 12.0), (41, -10.0)]:
        _key_pose(
            arm_obj, f,
            {
                "Chest": (8.0, 0.0, 0.0),
                "Head": (10.0, hy, 0.0),
                "UpperArm.R": (-38.0, 0.0, 10.0),
                "ForeArm.R": (-54.0, 0.0, 0.0),
                "UpperArm.L": (-14.0, 0.0, 6.0),
            },
        )
    _push_nla(arm_obj, "inspect", 41, act_insp)
    arm_obj.animation_data.action = None


def build_npc_citizen() -> None:
    """Build sculpted anime low-poly Helios citizen rigged mesh from kai_refined."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    BLEND_OUT.parent.mkdir(parents=True, exist_ok=True)
    GLB_OUT.parent.mkdir(parents=True, exist_ok=True)

    with bpy.data.libraries.load(str(KAI_REF_BLEND), link=False) as (_df, data_to):
        data_to.objects = ["KaiArmature", "KaiBody"]
    k_arm = bpy.data.objects["KaiArmature"]
    c_mesh = bpy.data.objects["KaiBody"]
    c_mesh.name = "CitizenMesh"
    c_mesh.data.name = "NPC_Citizen_Mesh"
    scene.collection.objects.link(k_arm)
    scene.collection.objects.link(c_mesh)

    if k_arm.animation_data:
        k_arm.animation_data_clear()
    for pb in k_arm.pose.bones:
        pb.matrix_basis.identity()
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = Vector((1.0, 1.0, 1.0))
    bpy.context.view_layer.update()

    # Pose into relaxed citizen stance (arms resting naturally down beside sides)
    bpy.context.view_layer.objects.active = k_arm
    bpy.ops.object.mode_set(mode="POSE")
    for pname, tvec in [
        ("LeftArm", Vector((0.24, -0.02, -0.97))),
        ("LeftForeArm", Vector((0.09, -0.05, -0.99))),
        ("LeftHand", Vector((0.04, -0.04, -1.0))),
        ("RightArm", Vector((-0.24, -0.02, -0.97))),
        ("RightForeArm", Vector((-0.09, -0.05, -0.99))),
        ("RightHand", Vector((-0.04, -0.04, -1.0))),
        ("LeftUpLeg", Vector((0.0, 0.0, -1.0))),
        ("LeftLeg", Vector((0.0, 0.0, -1.0))),
        ("RightUpLeg", Vector((0.0, 0.0, -1.0))),
        ("RightLeg", Vector((0.0, 0.0, -1.0))),
    ]:
        _aim_bone_in_pose(k_arm, pname, tvec)

    joints = {}
    for b in k_arm.pose.bones:
        clean = b.name.replace("mixamorig:", "")
        joints[clean] = ((k_arm.matrix_world @ b.head).copy(), (k_arm.matrix_world @ b.tail).copy())
    bpy.ops.object.mode_set(mode="OBJECT")

    # Apply armature & clear parent before styling
    bpy.context.view_layer.objects.active = c_mesh
    c_mesh.select_set(True)
    arm_mod = next((m for m in c_mesh.modifiers if m.type == "ARMATURE"), None)
    if arm_mod:
        bpy.ops.object.modifier_apply(modifier=arm_mod.name)
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Reshape silhouette so Citizens are sleek & distinct from Kai:
    # 1. Flatten protagonist hip courier satchel bulge (x < -0.172, 0.78 <= z <= 1.09)
    # 2. Lift front forehead bangs (+0.024z) & gently crop top hair spikes
    min_z = min(v.co.z for v in c_mesh.data.vertices)
    ys = [v.co.y for v in c_mesh.data.vertices]
    mid_y = 0.5 * (min(ys) + max(ys))
    for v in c_mesh.data.vertices:
        v.co.y -= mid_y
        v.co.z -= min_z
        if v.co.x < -0.168 and 0.76 <= v.co.z <= 1.12 and v.co.y < 0.14:
            v.co.x = -0.162 - (abs(v.co.x) - 0.168) * 0.15
        if 1.590 < v.co.z < 1.670 and v.co.y < -0.090 and abs(v.co.x) < 0.070:
            tw = max(0.0, 1.0 - abs(v.co.x) / 0.070)
            v.co.z += 0.024 * tw
        if v.co.z > 1.70:
            v.co.z = 1.70 + (v.co.z - 1.70) * 0.45
    c_mesh.data.update()

    # Shift captured joint coordinates to match mesh centering
    joints = {
        k: (
            Vector((h.x, h.y - mid_y, h.z - min_z)),
            Vector((t.x, t.y - mid_y, t.z - min_z)),
        )
        for k, (h, t) in joints.items()
    }

    # Decimate cleanly to ~5.4k tris for performant crowd rendering while keeping UV face seams
    dec = c_mesh.modifiers.new("CitizenDecimate", "DECIMATE")
    dec.decimate_type = "COLLAPSE"
    dec.ratio = 0.36
    dec.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=dec.name)

    # Clear existing single material & assign 5 semantic slots (SkinFace, Jacket, Pants, Hair, Shoes)
    face_tex = _create_citizen_face_texture()
    c_mesh.data.materials.clear()
    for m in [
        _make_mat("SkinFace", (0.87, 0.70, 0.58, 1.0), tex=face_tex),
        _make_mat("Jacket", (0.92, 0.94, 0.97, 1.0)),
        _make_mat("Pants", (0.15, 0.18, 0.25, 1.0)),
        _make_mat("Hair", (0.17, 0.13, 0.12, 1.0)),
        _make_mat("Shoes", (0.76, 0.78, 0.82, 1.0)),
    ]:
        c_mesh.data.materials.append(m)

    l_hand_z = joints["LeftHand"][0].z
    bm = bmesh.new()
    bm.from_mesh(c_mesh.data)
    uv_lay = bm.loops.layers.uv.verify()
    for f in bm.faces:
        cent = f.calc_center_median()
        cx, cy, cz = cent.x, cent.y, cent.z
        ax = abs(cx)
        # Hair crown / back / bangs above face rect
        in_uv_face = False
        for lp in f.loops:
            uv = lp[uv_lay].uv
            if 0.035 <= uv.x <= 0.485 and 0.745 <= uv.y <= 0.985:
                in_uv_face = True
                break
        if cz < 0.155:
            f.material_index = 4  # Shoes
        elif cz > 1.600 and (not in_uv_face) and (cz > 1.655 or cy >= 0.008 or ax >= 0.070):
            f.material_index = 3  # Hair
        elif in_uv_face or (1.49 <= cz <= 1.66 and ax < 0.056 and cy < 0.015):
            f.material_index = 0  # SkinFace (Face, Neck)
        elif cz <= l_hand_z + 0.055 and ax > 0.18 and cz >= 0.65:
            f.material_index = 0  # SkinFace (Hands)
        elif cz >= 0.975:
            f.material_index = 1  # Jacket (Torso + Sleeves)
        else:
            f.material_index = 2  # Pants
        f.smooth = f.material_index != 3
    bm.to_mesh(c_mesh.data)
    bm.free()
    c_mesh.data.update()

    # Bind cleanly to 11-bone NPC_Rig
    _fold_vertex_groups(c_mesh)
    npc_arm = _build_npc_armature(joints)
    c_mesh.parent = npc_arm
    mod = c_mesh.modifiers.new("Armature", "ARMATURE")
    mod.object = npc_arm
    mod.use_vertex_groups = True

    bpy.data.objects.remove(k_arm, do_unlink=True)
    for block in (bpy.data.armatures, bpy.data.meshes, bpy.data.actions):
        for item in list(block):
            if item.users == 0:
                block.remove(item)

    _bake_actions(npc_arm)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))
    bpy.ops.object.select_all(action="DESELECT")
    npc_arm.select_set(True)
    c_mesh.select_set(True)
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
        export_skins=True,
    )
    tris = sum(len(p.vertices) - 2 for p in c_mesh.data.polygons)
    print(f"NPC_GLB_READY={GLB_OUT} tris={tris}")


if __name__ == "__main__":
    build_npc_citizen()
