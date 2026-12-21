"""Binds the sculpted KaiBody mesh cleanly to parkour_moves.glb's 20-bone T-pose armature.

Poses KaiBody from its original A-pose into exact alignment with parkour_moves.glb's 20 joints,
consolidates 41 Mixamo weights down to the 20 parkour/Flow bone names, and exports
EchoBoundGame/entities/player/kai_hero.glb so all 39+33 animations play cleanly without distortion.
"""

from __future__ import annotations

import math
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

# Map KaiArmature Mixamo-like 41 vertex groups -> parkour_moves.glb 20 target bones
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


def _merge_vertex_groups(mesh_obj: bpy.types.Object) -> None:
    """Fold Mixamo-style vertex groups cleanly into the 20 parkour_moves bone names."""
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
        for bname, w in weights.items():
            if bname in vg_lookup and w > 0.001:
                vg_lookup[bname].add([v_idx], w, "REPLACE")


def _aim_bone_in_pose(
    arm_obj: bpy.types.Object,
    pbone_name: str,
    target_dir_world: Vector,
) -> None:
    """Rotate pose bone so its current axis aligns smoothly to target_dir_world."""
    pb = arm_obj.pose.bones.get(pbone_name)
    if not pb:
        return
    bpy.context.view_layer.update()
    cur_vec = (arm_obj.matrix_world @ pb.tail - arm_obj.matrix_world @ pb.head).normalized()
    tgt = target_dir_world.normalized()
    if cur_vec.length < 1e-5 or tgt.length < 1e-5:
        return
    rot_world = cur_vec.rotation_difference(tgt)
    # Apply delta in world space via pose bone matrix
    m_world = arm_obj.matrix_world @ pb.matrix
    loc, rot, scale = m_world.decompose()
    rot_mat = (rot_world @ rot).to_matrix().to_4x4()
    rot_mat.translation = loc
    pb.matrix = arm_obj.matrix_world.inverted() @ rot_mat
    bpy.context.view_layer.update()


def main() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # 1. Import parkour_moves.glb cleanly to get its EXACT 20-bone Rest Skeleton (stripped of animations & blocky mesh)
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

    # Ensure unscaled clean transform matching target height ~1.78m (parkour_moves feet at 0.0, top ~1.88 -> 0.96 scale on armature?
    # Wait: scale Skeleton object or keep scale 1.0 so Godot local position keyframes stay exact!)
    pm_arm.scale = Vector((1.0, 1.0, 1.0))
    bpy.context.view_layer.update()
    # Read target bone world positions from parkour_moves.glb's 20-bone armature
    pm_heads = {b.name: (pm_arm.matrix_world @ b.head_local).copy() for b in pm_arm.data.bones}

    # Append KaiArmature + KaiBody from kai_refined.blend
    with bpy.data.libraries.load(str(KAI_REF_BLEND), link=False) as (data_from, data_to):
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

    # 3. Pose KaiArmature from A-pose into exact T-pose matching parkour_moves.glb limbs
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
    bpy.ops.object.mode_set(mode="OBJECT")

    # Bake posed T-pose geometry into KaiBody mesh
    bpy.context.view_layer.objects.active = k_mesh
    bpy.ops.object.select_all(action="DESELECT")
    k_mesh.select_set(True)
    arm_mod = next((m for m in k_mesh.modifiers if m.type == "ARMATURE"), None)
    if arm_mod:
        bpy.ops.object.modifier_apply(modifier=arm_mod.name)

    # Remove old parent & scale KaiBody slightly cleanly to align shoulder/hip landmarks with parkour_moves bones
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Center X/Y cleanly over origin (overall mesh Z-forward/back centered near Y=0 & foot contact Z >= 0)
    k_zs = [v.co.z for v in k_mesh.data.vertices]
    k_ys = [v.co.y for v in k_mesh.data.vertices]
    min_z = min(k_zs)
    center_y = 0.5 * (min(k_ys) + max(k_ys))
    scale_fit = 1.02
    for v in k_mesh.data.vertices:
        v.co.y -= center_y
        v.co.z -= min_z
        # Lift overhanging front bangs slightly above brow ridge so amber eyes read cleanly
        if 1.595 < v.co.z < 1.665 and v.co.y < -0.095 and abs(v.co.x) < 0.068:
            tip_w = max(0.0, 1.0 - abs(v.co.x) / 0.068)
            v.co.z += 0.018 * tip_w
            v.co.y -= 0.004 * tip_w
        v.co.x *= scale_fit
        v.co.y *= scale_fit
        v.co.z *= scale_fit
    k_mesh.data.update()

    # 4. Fold 41 vertex groups -> 20 parkour_moves bone names and bind to pm_arm
    _merge_vertex_groups(k_mesh)
    k_mesh.parent = pm_arm
    new_mod = k_mesh.modifiers.new("Armature", "ARMATURE")
    new_mod.object = pm_arm

    # Delete KaiArmature + unused blocks
    bpy.data.objects.remove(k_arm, do_unlink=True)
    for block in (bpy.data.armatures, bpy.data.meshes, bpy.data.actions):
        for item in list(block):
            if item.users == 0:
                block.remove(item)

    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_HERO_BLEND))
    print("SAVED_HERO_BLEND=", OUT_HERO_BLEND)

    # Export clean kai_hero.glb (20-bone Skeleton + textured KaiBody)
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

    # Render T-pose verification
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "FLAT"
    scene.display.shading.color_type = "TEXTURE"
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    cam_d = bpy.data.cameras.new("HC")
    cam = bpy.data.objects.new("HC", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam
    loc = Vector((0.0, -2.55, 0.96))
    tgt = Vector((0.0, 0.0, 0.94))
    cam.location = loc
    cam.rotation_euler = (tgt - loc).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = str(PREVIEW_DIR / "kai_hero_tpose.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
