"""Retargets the 28-clip parkour moveset from parkour_moves_latest.glb onto Kai's 41-bone rig.

Preserves Kai's existing grounded locomotion/stealth/ledge clips (walk, sprint, walk_back,
run_strafe_l/r, turn_left/right, fall, land, crouch_idle/walk, wall_climb, ledge_hang/shimmy/climb)
while upgrading/adding all 28 dynamic moveset clips + runtime aliases in Blender 5.1.2.

Usage:
  blender.exe -b --python Tools\\asset_factory\\retarget_parkour_moves_kai.py
"""
from __future__ import annotations

import math
from pathlib import Path

import bpy
from mathutils import Euler, Matrix, Quaternion, Vector


PROJECT_ROOT = Path(__file__).resolve().parents[2]
BASELINE_BLEND = PROJECT_ROOT / "Models" / "characters" / "versions" / "kai_anim_baseline_v001.blend"
SRC_GLB = PROJECT_ROOT / "Models" / "characters" / "sources" / "parkour_moves_latest.glb"
OUT_VERSION_BLEND = PROJECT_ROOT / "Models" / "characters" / "versions" / "kai_anim_moveset_v002.blend"
OUT_MASTER_BLEND = PROJECT_ROOT / "Models" / "characters" / "kai_animated.blend"
OUT_GLB = PROJECT_ROOT / "EchoBoundGame" / "entities" / "player" / "kai_refined.glb"

TARGET_FPS = 60.0

# Source action name -> (target Kai clip name, cyclic, ground_clamp)
CLIP_MAP: dict[str, tuple[str, bool, bool]] = {
    "idle_loop": ("idle", True, True),
    "run_loop": ("run", True, True),
    "run_back_loop": ("run_back", True, True),
    "strafe_left_loop": ("strafe_left", True, True),
    "strafe_right_loop": ("strafe_right", True, True),
    "antigrav_float_loop": ("antigrav_float", True, False),
    "wall_run_loop": ("wall_run", True, False),
    "wall_run_left_loop": ("wall_run_left", True, False),
    "jump": ("jump", False, False),
    "jump_left": ("jump_left", False, False),
    "antigrav_flip": ("antigrav_flip", False, False),
    "corkscrew": ("corkscrew", False, False),
    "corkscrew_left": ("corkscrew_left", False, False),
    "side_flip_left": ("side_flip_left", False, False),
    "side_flip_right": ("side_flip_right", False, False),
    "back_flip": ("back_flip", False, False),
    "air_dash": ("air_dash", False, False),
    "dash_left": ("dash_left", False, False),
    "dash_right": ("dash_right", False, False),
    "vault": ("vault", False, False),
    "side_vault_left": ("side_vault_left", False, False),
    "side_vault_right": ("side_vault_right", False, False),
    "wall_kick": ("wall_kick", False, False),
    "wall_kick_left": ("wall_kick_left", False, False),
    "slide": ("slide", False, False),
    "slide_left": ("slide_left", False, False),
    "roll_land": ("roll_land", False, False),
    "roll_land_left": ("roll_land_left", False, False),
}

# Backward-compatible runtime aliases expected by existing Player states / QA suite
CLIP_ALIASES: dict[str, str] = {
    "wall_run": "wall_run_right",
    "roll_land": "land_roll",
}

PRESERVED_BASELINE_CLIPS: tuple[str, ...] = (
    "walk",
    "sprint",
    "walk_back",
    "run_strafe_l",
    "run_strafe_r",
    "turn_left",
    "turn_right",
    "fall",
    "land",
    "crouch_idle",
    "crouch_walk",
    "wall_climb",
    "ledge_hang",
    "ledge_shimmy_l",
    "ledge_shimmy_r",
    "ledge_climb",
)

# Parent-to-child hierarchical update order for KaiArmature
KAI_BONE_MAP: list[tuple[str, str]] = [
    ("Hips", "Hips"),
    ("Spine", "Spine"),
    ("Spine1", "Chest"),
    ("Spine2", "Chest"),
    ("Neck", "Neck"),
    ("Head", "Head"),
    ("LeftShoulder", "LeftShoulder"),
    ("LeftArm", "LeftUpperArm"),
    ("LeftForeArm", "LeftLowerArm"),
    ("LeftHand", "LeftHand"),
    ("RightShoulder", "RightShoulder"),
    ("RightArm", "RightUpperArm"),
    ("RightForeArm", "RightLowerArm"),
    ("RightHand", "RightHand"),
    ("LeftUpLeg", "LeftUpperLeg"),
    ("LeftLeg", "LeftLowerLeg"),
    ("LeftFoot", "LeftFoot"),
    ("RightUpLeg", "RightUpperLeg"),
    ("RightLeg", "RightLowerLeg"),
    ("RightFoot", "RightFoot"),
]

