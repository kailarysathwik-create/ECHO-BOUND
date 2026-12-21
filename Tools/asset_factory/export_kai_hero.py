"""Binds the sculpted KaiBody mesh cleanly to parkour_moves.glb's 20-bone T-pose armature.

Poses KaiBody from A-pose to T-pose, aligns anatomical shoulder, elbow, wrist,
hip, knee, and ankle joints coaxially with parkour_moves.glb bone pivots, locks
hip satchel weights rigidly to Hips/Spine, feathers joint transition bands to
eliminate candy-wrapper elbow/shoulder pinches, and exports kai_hero.glb.
"""

from __future__ import annotations

from pathlib import Path

import bpy
from mathutils import Quaternion, Vector

KAI_REF_BLEND = Path(r"S:\ECHO BOUND\Models\characters\kai_refined.blend")
PARKOUR_GLB = Path(r"S:\ECHO BOUND\EchoBoundGame\entities\player\parkour_moves.glb")
OUT_HERO_BLEND = Path(r"S:\ECHO BOUND\Models\characters\kai_hero_rigged.blend")
OUT_HERO_GLB = Path(r"S:\ECHO BOUND\EchoBoundGame\entities\player\kai_hero.glb")
PREVIEW_DIR = Path(
    r"C:\Users\GOPI GUNDLAPLLI\.gemini\antigravity\brain"
    r"\2bdd3b49-6e40-4f90-ab6c-d04d077d61ca\scratch"
)

GROUP_MERGE_MAP: dict[str, str] = {
    "Hips": "Hips",
    "Spine": "Spine",
    "Spine1": "Chest",
    "Spine2": "Chest",
    "Neck": "Neck",
    "Head": "Head",
    "LeftShoulder": "LeftShoulder",
    "LeftArm": "LeftUpperArm",
    "LeftForeArm": "LeftLowerArm",
    "LeftHand": "LeftHand",
    "RightShoulder": "RightShoulder",
    "RightArm": "RightUpperArm",
    "RightForeArm": "RightLowerArm",
    "RightHand": "RightHand",
    "LeftUpLeg": "LeftUpperLeg",
    "LeftLeg": "LeftLowerLeg",
    "LeftFoot": "LeftFoot",
    "LeftToeBase": "LeftFoot",
    "RightUpLeg": "RightUpperLeg",
    "RightLeg": "RightLowerLeg",
    "RightFoot": "RightFoot",
    "RightToeBase": "RightFoot",
}