ARM_TPOSE_DIRS: dict[str, Vector] = {
    "LeftShoulder": Vector((1.0, 0.0, 0.0)),
    "LeftArm": Vector((1.0, 0.0, 0.0)),
    "LeftForeArm": Vector((1.0, 0.0, 0.0)),
    "LeftHand": Vector((1.0, 0.0, 0.0)),
    "RightShoulder": Vector((-1.0, 0.0, 0.0)),
    "RightArm": Vector((-1.0, 0.0, 0.0)),
    "RightForeArm": Vector((-1.0, 0.0, 0.0)),
    "RightHand": Vector((-1.0, 0.0, 0.0)),
}

FINGER_CURL_BONES: dict[str, float] = {
    "LeftHandThumb1": 18.0,
    "LeftHandThumb2": 24.0,
    "LeftHandThumb3": 18.0,
    "LeftHandIndex1": 28.0,
    "LeftHandIndex2": 38.0,
    "LeftHandIndex3": 26.0,
    "RightHandThumb1": 18.0,
    "RightHandThumb2": 24.0,
    "RightHandThumb3": 18.0,
    "RightHandIndex1": 28.0,
    "RightHandIndex2": 38.0,
    "RightHandIndex3": 26.0,
}


def _clear_pose(arm_obj: bpy.types.Object) -> None:
    if arm_obj.animation_data:
        arm_obj.animation_data.use_nla = False
        arm_obj.animation_data.action = None
    for pb in arm_obj.pose.bones:
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = Vector((1.0, 1.0, 1.0))
    bpy.context.view_layer.update()


def _assign_action(arm_obj: bpy.types.Object, action: bpy.types.Action) -> None:
    arm_obj.animation_data_create()
    arm_obj.animation_data.use_nla = False
    arm_obj.animation_data.action = action
    slots = getattr(action, "slots", None)
    if slots:
        arm_obj.animation_data.action_slot = slots[0]


def _smooth_quats(series: list[Quaternion], cyclic: bool, passes: int = 1) -> list[Quaternion]:
    n = len(series)
    if n < 3:
        return series
    fixed = [series[0].normalized()]
    for i in range(1, n):
        q = series[i].normalized()
        if q.dot(fixed[-1]) < 0.0:
            q = Quaternion((-q.w, -q.x, -q.y, -q.z))
        fixed.append(q)

    cur = fixed
    for _ in range(passes):
        nxt: list[Quaternion] = []
        for i in range(n):
            qp = cur[(i - 1) % n] if cyclic else cur[max(0, i - 1)]
            qn = cur[(i + 1) % n] if cyclic else cur[min(n - 1, i + 1)]
            mid = qp.slerp(qn, 0.5)
            if mid.dot(cur[i]) < 0.0:
                mid = Quaternion((-mid.w, -mid.x, -mid.y, -mid.z))
            nxt.append(cur[i].slerp(mid, 0.22).normalized())
        cur = nxt

    if cyclic and n >= 8:
        q0 = cur[0]
        qn = cur[-1]
        if qn.dot(q0) < 0.0:
            qn = Quaternion((-qn.w, -qn.x, -qn.y, -qn.z))
        blend_len = min(6, n // 4)
        for k in range(blend_len):
            idx = n - 1 - k
            w = 0.5 * (1.0 + math.cos(math.pi * float(k) / float(blend_len)))
            cur[idx] = cur[idx].slerp(q0, w).normalized()
    return cur


def _smooth_vecs(series: list[Vector], cyclic: bool, passes: int = 1) -> list[Vector]:
    n = len(series)
    if n < 3:
        return series
    cur = [v.copy() for v in series]
    for _ in range(passes):
        nxt: list[Vector] = []
        for i in range(n):
            vp = cur[(i - 1) % n] if cyclic else cur[max(0, i - 1)]
            vn = cur[(i + 1) % n] if cyclic else cur[min(n - 1, i + 1)]
            nxt.append(cur[i] * 0.76 + (vp + vn) * 0.12)
        cur = nxt
    if cyclic and n >= 8:
        v0 = cur[0]
        blend_len = min(6, n // 4)
        for k in range(blend_len):
            idx = n - 1 - k
            w = 0.5 * (1.0 + math.cos(math.pi * float(k) / float(blend_len)))
            cur[idx] = cur[idx].lerp(v0, w)
    return cur


def _clamp_grounded_hips(
    kai_arm: bpy.types.Object,
    hips_locs: list[Vector],
    local_rots: dict[str, list[Quaternion]],
    cyclic: bool,
) -> list[Vector]:
    n = len(hips_locs)
    z_offsets: list[float] = []
    for f in range(n):
        kai_arm.pose.bones["Hips"].location = hips_locs[f]
        for bname, rots in local_rots.items():
            pb = kai_arm.pose.bones[bname]
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = rots[f]
        bpy.context.view_layer.update()

        min_z = 999.0
        for fbone in ("LeftToeBase", "RightToeBase", "LeftFoot", "RightFoot"):
            fpb = kai_arm.pose.bones.get(fbone)
            if fpb:
                min_z = min(min_z, float((kai_arm.matrix_world @ fpb.tail).z))
        z_offsets.append(0.025 - min_z)

    if cyclic and n >= 6:
        mean_off = sum(z_offsets) / len(z_offsets)
        # Keep bounce organic while clamping any toe strike deeper than -0.012m above ground
        sm = [max(mean_off * 0.55 + off * 0.45, off - 0.012) for off in z_offsets]
        for _ in range(3):
            sm = [
                max(sm[i] * 0.56 + (sm[(i - 1) % n] + sm[(i + 1) % n]) * 0.22, z_offsets[i] - 0.015)
                for i in range(n)
            ]
        z_offsets = sm

    fixed: list[Vector] = []
    for f in range(n):
        hpb = kai_arm.pose.bones["Hips"]
        hpb.location = hips_locs[f]
        hpb.rotation_mode = "QUATERNION"
        hpb.rotation_quaternion = local_rots["Hips"][f]
        bpy.context.view_layer.update()
        cur_w = kai_arm.matrix_world @ hpb.matrix
        shifted_w = Matrix.Translation(Vector((0.0, 0.0, z_offsets[f]))) @ cur_w
        hpb.matrix = kai_arm.matrix_world.inverted() @ shifted_w
        bpy.context.view_layer.update()
        fixed.append(hpb.location.copy())
    _clear_pose(kai_arm)
    return fixed


def _build_kai_action(
    clip_name: str,
    kai_arm: bpy.types.Object,
    hips_locs: list[Vector],
    local_rots: dict[str, list[Quaternion]],
) -> bpy.types.Action:
    act = bpy.data.actions.new(name=clip_name)
    kai_arm.animation_data_create()
    kai_arm.animation_data.use_nla = False
    kai_arm.animation_data.action = act

    for f in range(len(hips_locs)):
        frame_num = f + 1
        hips_pb = kai_arm.pose.bones["Hips"]
        hips_pb.location = hips_locs[f]
        hips_pb.keyframe_insert(data_path="location", frame=frame_num)
        for bname, rots in local_rots.items():
            pb = kai_arm.pose.bones[bname]
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = rots[f]
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame_num)

    _clear_pose(kai_arm)
    return act


def _retarget_single_clip(
    kai_arm: bpy.types.Object,
    src_arm: bpy.types.Object,
    src_act: bpy.types.Action,
    target_name: str,
    cyclic: bool,
    ground_clamp: bool,
    src_fps: float,
    kai_rest_world: dict[str, Matrix],
    arm_bridge: dict[str, Quaternion],
    finger_quats: dict[str, Quaternion],
    hip_scale: float,
) -> bpy.types.Action:
    _clear_pose(kai_arm)
    _assign_action(src_arm, src_act)

    f0, f1 = src_act.frame_range
    dur_sec = max(0.25, float(f1 - f0) / max(src_fps, 1.0))
    n_frames = max(12, int(round(dur_sec * TARGET_FPS)) + 1)

    q_canon_inv = Matrix.Rotation(math.pi * 0.5, 3, "X").to_quaternion().inverted()
    target_bones = [kb for kb, _ in KAI_BONE_MAP] + list(finger_quats.keys())
    local_rots: dict[str, list[Quaternion]] = {kb: [] for kb in target_bones}
    hips_locs: list[Vector] = []

    bpy.context.view_layer.objects.active = kai_arm
    bpy.ops.object.mode_set(mode="POSE")

    for i in range(n_frames):
        t_frac = float(i) / float(max(1, n_frames - 1))
        src_frame = f0 + t_frac * (f1 - f0)
        bpy.context.scene.frame_set(
            int(math.floor(src_frame)), subframe=src_frame - math.floor(src_frame)
        )
        bpy.context.view_layer.update()

        src_hips_z = (src_arm.matrix_world @ src_arm.pose.bones["Hips"].head).z
        target_hips_z = src_hips_z * hip_scale

        # Cache parent delta for Spine/Chest split distribution cleanly
        spine_q_w: Quaternion | None = None
        for kb, sb in KAI_BONE_MAP:
            src_mat_w = src_arm.matrix_world @ src_arm.pose.bones[sb].matrix
            q_delta = (src_mat_w.to_quaternion().normalized() @ q_canon_inv).normalized()

            # Distribute 65% of Chest rotation into Spine1 and remaining 35% into Spine2
            if kb == "Spine1":
                spine_mat_w = src_arm.matrix_world @ src_arm.pose.bones["Spine"].matrix
                q_spine_delta = (spine_mat_w.to_quaternion().normalized() @ q_canon_inv).normalized()
                q_delta = q_spine_delta.slerp(q_delta, 0.65).normalized()
                spine_q_w = (q_delta @ kai_rest_world[kb].to_quaternion()).normalized()
                q_kai_w = spine_q_w
            elif kb == "Spine2" and spine_q_w is not None:
                q_kai_w = (q_delta @ kai_rest_world[kb].to_quaternion()).normalized()
            else:
                q_bridge = arm_bridge.get(kb, Quaternion((1.0, 0.0, 0.0, 0.0)))
                q_kai_w = (q_delta @ q_bridge @ kai_rest_world[kb].to_quaternion()).normalized()

            kpb = kai_arm.pose.bones[kb]
            kpb.rotation_mode = "QUATERNION"
            if kb == "Hips":
                kpb.matrix = (
                    Matrix.Translation(Vector((0.0, 0.0, target_hips_z))) @ q_kai_w.to_matrix().to_4x4()
                )
                bpy.context.view_layer.update()
                hips_locs.append(kpb.location.copy())
            else:
                cur_head = (kai_arm.matrix_world @ kpb.matrix).translation
                kpb.matrix = Matrix.Translation(cur_head) @ q_kai_w.to_matrix().to_4x4()
                bpy.context.view_layer.update()
            local_rots[kb].append(kpb.rotation_quaternion.copy())

        for fbone, fq in finger_quats.items():
            fpb = kai_arm.pose.bones.get(fbone)
            if fpb:
                fpb.rotation_mode = "QUATERNION"
                fpb.rotation_quaternion = fq
                local_rots[fbone].append(fq.copy())

    bpy.ops.object.mode_set(mode="OBJECT")

    hips_locs = _smooth_vecs(hips_locs, cyclic, 1)
    for kb in local_rots:
        local_rots[kb] = _smooth_quats(local_rots[kb], cyclic, 1)

    if ground_clamp:
        hips_locs = _clamp_grounded_hips(kai_arm, hips_locs, local_rots, cyclic)

    return _build_kai_action(target_name, kai_arm, hips_locs, local_rots)


def main() -> None:
    bpy.ops.wm.open_mainfile(filepath=str(BASELINE_BLEND))
    kai_arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    kai_mesh = next(o for o in bpy.data.objects if o.type == "MESH")
    _clear_pose(kai_arm)
    if kai_arm.animation_data:
        for trk in list(kai_arm.animation_data.nla_tracks):
            kai_arm.animation_data.nla_tracks.remove(trk)

    # Temporarily prefix baseline actions so glTF import never adds .001 suffixes
    base_actions: dict[str, bpy.types.Action] = {}
    for a in list(bpy.data.actions):
        orig_name = a.name
        a.name = f"__base__{orig_name}"
        base_actions[orig_name] = a

    before_acts = set(bpy.data.actions)
    before_objs = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(SRC_GLB))
    src_fps = float(bpy.context.scene.render.fps or 24.0)

    new_objs = [o for o in bpy.data.objects if o not in before_objs]
    src_arm = next(o for o in new_objs if o.type == "ARMATURE")
    new_acts = [a for a in bpy.data.actions if a not in before_acts]

    # Prefix imported glTF actions cleanly so retargeted targets never receive .001 suffixes
    new_act_by_name: dict[str, bpy.types.Action] = {}
    for a in new_acts:
        orig_src = a.name
        a.name = f"__src__{orig_src}"
        new_act_by_name[orig_src] = a

    # Set global scene FPS to 60 before sampling & baking actions
    bpy.context.scene.render.fps = int(TARGET_FPS)
    bpy.context.scene.render.fps_base = 1.0

    kai_rest_world: dict[str, Matrix] = {
        b.name: kai_arm.matrix_world @ b.matrix_local for b in kai_arm.data.bones
    }
    arm_bridge: dict[str, Quaternion] = {}
    for kb, target_vec in ARM_TPOSE_DIRS.items():
        kai_dir = (kai_rest_world[kb].to_3x3() @ Vector((0.0, 1.0, 0.0))).normalized()
        arm_bridge[kb] = kai_dir.rotation_difference(target_vec)

    finger_quats = {
        b: Euler((math.radians(deg), 0.0, 0.0), "XYZ").to_quaternion()
        for b, deg in FINGER_CURL_BONES.items()
    }

    kai_rest_hips_z = (kai_arm.matrix_world @ kai_arm.data.bones["Hips"].head_local).z
    src_rest_hips_z = (src_arm.matrix_world @ src_arm.data.bones["Hips"].head_local).z
    hip_scale = kai_rest_hips_z / max(src_rest_hips_z, 0.25)

    built_actions: dict[str, bpy.types.Action] = {}

    for src_name, (target_name, cyclic, ground_clamp) in CLIP_MAP.items():
        src_act = new_act_by_name.get(src_name)
        if not src_act:
            raise RuntimeError(f"Missing expected clip '{src_name}' inside {SRC_GLB}")
        act = _retarget_single_clip(
            kai_arm,
            src_arm,
            src_act,
            target_name,
            cyclic,
            ground_clamp,
            src_fps,
            kai_rest_world,
            arm_bridge,
            finger_quats,
            hip_scale,
        )
        built_actions[target_name] = act
        f0, f1 = act.frame_range
        print(
            f"RETARGET_OK src={src_name:20s} -> {target_name:18s} "
            f"frames={int(f1 - f0 + 1):3d} dur={(f1 - f0)/TARGET_FPS:.2f}s",
            flush=True,
        )

    for src_clip, alias_name in CLIP_ALIASES.items():
        src_built = built_actions[src_clip]
        alias_act = src_built.copy()
        alias_act.name = alias_name
        built_actions[alias_name] = alias_act

    # Remove temporary imported objects & source glTF actions cleanly
    for obj in new_objs:
        bpy.data.objects.remove(obj, do_unlink=True)
    for item in new_acts:
        if item.name in bpy.data.actions:
            bpy.data.actions.remove(item)
    for item in list(bpy.data.meshes):
        if item.users == 0:
            bpy.data.meshes.remove(item)
    for item in list(bpy.data.armatures):
        if item.users == 0:
            bpy.data.armatures.remove(item)

    # Restore preserved baseline clips & drop replaced/unused baseline actions cleanly
    final_actions: list[bpy.types.Action] = []
    seen_names: set[str] = set()
    for name, act in built_actions.items():
        if name not in seen_names:
            final_actions.append(act)
            seen_names.add(name)
    for name in PRESERVED_BASELINE_CLIPS:
        if name not in seen_names and name in base_actions:
            base_act = base_actions[name]
            base_act.name = name
            final_actions.append(base_act)
            seen_names.add(name)
    for item in list(bpy.data.actions):
        if item.name.startswith("__base__"):
            bpy.data.actions.remove(item)

    _clear_pose(kai_arm)
    kai_arm.animation_data_create()
    for trk in list(kai_arm.animation_data.nla_tracks):
        kai_arm.animation_data.nla_tracks.remove(trk)
    for act in final_actions:
        trk = kai_arm.animation_data.nla_tracks.new()
        trk.name = act.name
        f0, _ = act.frame_range
        strip = trk.strips.new(act.name, int(f0), act)
        strip.name = act.name

    OUT_VERSION_BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_VERSION_BLEND))
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_MASTER_BLEND))
    print(f"SAVED_MOVESET_BLENDS: {OUT_VERSION_BLEND.name} & {OUT_MASTER_BLEND.name} clips={len(final_actions)}")

    bpy.ops.object.select_all(action="DESELECT")
    kai_arm.select_set(True)
    kai_mesh.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT_GLB),
        export_format="GLB",
        use_selection=True,
        export_apply=False,
        export_skins=True,
        export_all_influences=False,
        export_def_bones=True,
        export_normals=True,
        export_texcoords=True,
        export_materials="EXPORT",
        export_animations=True,
        export_nla_strips=True,
        export_animation_mode="NLA_TRACKS",
        export_frame_step=1,
        export_optimize_animation_size=False,
    )
    print(f"EXPORTED_MOVESET_GLB: {OUT_GLB} animations={len(final_actions)}", flush=True)


if __name__ == "__main__":
    main()