def _sstep(e0: float, e1: float, x: float) -> float:
    if abs(e1 - e0) < 1e-6:
        return 1.0 if x >= e1 else 0.0
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def _merge_and_feather_weights(
    mesh_obj: bpy.types.Object, pm_heads: dict[str, Vector]
) -> None:
    """Fold 41 Mixamo vertex groups -> 20 bones, lock satchel, and feather joint creases."""
    accum: dict[int, dict[str, float]] = {}
    for v in mesh_obj.data.vertices:
        row: dict[str, float] = {}
        for g in v.groups:
            src_name = mesh_obj.vertex_groups[g.group].name
            tgt_name = GROUP_MERGE_MAP.get(src_name)
            if not tgt_name:
                if "LeftHand" in src_name:
                    tgt_name = "LeftHand"
                elif "RightHand" in src_name:
                    tgt_name = "RightHand"
                elif "Foot" in src_name or "Toe" in src_name:
                    tgt_name = "LeftFoot" if "Left" in src_name else "RightFoot"
                elif "Left" in src_name:
                    tgt_name = "LeftUpperArm" if "Arm" in src_name else "LeftUpperLeg"
                elif "Right" in src_name:
                    tgt_name = "RightUpperArm" if "Arm" in src_name else "RightUpperLeg"
                else:
                    tgt_name = "Chest"
            row[tgt_name] = row.get(tgt_name, 0.0) + float(g.weight)
        tot = sum(row.values())
        if tot > 1e-5:
            for k in row:
                row[k] /= tot
        accum[v.index] = row

    l_sh_x = pm_heads["LeftUpperArm"].x
    l_el_x = pm_heads["LeftLowerArm"].x
    l_wr_x = pm_heads["LeftHand"].x
    l_knee_z = pm_heads["LeftLowerLeg"].z
    l_hip_z = pm_heads["LeftUpperLeg"].z

    for v in mesh_obj.data.vertices:
        co = v.co
        ax = abs(co.x)
        row = accum[v.index]

        # 1. Rigidly lock hip courier satchel & lower pouch to Hips+Spine (zero thigh pull!)
        is_side_bag = co.x < -0.180 and 0.76 <= co.z <= 1.12 and co.y > -0.14
        is_back_bag = co.x < -0.142 and co.y > 0.032 and 0.78 <= co.z <= 1.10
        if is_side_bag or is_back_bag:
            accum[v.index] = {"Hips": 0.65, "Spine": 0.35}
            continue

        # 2. Feather arm joints smoothly across coaxial shoulder & elbow pivots
        if co.z > 1.24 and ax > l_sh_x - 0.06:
            side = "Left" if co.x >= 0.0 else "Right"
            sh_b = f"{side}Shoulder"
            ua_b = f"{side}UpperArm"
            la_b = f"{side}LowerArm"
            hd_b = f"{side}Hand"
            if l_sh_x - 0.05 <= ax <= l_sh_x + 0.08:
                # Shoulder deltoid blend: keep sleeve smooth across armpit & raise
                w_ua = _sstep(l_sh_x - 0.05, l_sh_x + 0.075, ax)
                w_rem = max(0.0, 1.0 - w_ua)
                accum[v.index] = {
                    ua_b: w_ua,
                    sh_b: w_rem * 0.62,
                    "Chest": w_rem * 0.38,
                }
            elif l_sh_x + 0.08 < ax < l_wr_x - 0.04:
                # Smooth 13cm elbow sleeve gradient (stops candy-wrapper forearm pinch)
                w_la = _sstep(l_el_x - 0.065, l_el_x + 0.065, ax)
                accum[v.index] = {ua_b: 1.0 - w_la, la_b: w_la}
            elif ax >= l_wr_x - 0.04:
                w_hd = _sstep(l_wr_x - 0.035, l_wr_x + 0.035, ax)
                accum[v.index] = {la_b: 1.0 - w_hd, hd_b: w_hd}
            continue

        # 3. Feather knee joints cleanly across +/-5.5cm
        if 0.25 <= co.z <= l_hip_z - 0.06 and ax < 0.26:
            side = "Left" if co.x >= 0.0 else "Right"
            ul_b = f"{side}UpperLeg"
            ll_b = f"{side}LowerLeg"
            if l_knee_z - 0.055 <= co.z <= l_knee_z + 0.055:
                w_up = _sstep(l_knee_z - 0.055, l_knee_z + 0.055, co.z)
                accum[v.index] = {ul_b: w_up, ll_b: 1.0 - w_up}

    mesh_obj.vertex_groups.clear()
    target_names = [
        "Root", "Hips", "Spine", "Chest", "Neck", "Head",
        "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
        "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
        "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand",
        "RightUpperLeg", "RightLowerLeg", "RightFoot",
    ]
    vg_lookup = {name: mesh_obj.vertex_groups.new(name=name) for name in target_names}
    for v_idx, weights in accum.items():
        tot = sum(weights.values())
        if tot <= 1e-5:
            continue
        for bname, w in weights.items():
            nw = w / tot
            if bname in vg_lookup and nw > 0.001:
                vg_lookup[bname].add([v_idx], nw, "REPLACE")


def _aim_bone_in_pose(
    arm_obj: bpy.types.Object,
    pbone_name: str,
    target_dir_world: Vector,
) -> None:
    pb = arm_obj.pose.bones.get(pbone_name)
    if not pb:
        return
    bpy.context.view_layer.update()
    cur_vec = (arm_obj.matrix_world @ pb.tail - arm_obj.matrix_world @ pb.head).normalized()
    tgt = target_dir_world.normalized()
    if cur_vec.length < 1e-5 or tgt.length < 1e-5:
        return
    rot_world = cur_vec.rotation_difference(tgt)
    m_world = arm_obj.matrix_world @ pb.matrix
    loc, rot, _scale = m_world.decompose()
    rot_mat = (rot_world @ rot).to_matrix().to_4x4()
    rot_mat.translation = loc
    pb.matrix = arm_obj.matrix_world.inverted() @ rot_mat
    bpy.context.view_layer.update()


def _align_kai_joints_to_skeleton(
    mesh_obj: bpy.types.Object,
    k_joints: dict[str, Vector],
    pm_heads: dict[str, Vector],
) -> None:
    """Piecewise-align Kai's posed arm & leg joints cleanly to parkour_moves pivots."""
    k_sh_x = 0.5 * (abs(k_joints["LeftArm"].x) + abs(k_joints["RightArm"].x))
    k_el_x = 0.5 * (abs(k_joints["LeftForeArm"].x) + abs(k_joints["RightForeArm"].x))
    k_wr_x = 0.5 * (abs(k_joints["LeftHand"].x) + abs(k_joints["RightHand"].x))
    k_sh_z = 0.5 * (k_joints["LeftArm"].z + k_joints["RightArm"].z)
    k_el_z = 0.5 * (k_joints["LeftForeArm"].z + k_joints["RightForeArm"].z)
    k_wr_z = 0.5 * (k_joints["LeftHand"].z + k_joints["RightHand"].z)
    k_sh_y = 0.5 * (k_joints["LeftArm"].y + k_joints["RightArm"].y)

    t_sh_x = pm_heads["LeftUpperArm"].x
    t_el_x = pm_heads["LeftLowerArm"].x
    t_wr_x = pm_heads["LeftHand"].x
    t_arm_z = pm_heads["LeftUpperArm"].z

    k_hip_z = 0.5 * (k_joints["LeftUpLeg"].z + k_joints["RightUpLeg"].z)
    k_knee_z = 0.5 * (k_joints["LeftLeg"].z + k_joints["RightLeg"].z)
    t_hip_z = pm_heads["LeftUpperLeg"].z
    t_knee_z = pm_heads["LeftLowerLeg"].z

    min_z = min(v.co.z for v in mesh_obj.data.vertices)
    ys = [v.co.y for v in mesh_obj.data.vertices]
    center_y = 0.5 * (min(ys) + max(ys))

    k_hip_local = max(0.2, k_hip_z - min_z)
    k_knee_local = max(0.1, k_knee_z - min_z)

    for v in mesh_obj.data.vertices:
        x = v.co.x
        y = v.co.y - center_y
        z = v.co.z - min_z

        # Lift overhanging front bangs slightly above brow ridge
        if 1.595 < z < 1.665 and y < -0.095 and abs(x) < 0.068:
            tip_w = max(0.0, 1.0 - abs(x) / 0.068)
            z += 0.018 * tip_w
            y -= 0.004 * tip_w

        # Piece-wise vertical fit: sole(0) -> knee(0.51) -> hip(0.95) -> shoulder(1.47); head stays 1:1
        k_sh_local = k_sh_z - min_z
        if z <= k_knee_local:
            z = (z / k_knee_local) * t_knee_z
        elif z <= k_hip_local:
            u = (z - k_knee_local) / max(0.05, k_hip_local - k_knee_local)
            z = t_knee_z + u * (t_hip_z - t_knee_z)
        elif z <= k_sh_local:
            u = (z - k_hip_local) / max(0.1, k_sh_local - k_hip_local)
            z = t_hip_z + u * (t_arm_z - t_hip_z)
        else:
            z = t_arm_z + (z - k_sh_local)

        # Coaxial arm alignment along X and shoulder/elbow/wrist Y/Z axis
        ax = abs(x)
        if v.co.z > 1.24 and ax > k_sh_x * 0.78:
            sgn = 1.0 if x >= 0.0 else -1.0
            blend_arm = _sstep(k_sh_x * 0.78, k_sh_x, ax)
            if ax <= k_sh_x:
                nx = ax * (t_sh_x / max(0.05, k_sh_x))
                arm_cz = k_sh_z - min_z
            elif ax <= k_el_x:
                u = (ax - k_sh_x) / max(0.05, k_el_x - k_sh_x)
                nx = t_sh_x + u * (t_el_x - t_sh_x)
                arm_cz = (k_sh_z - min_z) + u * (k_el_z - k_sh_z)
            elif ax <= k_wr_x:
                u = (ax - k_el_x) / max(0.05, k_wr_x - k_el_x)
                nx = t_el_x + u * (t_wr_x - t_el_x)
                arm_cz = (k_el_z - min_z) + u * (k_wr_z - k_el_z)
            else:
                nx = t_wr_x + (ax - k_wr_x) * 1.02
                arm_cz = k_wr_z - min_z
            x = sgn * (ax * (1.0 - blend_arm) + nx * blend_arm)
            z_off = (v.co.z - min_z) - arm_cz
            z = z * (1.0 - blend_arm) + (t_arm_z + z_off) * blend_arm
            y -= (k_sh_y - center_y) * 0.75 * blend_arm

        v.co = Vector((x, y, z))
    mesh_obj.data.update()


def main() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)

    bpy.ops.import_scene.gltf(filepath=str(PARKOUR_GLB))
    pm_arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    pm_arm.name = "Armature"
    if pm_arm.animation_data:
        pm_arm.animation_data_clear()
    for pb in pm_arm.pose.bones:
        pb.matrix_basis.identity()
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = Vector((1.0, 1.0, 1.0))
    bpy.context.view_layer.update()
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act, do_unlink=True)
    for child in list(pm_arm.children):
        if child.type == "MESH":
            bpy.data.objects.remove(child, do_unlink=True)
    pm_arm.scale = Vector((1.0, 1.0, 1.0))
    bpy.context.view_layer.update()
    pm_heads = {b.name: (pm_arm.matrix_world @ b.head_local).copy() for b in pm_arm.data.bones}

    with bpy.data.libraries.load(str(KAI_REF_BLEND), link=False) as (_df, data_to):
        data_to.objects = ["KaiArmature", "KaiBody"]
    k_arm = bpy.data.objects["KaiArmature"]
    k_mesh = bpy.data.objects["KaiBody"]
    bpy.context.scene.collection.objects.link(k_arm)
    bpy.context.scene.collection.objects.link(k_mesh)
    if k_arm.animation_data:
        k_arm.animation_data_clear()
    for pb in k_arm.pose.bones:
        pb.matrix_basis.identity()
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = Vector((1.0, 1.0, 1.0))
    bpy.context.view_layer.update()

    bpy.context.view_layer.objects.active = k_arm
    bpy.ops.object.mode_set(mode="POSE")
    for p_name, tgt_vec in [
        ("LeftArm", Vector((1.0, 0.0, 0.0))),
        ("LeftForeArm", Vector((1.0, 0.0, 0.0))),
        ("LeftHand", Vector((1.0, 0.0, 0.0))),
        ("RightArm", Vector((-1.0, 0.0, 0.0))),
        ("RightForeArm", Vector((-1.0, 0.0, 0.0))),
        ("RightHand", Vector((-1.0, 0.0, 0.0))),
        ("LeftUpLeg", Vector((0.0, 0.0, -1.0))),
        ("LeftLeg", Vector((0.0, 0.0, -1.0))),
        ("RightUpLeg", Vector((0.0, 0.0, -1.0))),
        ("RightLeg", Vector((0.0, 0.0, -1.0))),
    ]:
        _aim_bone_in_pose(k_arm, p_name, tgt_vec)
    k_joints = {
        pb.name.replace("mixamorig:", ""): (k_arm.matrix_world @ pb.head).copy()
        for pb in k_arm.pose.bones
    }
    bpy.ops.object.mode_set(mode="OBJECT")

    bpy.context.view_layer.objects.active = k_mesh
    bpy.ops.object.select_all(action="DESELECT")
    k_mesh.select_set(True)
    arm_mod = next((m for m in k_mesh.modifiers if m.type == "ARMATURE"), None)
    if arm_mod:
        bpy.ops.object.modifier_apply(modifier=arm_mod.name)
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    _align_kai_joints_to_skeleton(k_mesh, k_joints, pm_heads)
    _merge_and_feather_weights(k_mesh, pm_heads)

    k_mesh.parent = pm_arm
    new_mod = k_mesh.modifiers.new("Armature", "ARMATURE")
    new_mod.object = pm_arm

    bpy.data.objects.remove(k_arm, do_unlink=True)
    for block in (bpy.data.armatures, bpy.data.meshes, bpy.data.actions):
        for item in list(block):
            if item.users == 0:
                block.remove(item)

    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_HERO_BLEND))
    bpy.ops.object.select_all(action="DESELECT")
    pm_arm.select_set(True)
    k_mesh.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT_HERO_GLB),
        export_format="GLB",
        use_selection=True,
        export_skins=True,
        export_all_influences=False,
        export_def_bones=True,
        export_normals=True,
        export_texcoords=True,
        export_materials="EXPORT",
        export_animations=False,
    )
    print("EXPORTED_HERO_GLB=", OUT_HERO_GLB)


if __name__ == "__main__":
    main()
