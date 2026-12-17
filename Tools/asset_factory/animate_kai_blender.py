"""Retargets, smooths, ground-clamps, and authors Kai's full 25-clip parkour animation suite in Blender 5.1."""

import math
import os
import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

IN_BLEND = r"S:\ECHO BOUND\Models\characters\kai_refined.blend"
OUT_BLEND = r"S:\ECHO BOUND\Models\characters\kai_animated.blend"
OUT_GLB = r"S:\ECHO BOUND\EchoBoundGame\entities\player\kai_refined.glb"
PREVIEW_DIR = (
    r"C:\Users\GOPI GUNDLAPLLI\.gemini\antigravity\brain"
    r"\2bdd3b49-6e40-4f90-ab6c-d04d077d61ca\scratch"
)

FBX_ROOT = r"S:\ECHO BOUND\EchoBoundGame\assets\models"
FPS = 60.0

# Retarget specification (60 FPS crisp water-flow retargeting, light noise-only smoothing):
# (clip_name, rel_fbx, trim_start_sec, trim_end_sec, cyclic, smooth_passes, forward_lean_deg)
MIXAMO_SPECS = [
    ("idle",         r"locomotion_pack\idle.fbx",                 0.00, 5.60, True,  2, 2.0),
    ("walk",         r"Walking.fbx",                              0.00, 1.03, True,  1, 3.0),
    ("run",          r"locomotion_pack\standard run.fbx",         0.00, 0.73, True,  1, 7.0),
    ("sprint",       r"Running.fbx",                              0.00, 0.63, True,  1, 14.0),
    ("walk_back",    r"WalkBack.fbx",                             0.00, 1.48, True,  1, -3.0),
    ("strafe_left",  r"StrafeLeft.fbx",                           0.00, 1.03, True,  1, 2.5),
    ("strafe_right", r"StrafeRight.fbx",                          0.00, 1.03, True,  1, 2.5),
    ("run_strafe_l", r"locomotion_pack\left strafe.fbx",          0.00, 0.67, True,  1, 7.5),
    ("run_strafe_r", r"locomotion_pack\right strafe.fbx",         0.00, 0.67, True,  1, 7.5),
    ("turn_left",    r"locomotion_pack\left turn 90.fbx",         0.00, 0.85, False, 1, 1.5),
    ("turn_right",   r"locomotion_pack\right turn 90.fbx",        0.00, 0.85, False, 1, 1.5),
    ("jump",         r"locomotion_pack\jump.fbx",                 0.48, 1.25, False, 1, 6.0),
    ("fall",         r"Falling.fbx",                              0.00, 0.68, True,  1, 5.0),
    ("land",         r"Landing.fbx",                              0.62, 1.38, False, 1, 8.0),
    ("slide",        r"Sliding.fbx",                              0.24, 0.84, False, 1, -12.0),
    ("wall_run",     r"WallRun.fbx",                              0.00, 0.90, True,  1, 7.0),
]

CORE_BONES = [
    "Hips", "Spine", "Spine1", "Spine2", "Neck", "Head",
    "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
    "LeftHandThumb1", "LeftHandThumb2", "LeftHandThumb3",
    "LeftHandIndex1", "LeftHandIndex2", "LeftHandIndex3",
    "RightShoulder", "RightArm", "RightForeArm", "RightHand",
    "RightHandThumb1", "RightHandThumb2", "RightHandThumb3",
    "RightHandIndex1", "RightHandIndex2", "RightHandIndex3",
    "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase",
    "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase",
]

ARM_BONES = {
    "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
    "RightShoulder", "RightArm", "RightForeArm", "RightHand",
}


def _find_src_bone(src_arm: bpy.types.Object, clean_name: str) -> str | None:
    for b in src_arm.data.bones:
        stripped = b.name.split(":")[-1]
        if stripped == clean_name:
            return b.name
    return None


def _bone_roll_aligned_basis(
    src_world_mat: Matrix, kai_rest_mat: Matrix, src_rest_mat: Matrix, is_tpose_arm: bool
) -> Quaternion:
    """Computes Kai pose world rotation matching Mixamo motion smoothly across A-pose & T-pose rigs."""
    q_src_pose = src_world_mat.to_quaternion().normalized()
    q_src_rest = src_rest_mat.to_quaternion().normalized()
    q_kai_rest = kai_rest_mat.to_quaternion().normalized()

    if not is_tpose_arm:
        q_delta = q_src_pose @ q_src_rest.inverted()
        return (q_delta @ q_kai_rest).normalized()

    # Smooth virtual A-pose bridge for T-pose Mixamo sources:
    # Re-align source bone rest Y-axis onto Kai's A-pose bone axis first (smooth, singularity-free!),
    # then compute animated delta relative to the bridged rest orientation.
    src_rest_y = (src_rest_mat.to_3x3() @ Vector((0.0, 1.0, 0.0))).normalized()
    kai_rest_y = (kai_rest_mat.to_3x3() @ Vector((0.0, 1.0, 0.0))).normalized()
    q_bridge = src_rest_y.rotation_difference(kai_rest_y)
    q_virtual_rest = (q_bridge @ q_src_rest).normalized()
    q_delta = q_src_pose @ q_virtual_rest.inverted()
    return (q_delta @ q_kai_rest).normalized()


def _smooth_quat_series(series: list[Quaternion], cyclic: bool, passes: int) -> list[Quaternion]:
    n = len(series)
    if n < 3:
        return series
    # Step 1: enforce shortest-path quaternion continuity (no 360-deg antipodal flips)
    fixed = [series[0].normalized()]
    for i in range(1, n):
        q = series[i].normalized()
        if q.dot(fixed[-1]) < 0.0:
            q = Quaternion((-q.w, -q.x, -q.y, -q.z))
        fixed.append(q)

    # Step 2: Light noise-preserving SLERP [0.14, 0.72, 0.14] (keeps snappy impulse at 60 FPS!)
    cur = fixed
    for _ in range(passes):
        nxt: list[Quaternion] = []
        for i in range(n):
            if cyclic:
                qp = cur[(i - 1) % n]
                qn = cur[(i + 1) % n]
            else:
                qp = cur[max(0, i - 1)]
                qn = cur[min(n - 1, i + 1)]
            mid = qp.slerp(qn, 0.5)
            if mid.dot(cur[i]) < 0.0:
                mid = Quaternion((-mid.w, -mid.x, -mid.y, -mid.z))
            nxt.append(cur[i].slerp(mid, 0.28).normalized())
        cur = nxt

    # Step 3: Exact cyclic seam closure scaled cleanly for 60 FPS so loop seam is invisible (<0.2 deg)
    if cyclic and n >= 8:
        q0 = cur[0]
        qn = cur[-1]
        if qn.dot(q0) < 0.0:
            qn = Quaternion((-qn.w, -qn.x, -qn.y, -qn.z))
        blend_len = min(8, n // 4)
        for k in range(blend_len):
            idx = n - 1 - k
            w = 0.5 * (1.0 + math.cos(math.pi * float(k) / float(blend_len)))
            cur[idx] = cur[idx].slerp(q0, w).normalized()
    return cur


def _smooth_vec_series(series: list[Vector], cyclic: bool, passes: int) -> list[Vector]:
    n = len(series)
    if n < 3:
        return series
    cur = [v.copy() for v in series]
    for _ in range(passes):
        nxt: list[Vector] = []
        for i in range(n):
            vp = cur[(i - 1) % n] if cyclic else cur[max(0, i - 1)]
            vn = cur[(i + 1) % n] if cyclic else cur[min(n - 1, i + 1)]
            nxt.append(cur[i] * 0.72 + (vp + vn) * 0.14)
        cur = nxt
    if cyclic and n >= 8:
        v0 = cur[0]
        blend_len = min(8, n // 4)
        for k in range(blend_len):
            idx = n - 1 - k
            w = 0.5 * (1.0 + math.cos(math.pi * float(k) / float(blend_len)))
            cur[idx] = cur[idx].lerp(v0, w)
    return cur


def _clear_kai_pose(kai_arm: bpy.types.Object) -> None:
    if kai_arm.animation_data:
        kai_arm.animation_data.action = None
    for pb in kai_arm.pose.bones:
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = Vector((1.0, 1.0, 1.0))
    bpy.context.view_layer.update()


def _retarget_mixamo_clip(
    kai_arm: bpy.types.Object,
    clip_name: str,
    fbx_path: str,
    t_start: float,
    t_end: float,
    cyclic: bool,
    smooth_passes: int,
    forward_lean_deg: float,
) -> tuple[bpy.types.Action, float]:
    _clear_kai_pose(kai_arm)

    before_objs = set(bpy.data.objects)
    before_acts = set(bpy.data.actions)
    before_arms = set(bpy.data.armatures)
    before_meshes = set(bpy.data.meshes)
    bpy.ops.import_scene.fbx(filepath=fbx_path)

    new_objs = [o for o in bpy.data.objects if o not in before_objs]
    src_arm = next(o for o in new_objs if o.type == "ARMATURE")
    src_act = src_arm.animation_data.action if src_arm.animation_data else None
    src_fps = bpy.context.scene.render.fps or 30.0
    if src_fps <= 0.0:
        src_fps = 30.0

    # Gather rest world transforms cleanly (temporarily clear src action)
    if src_arm.animation_data:
        src_arm.animation_data.action = None
    for pb in src_arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()

    bone_map: dict[str, str] = {}
    for bname in CORE_BONES:
        s_name = _find_src_bone(src_arm, bname)
        if s_name:
            bone_map[bname] = s_name

    src_hips_name = bone_map["Hips"]
    src_rest_hips_z = (src_arm.matrix_world @ src_arm.data.bones[src_hips_name].head_local).z
    kai_rest_hips_z = (kai_arm.matrix_world @ kai_arm.data.bones["Hips"].head_local).z
    larm_b = src_arm.data.bones[bone_map["LeftArm"]]
    larm_dir = (
        (src_arm.matrix_world @ larm_b.tail_local) - (src_arm.matrix_world @ larm_b.head_local)
    ).normalized()
    is_tpose = abs(larm_dir.z) <= 0.35

    src_rest_world: dict[str, Matrix] = {}
    kai_rest_world: dict[str, Matrix] = {}
    for bname, sname in bone_map.items():
        src_rest_world[bname] = src_arm.matrix_world @ src_arm.data.bones[sname].matrix_local
        kai_rest_world[bname] = kai_arm.matrix_world @ kai_arm.data.bones[bname].matrix_local

    # Reattach action and sample frames uniformly at FPS
    if src_arm.animation_data:
        src_arm.animation_data.action = src_act
    f0_clip, f1_clip = src_act.frame_range if src_act else (1.0, 30.0)
    max_dur = max(0.2, (f1_clip - f0_clip) / src_fps)
    eff_end = min(t_end if t_end > 0.0 else max_dur, max_dur)
    eff_start = clamp_f(t_start, 0.0, max(0.0, eff_end - 0.1))
    dur = max(0.15, eff_end - eff_start)
    num_frames = max(6, int(round(dur * FPS)) + 1)

    # Pass 1: Measure posed hips frame 0..end for accurate hip-scale and stride velocity
    bpy.context.scene.frame_set(int(round(f0_clip + eff_start * src_fps)))
    bpy.context.view_layer.update()
    src_hp_start = src_arm.matrix_world @ src_arm.pose.bones[src_hips_name].head
    bpy.context.scene.frame_set(int(round(f0_clip + eff_end * src_fps)))
    bpy.context.view_layer.update()
    src_hp_end = src_arm.matrix_world @ src_arm.pose.bones[src_hips_name].head

    # Determine height scale so standing Mixamo hip pose sits at ~1.02m on 1.78m Kai
    # Check standing frame hip height vs Kai's Hips rest (~1.016m)
    hip_scale = 1.016 / max(src_hp_start.z, 0.25) if clip_name != "land" else 1.78 / 1.0001
    # Cap reasonable Mixamo->Kai scale around 1.75..1.95
    if hip_scale < 1.3 or hip_scale > 2.3:
        hip_scale = 1.78

    horiz_travel = Vector((src_hp_end.x - src_hp_start.x, src_hp_end.y - src_hp_start.y, 0.0)).length
    natural_speed = (horiz_travel * hip_scale) / dur

    # Sample local bone rotations & hip delta across all frames cleanly using hierarchy order
    local_rots: dict[str, list[Quaternion]] = {b: [] for b in CORE_BONES if b in bone_map}
    hips_locs: list[Vector] = []

    bpy.context.view_layer.objects.active = kai_arm
    bpy.ops.object.mode_set(mode="POSE")

    for i in range(num_frames):
        t_frac = float(i) / float(max(1, num_frames - 1))
        src_frame = f0_clip + (eff_start + t_frac * dur) * src_fps
        bpy.context.scene.frame_set(int(round(src_frame)), subframe=src_frame - math.floor(src_frame))
        bpy.context.view_layer.update()

        src_hp = src_arm.matrix_world @ src_arm.pose.bones[src_hips_name].head
        hips_z_world = src_hp.z * hip_scale
        hips_loc_z = hips_z_world - kai_rest_hips_z
        # Convert Hips world target offset into Hips local translation along Hips.matrix_basis
        hips_pb = kai_arm.pose.bones["Hips"]
        hips_pb.rotation_mode = "QUATERNION"

        for bname in CORE_BONES:
            if bname not in bone_map:
                continue
            sname = bone_map[bname]
            src_mat_w = src_arm.matrix_world @ src_arm.pose.bones[sname].matrix
            use_tpose = is_tpose and (bname in ARM_BONES)
            q_w = _bone_roll_aligned_basis(
                src_mat_w, kai_rest_world[bname], src_rest_world[bname], use_tpose
            )
            # Apply optional crisp forward torso lean on sprint/run/jump + fluid courier idle poise
            if bname == "Spine1" and (abs(forward_lean_deg) > 0.1 or clip_name == "idle"):
                breath = 1.6 * math.sin(t_frac * math.tau * 2.0) if clip_name == "idle" else 0.0
                yaw_poise = 4.5 + 1.8 * math.sin(t_frac * math.tau) if clip_name == "idle" else 0.0
                lean_q = Euler(
                    (math.radians(-forward_lean_deg - breath), 0.0, math.radians(yaw_poise))
                ).to_quaternion()
                q_w = (lean_q @ q_w).normalized()
            elif bname == "Hips" and clip_name == "idle":
                sway_roll = 1.4 * math.sin(t_frac * math.tau)
                q_w = (Euler((0.0, math.radians(sway_roll), math.radians(-3.0))).to_quaternion() @ q_w).normalized()
            elif bname == "Head" and clip_name == "idle":
                gaze_sweep = 2.8 * math.sin(t_frac * math.tau + 0.6)
                q_w = (Euler((math.radians(1.5), 0.0, math.radians(gaze_sweep))).to_quaternion() @ q_w).normalized()

            kpb = kai_arm.pose.bones[bname]
            kpb.rotation_mode = "QUATERNION"
            if bname == "Hips":
                # Keep Hips at X=0, Y=0 horizontally, Z grounded cleanly
                kpb.matrix = Matrix.Translation(Vector((0.0, 0.0, hips_z_world))) @ q_w.to_matrix().to_4x4()
                bpy.context.view_layer.update()
                hips_locs.append(kpb.location.copy())
            else:
                # Set world rotation keeping parent head pivot anchored cleanly
                cur_head = (kai_arm.matrix_world @ kpb.matrix).translation
                kpb.matrix = Matrix.Translation(cur_head) @ q_w.to_matrix().to_4x4()
                bpy.context.view_layer.update()
            local_rots[bname].append(kpb.rotation_quaternion.copy())

    bpy.ops.object.mode_set(mode="OBJECT")

    # Apply zero-shiver smoothing + cyclic seam closure
    hips_locs = _smooth_vec_series(hips_locs, cyclic, smooth_passes)
    for bname in local_rots:
        local_rots[bname] = _smooth_quat_series(local_rots[bname], cyclic, smooth_passes)

    # Remove temporary imported FBX scene objects/actions
    for o in new_objs:
        bpy.data.objects.remove(o, do_unlink=True)
    for item in list(bpy.data.actions):
        if item not in before_acts:
            bpy.data.actions.remove(item)
    for item in list(bpy.data.armatures):
        if item not in before_arms:
            bpy.data.armatures.remove(item)
    for item in list(bpy.data.meshes):
        if item not in before_meshes:
            bpy.data.meshes.remove(item)

    # Floor-contact clamp on grounded locomotion/idle/land clips so soles never float or sink
    if clip_name in ("idle", "walk", "run", "sprint", "walk_back", "strafe_left", "strafe_right", "run_strafe_l", "run_strafe_r", "land", "turn_left", "turn_right"):
        hips_locs = _ground_clamp_hips(kai_arm, hips_locs, local_rots, num_frames, cyclic)

    act = _build_action_from_samples(clip_name, kai_arm, hips_locs, local_rots, num_frames)
    return act, natural_speed


def _ground_clamp_hips(
    kai_arm: bpy.types.Object,
    hips_locs: list[Vector],
    local_rots: dict[str, list[Quaternion]],
    num_frames: int,
    cyclic: bool,
) -> list[Vector]:
    """Adjusts Hips height smoothly per frame so stance toes rest near Z = 0.015m above floor."""
    z_adjusts: list[float] = []
    bpy.context.view_layer.objects.active = kai_arm
    for f in range(num_frames):
        kai_arm.pose.bones["Hips"].location = hips_locs[f]
        for bname, rots in local_rots.items():
            pb = kai_arm.pose.bones[bname]
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = rots[f]
        bpy.context.view_layer.update()

        lowest_z = 999.0
        for foot_bone in ("LeftToeBase", "RightToeBase", "LeftFoot", "RightFoot"):
            pb = kai_arm.pose.bones.get(foot_bone)
            if pb:
                lowest_z = min(lowest_z, (kai_arm.matrix_world @ pb.tail).z)
        # Allow minor ~2.5cm shoe sole cushion below ToeBase bone head
        target_min_bone_z = 0.025
        z_adjusts.append(target_min_bone_z - lowest_z)

    # Smooth hip Z offset cleanly so foot height shifts never jitter
    if cyclic:
        mean_adj = sum(z_adjusts) / len(z_adjusts)
        # Blend gentle median floor offset (~75%) + smooth per-frame clamp (25%)
        sm_adj = [mean_adj * 0.75 + adj * 0.25 for adj in z_adjusts]
        for _ in range(3):
            sm_adj = [
                sm_adj[i] * 0.56 + (sm_adj[(i - 1) % num_frames] + sm_adj[(i + 1) % num_frames]) * 0.22
                for i in range(num_frames)
            ]
        z_adjusts = sm_adj

    out_locs = []
    for f in range(num_frames):
        v = hips_locs[f].copy()
        v.y += z_adjusts[f]  # Note: in Hips local bone axes (+Y is world UP!), verify via pose matrix!
        out_locs.append(v)

    # Verify whether Hips local +Y or +Z shifts world Z cleanly; safer: apply world Z offset via pose matrix
    fixed_locs: list[Vector] = []
    for f in range(num_frames):
        kai_arm.pose.bones["Hips"].location = hips_locs[f]
        kai_arm.pose.bones["Hips"].rotation_quaternion = local_rots["Hips"][f]
        bpy.context.view_layer.update()
        cur_w = kai_arm.matrix_world @ kai_arm.pose.bones["Hips"].matrix
        shifted_w = Matrix.Translation(Vector((0.0, 0.0, z_adjusts[f]))) @ cur_w
        kai_arm.pose.bones["Hips"].matrix = kai_arm.matrix_world.inverted() @ shifted_w
        bpy.context.view_layer.update()
        fixed_locs.append(kai_arm.pose.bones["Hips"].location.copy())

    _clear_kai_pose(kai_arm)
    return fixed_locs


def _build_action_from_samples(
    name: str,
    kai_arm: bpy.types.Object,
    hips_locs: list[Vector],
    local_rots: dict[str, list[Quaternion]],
    num_frames: int,
) -> bpy.types.Action:
    act = bpy.data.actions.new(name=name)
    if not kai_arm.animation_data:
        kai_arm.animation_data_create()
    kai_arm.animation_data.action = act

    for f in range(num_frames):
        frame_num = f + 1
        hips_pb = kai_arm.pose.bones["Hips"]
        hips_pb.location = hips_locs[f]
        hips_pb.keyframe_insert(data_path="location", frame=frame_num)
        for bname, rots in local_rots.items():
            pb = kai_arm.pose.bones[bname]
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = rots[f]
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame_num)

    _clear_kai_pose(kai_arm)
    return act


def _make_mirrored_wall_run_pair(
    kai_arm: bpy.types.Object, base_action: bpy.types.Action
) -> tuple[bpy.types.Action, bpy.types.Action]:
    """Builds clean wall_run_right (lean left -Y away from right wall) and wall_run_left (mirrored)."""
    acts = []
    for clip_name, bank_sign in (("wall_run_right", 1.0), ("wall_run_left", -1.0)):
        act = base_action.copy()
        act.name = clip_name
        kai_arm.animation_data_create()
        kai_arm.animation_data.action = act
        f0, f1 = act.frame_range
        n_frames = int(round(f1 - f0)) + 1

        # Sample, mirror left<->right if bank_sign < 0, and add crisp parkour wall bank rotation
        hips_locs: list[Vector] = []
        rots_map: dict[str, list[Quaternion]] = {b: [] for b in CORE_BONES}
        for i in range(n_frames):
            bpy.context.scene.frame_set(int(f0) + i)
            bpy.context.view_layer.update()
            hp_w = kai_arm.matrix_world @ kai_arm.pose.bones["Hips"].matrix
            if bank_sign < 0.0:
                # Mirror hips translation & world orientation across world X=0 plane
                m = Matrix.Scale(-1.0, 4, Vector((1.0, 0.0, 0.0)))
                hp_m = m @ hp_w @ m
                hp_m.col[3].xyz = Vector((0.0, 0.0, hp_w.translation.z))
            else:
                hp_m = hp_w.copy()
                hp_m.col[3].xyz = Vector((0.0, 0.0, hp_w.translation.z))

            # Subtle ~16 deg inward parkour lean away from wall
            bank_q = Euler((0.0, math.radians(16.0 * bank_sign), 0.0)).to_quaternion()
            hp_m = Matrix.Translation(hp_m.translation) @ (bank_q.to_matrix().to_4x4() @ hp_m.to_3x3().to_4x4())
            kai_arm.pose.bones["Hips"].matrix = hp_m
            bpy.context.view_layer.update()
            hips_locs.append(kai_arm.pose.bones["Hips"].location.copy())

            for bname in CORE_BONES:
                pb = kai_arm.pose.bones[bname]
                pb.rotation_mode = "QUATERNION"
                rots_map[bname].append(pb.rotation_quaternion.copy())

        bpy.data.actions.remove(act)
        # Swap Left<->Right bone rotation mirror cleanly for wall_run_left
        if bank_sign < 0.0:
            swapped = {b: [] for b in CORE_BONES}
            for f_idx in range(n_frames):
                for bname in CORE_BONES:
                    src_b = bname
                    if bname.startswith("Left"):
                        src_b = "Right" + bname[4:]
                    elif bname.startswith("Right"):
                        src_b = "Left" + bname[5:]
                    q = rots_map[src_b][f_idx] if src_b in rots_map else rots_map[bname][f_idx]
                    # Reflect local quaternion across YZ symmetry plane (negate Y/Z components on center/limbs)
                    q_mir = Quaternion((q.w, q.x, -q.y, -q.z)).normalized()
                    swapped[bname].append(q_mir)
            rots_map = swapped

        built = _build_action_from_samples(clip_name, kai_arm, hips_locs, rots_map, n_frames)
        acts.append(built)
    return acts[0], acts[1]


def _set_world_hips_pose(
    kai_arm: bpy.types.Object, world_z: float, euler_deg: tuple[float, float, float]
) -> None:
    """Positions Hips cleanly at world_z and rotates Kai relative to world axes (+X lean forward, +Z yaw)."""
    pb = kai_arm.pose.bones["Hips"]
    pb.rotation_mode = "QUATERNION"
    rest_hips = kai_arm.matrix_world @ kai_arm.data.bones["Hips"].matrix_local
    rest_rot = rest_hips.to_3x3().to_4x4()
    world_delta = Euler(tuple(math.radians(a) for a in euler_deg), "XYZ").to_matrix().to_4x4()
    pb.matrix = Matrix.Translation(Vector((0.0, 0.0, world_z))) @ world_delta @ rest_rot
    bpy.context.view_layer.update()


def _pose_bone_world(
    kai_arm: bpy.types.Object, bname: str, world_euler_deg: tuple[float, float, float]
) -> None:
    """Rotates bone relative to Kai's upright rest orientation in world space (+X forward bend)."""
    pb = kai_arm.pose.bones.get(bname)
    if not pb:
        return
    pb.rotation_mode = "QUATERNION"
    # Accumulate parent pose delta + new anatomical world delta onto bone rest orientation
    rest_b = kai_arm.matrix_world @ kai_arm.data.bones[bname].matrix_local
    parent_delta = Matrix.Identity(4)
    if pb.parent:
        p_rest = kai_arm.matrix_world @ kai_arm.data.bones[pb.parent.name].matrix_local
        p_cur = kai_arm.matrix_world @ pb.parent.matrix
        parent_delta = (p_cur @ p_rest.inverted()).to_3x3().to_4x4()

    local_delta = Euler(tuple(math.radians(a) for a in world_euler_deg), "XYZ").to_matrix().to_4x4()
    cur_head = (kai_arm.matrix_world @ pb.matrix).translation
    target_rot = parent_delta @ local_delta @ rest_b.to_3x3().to_4x4()
    pb.matrix = Matrix.Translation(cur_head) @ target_rot
    bpy.context.view_layer.update()


def _author_procedural_parkour_actions(kai_arm: bpy.types.Object) -> list[bpy.types.Action]:
    """Authors all custom missing parkour animations natively on KaiArmature using world-space math.
    Convention (Kai facing -Y, Up +Z, Left +X):
      - Rotate around World +X:
        * Spine/Head +deg -> lean FORWARD (-Y)
        * Legs (pointing -Z) -deg -> swing thigh FORWARD (-Y); +deg -> bend knee heel BACK (+Y)
        * Arms (hanging -Z) -deg -> raise arm FORWARD/UP overhead; +deg -> swing arm BACK
      - Rotate around World +Y:
        * Spine +deg -> tilt right / -deg -> tilt left
        * LeftArm -deg -> raise laterally outward (+X -> +Z); RightArm +deg -> raise outward (-X -> +Z)
    """
    created: list[bpy.types.Action] = []

    def sample_keyframed(
        clip_name: str, duration: float, cyclic: bool, pose_fn
    ) -> bpy.types.Action:
        n_frames = max(6, int(round(duration * FPS)) + 1)
        hips_locs: list[Vector] = []
        rots_map: dict[str, list[Quaternion]] = {b: [] for b in CORE_BONES}
        for f in range(n_frames):
            t = float(f) / float(max(1, n_frames - 1))
            _clear_kai_pose(kai_arm)
            pose_fn(t)
            bpy.context.view_layer.update()
            hips_locs.append(kai_arm.pose.bones["Hips"].location.copy())
            for bname in CORE_BONES:
                pb = kai_arm.pose.bones[bname]
                pb.rotation_mode = "QUATERNION"
                rots_map[bname].append(pb.rotation_quaternion.copy())
        hips_locs = _smooth_vec_series(hips_locs, cyclic, 1)
        for bname in rots_map:
            rots_map[bname] = _smooth_quat_series(rots_map[bname], cyclic, 1)
        return _build_action_from_samples(clip_name, kai_arm, hips_locs, rots_map, n_frames)

    def _herm(x: float) -> float:
        u = max(0.0, min(1.0, x))
        return u * u * (3.0 - 2.0 * u)

    def _bell(t: float, peak_at: float = 0.45) -> float:
        if t < peak_at:
            return _herm(t / max(0.001, peak_at))
        return _herm((1.0 - t) / max(0.001, 1.0 - peak_at))

    # 1. crouch_idle (agile stealth runner poise with asymmetrical stance & deep calm breath)
    def pose_crouch_idle(t: float) -> None:
        br = math.sin(t * math.tau)
        _set_world_hips_pose(kai_arm, 0.49 + 0.014 * br, (24.0 + 1.5 * br, 2.0 * math.cos(t * math.tau), 6.0))
        _pose_bone_world(kai_arm, "Spine1", (21.0 + 2.0 * br, 0.0, -5.0))
        _pose_bone_world(kai_arm, "Head", (-31.0 - 2.0 * br, 0.0, -2.0))
        _pose_bone_world(kai_arm, "LeftUpLeg", (-88.0, -8.0, 0.0))
        _pose_bone_world(kai_arm, "LeftLeg", (120.0, 0.0, 0.0))
        _pose_bone_world(kai_arm, "LeftFoot", (-30.0, 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightUpLeg", (-70.0, 9.0, 0.0))
        _pose_bone_world(kai_arm, "RightLeg", (106.0, 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightFoot", (-28.0, 0.0, 0.0))
        _pose_bone_world(kai_arm, "LeftArm", (-28.0 + 3.0 * br, -16.0, 0.0))
        _pose_bone_world(kai_arm, "LeftForeArm", (-78.0, 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightArm", (-18.0 - 3.0 * br, 15.0, 0.0))
        _pose_bone_world(kai_arm, "RightForeArm", (-72.0, 0.0, 0.0))

    created.append(sample_keyframed("crouch_idle", 1.60, True, pose_crouch_idle))

    # 2. crouch_walk (fluid prowler stride with shoulder-counter-hip twist & overlapping elbow follow)
    def pose_crouch_walk(t: float) -> None:
        s = math.sin(t * math.tau)
        c = math.cos(t * math.tau)
        sl = math.sin(t * math.tau - 0.35)
        _set_world_hips_pose(kai_arm, 0.485 + 0.024 * abs(c), (25.0, 5.0 * s, 7.0 * s))
        _pose_bone_world(kai_arm, "Spine1", (22.0 + 3.0 * abs(s), -3.0 * s, -8.0 * s))
        _pose_bone_world(kai_arm, "Head", (-33.0, 0.0, 2.0 * s))
        _pose_bone_world(kai_arm, "LeftUpLeg", (-78.0 - 27.0 * s, -6.0, 0.0))
        _pose_bone_world(kai_arm, "LeftLeg", (112.0 + 22.0 * max(0.0, -s), 0.0, 0.0))
        _pose_bone_world(kai_arm, "LeftFoot", (-28.0 + 16.0 * s, 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightUpLeg", (-78.0 + 27.0 * s, 6.0, 0.0))
        _pose_bone_world(kai_arm, "RightLeg", (112.0 + 22.0 * max(0.0, s), 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightFoot", (-28.0 - 16.0 * s, 0.0, 0.0))
        _pose_bone_world(kai_arm, "LeftArm", (-24.0 + 22.0 * sl, -13.0, 0.0))
        _pose_bone_world(kai_arm, "LeftForeArm", (-74.0 - 12.0 * sl, 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightArm", (-24.0 - 22.0 * sl, 13.0, 0.0))
        _pose_bone_world(kai_arm, "RightForeArm", (-74.0 + 12.0 * sl, 0.0, 0.0))

    created.append(sample_keyframed("crouch_walk", 0.84, True, pose_crouch_walk))

    # 3. vault (crisp 3-phase speed-vault: dip-reach -> left-palm plant & hip whip -> sprint leg catch)
    def pose_vault(t: float) -> None:
        arc = _bell(t, 0.44)
        whip = _bell(max(0.0, t - 0.12) / 0.88, 0.48)
        catch = _herm((t - 0.72) / 0.28)
        _set_world_hips_pose(
            kai_arm,
            0.96 + 0.19 * arc - 0.04 * (1.0 - _herm(t / 0.2)),
            (28.0 * arc, -18.0 * whip, -12.0 * whip),
        )
        _pose_bone_world(kai_arm, "Spine1", (20.0 * arc, 6.0 * whip, 12.0 * whip))
        _pose_bone_world(kai_arm, "Head", (-28.0 * arc, 4.0 * whip, 0.0))
        _pose_bone_world(kai_arm, "LeftArm", (-88.0 * arc, -14.0, 0.0))
        _pose_bone_world(kai_arm, "LeftForeArm", (-18.0 * arc, 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightArm", (48.0 * whip - 42.0 * catch, 22.0 * arc, 0.0))
        _pose_bone_world(kai_arm, "RightForeArm", (-70.0 * arc, 0.0, 0.0))
        _pose_bone_world(kai_arm, "LeftUpLeg", (-86.0 * whip - 30.0 * catch, -24.0 * whip, 0.0))
        _pose_bone_world(kai_arm, "LeftLeg", (110.0 * whip + 40.0 * catch, 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightUpLeg", (-72.0 * whip + 25.0 * catch, -16.0 * whip, 0.0))
        _pose_bone_world(kai_arm, "RightLeg", (96.0 * whip - 30.0 * catch, 0.0, 0.0))

    created.append(sample_keyframed("vault", 0.38, False, pose_vault))

    # 4. wall_climb (explosive cyclic vertical scramble with high knee drive & reach overlap)
    def pose_wall_climb(t: float) -> None:
        s = math.sin(t * math.tau)
        so = math.sin(t * math.tau - 0.30)
        _set_world_hips_pose(kai_arm, 0.94 + 0.045 * abs(s), (16.0, 2.0 * s, 6.0 * s))
        _pose_bone_world(kai_arm, "Spine1", (12.0, 0.0, -7.0 * s))
        _pose_bone_world(kai_arm, "Head", (-24.0, 0.0, 0.0))
        _pose_bone_world(kai_arm, "LeftArm", (-96.0 - 44.0 * s, -9.0, 0.0))
        _pose_bone_world(kai_arm, "LeftForeArm", (-52.0 - 28.0 * so, 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightArm", (-96.0 + 44.0 * s, 9.0, 0.0))
        _pose_bone_world(kai_arm, "RightForeArm", (-52.0 + 28.0 * so, 0.0, 0.0))
        _pose_bone_world(kai_arm, "LeftUpLeg", (-56.0 + 40.0 * s, -6.0, 0.0))
        _pose_bone_world(kai_arm, "LeftLeg", (68.0 + 40.0 * max(0.0, -s), 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightUpLeg", (-56.0 - 40.0 * s, 6.0, 0.0))
        _pose_bone_world(kai_arm, "RightLeg", (68.0 + 40.0 * max(0.0, s), 0.0, 0.0))

    created.append(sample_keyframed("wall_climb", 0.52, True, pose_wall_climb))

    # 5. ledge_hang (relaxed weighted breathe sway + athletic asymmetric knee poise)
    def pose_ledge_hang(t: float) -> None:
        sway = math.sin(t * math.tau)
        lag = math.sin(t * math.tau - 0.5)
        _set_world_hips_pose(kai_arm, 0.96 + 0.018 * sway, (-5.0 + 1.5 * lag, 2.5 * sway, 0.0))
        _pose_bone_world(kai_arm, "Spine1", (-6.0 + 1.2 * sway, 0.0, 0.0))
        _pose_bone_world(kai_arm, "Head", (-20.0, 0.0, 2.0 * sway))
        _pose_bone_world(kai_arm, "LeftArm", (-138.0, 14.0, 0.0))
        _pose_bone_world(kai_arm, "LeftForeArm", (-24.0, 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightArm", (-138.0, -14.0, 0.0))
        _pose_bone_world(kai_arm, "RightForeArm", (-24.0, 0.0, 0.0))
        _pose_bone_world(kai_arm, "LeftUpLeg", (-18.0 + 3.0 * lag, -4.0, 0.0))
        _pose_bone_world(kai_arm, "LeftLeg", (32.0 + 4.0 * lag, 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightUpLeg", (-8.0 - 2.0 * lag, 4.0, 0.0))
        _pose_bone_world(kai_arm, "RightLeg", (18.0 + 2.0 * lag, 0.0, 0.0))

    created.append(sample_keyframed("ledge_hang", 1.60, True, pose_ledge_hang))

    # 6. ledge_shimmy_l & ledge_shimmy_r
    for cname, dir_sign in (("ledge_shimmy_l", -1.0), ("ledge_shimmy_r", 1.0)):
        def pose_shimmy(t: float, ds: float = dir_sign) -> None:
            s = math.sin(t * math.tau)
            lag = math.sin(t * math.tau - 0.35)
            _set_world_hips_pose(kai_arm, 0.96 + 0.024 * abs(s), (-6.0, 7.0 * s * ds, 0.0))
            _pose_bone_world(kai_arm, "Spine1", (-4.0, 0.0, -6.0 * s * ds))
            _pose_bone_world(kai_arm, "Head", (-18.0, 0.0, 9.0 * ds))
            _pose_bone_world(kai_arm, "LeftArm", (-132.0 + 20.0 * s, 14.0 - 14.0 * s * ds, 0.0))
            _pose_bone_world(kai_arm, "LeftForeArm", (-26.0 - 22.0 * max(0.0, s), 0.0, 0.0))
            _pose_bone_world(kai_arm, "RightArm", (-132.0 - 20.0 * s, -14.0 - 14.0 * s * ds, 0.0))
            _pose_bone_world(kai_arm, "RightForeArm", (-26.0 - 22.0 * max(0.0, -s), 0.0, 0.0))
            _pose_bone_world(kai_arm, "LeftUpLeg", (-20.0, -5.0 - 9.0 * lag, 0.0))
            _pose_bone_world(kai_arm, "LeftLeg", (28.0 + 8.0 * max(0.0, lag), 0.0, 0.0))
            _pose_bone_world(kai_arm, "RightUpLeg", (-20.0, 5.0 + 9.0 * lag, 0.0))
            _pose_bone_world(kai_arm, "RightLeg", (28.0 + 8.0 * max(0.0, -lag), 0.0, 0.0))

        created.append(sample_keyframed(cname, 0.60, True, pose_shimmy))

    # 7. ledge_climb (explosive Hermite pull-up -> chest press -> athletic leg catch, 0.34s)
    def pose_ledge_climb(t: float) -> None:
        pull = _herm(t / 0.48)
        press = _herm((t - 0.44) / 0.56)
        _set_world_hips_pose(
            kai_arm,
            0.85 - 0.08 * pull + 0.23 * press,
            (20.0 * pull * (1.0 - press) + 8.0 * press, 0.0, 0.0),
        )
        _pose_bone_world(kai_arm, "Spine1", (16.0 * pull * (1.0 - press), 0.0, 0.0))
        _pose_bone_world(kai_arm, "LeftArm", (-135.0 + 86.0 * pull + 44.0 * press, 14.0, 0.0))
        _pose_bone_world(kai_arm, "LeftForeArm", (-25.0 - 65.0 * pull + 70.0 * press, 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightArm", (-135.0 + 86.0 * pull + 44.0 * press, -14.0, 0.0))
        _pose_bone_world(kai_arm, "RightForeArm", (-25.0 - 65.0 * pull + 70.0 * press, 0.0, 0.0))
        _pose_bone_world(kai_arm, "LeftUpLeg", (-62.0 * pull + 40.0 * press, -8.0 * (1.0 - press), 0.0))
        _pose_bone_world(kai_arm, "LeftLeg", (94.0 * pull - 70.0 * press, 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightUpLeg", (-25.0 * pull * (1.0 - press), 5.0 * (1.0 - press), 0.0))

    created.append(sample_keyframed("ledge_climb", 0.34, False, pose_ledge_climb))

    # 8. land_roll (tucked diagonal 360 parkour shoulder roll -> fast uncurl into stride, 0.52s)
    def pose_land_roll(t: float) -> None:
        roll_u = _herm(t)
        roll_deg = 360.0 * roll_u
        tuck = _bell(t, 0.45)
        _set_world_hips_pose(kai_arm, 0.92 - 0.46 * tuck, (roll_deg, 18.0 * tuck, 8.0 * tuck))
        _pose_bone_world(kai_arm, "Spine1", (32.0 * tuck, 0.0, -8.0 * tuck))
        _pose_bone_world(kai_arm, "Head", (26.0 * tuck, 0.0, 0.0))
        _pose_bone_world(kai_arm, "LeftUpLeg", (-94.0 * tuck, -6.0, 0.0))
        _pose_bone_world(kai_arm, "LeftLeg", (122.0 * tuck, 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightUpLeg", (-94.0 * tuck, 6.0, 0.0))
        _pose_bone_world(kai_arm, "RightLeg", (122.0 * tuck, 0.0, 0.0))
        _pose_bone_world(kai_arm, "LeftArm", (-58.0 * tuck, -14.0, 0.0))
        _pose_bone_world(kai_arm, "LeftForeArm", (-90.0 * tuck, 0.0, 0.0))
        _pose_bone_world(kai_arm, "RightArm", (-58.0 * tuck, 14.0, 0.0))
        _pose_bone_world(kai_arm, "RightForeArm", (-90.0 * tuck, 0.0, 0.0))

    created.append(sample_keyframed("land_roll", 0.52, False, pose_land_roll))
    _clear_kai_pose(kai_arm)
    return created


def clamp_f(v: float, lo: float, hi: float) -> float:
    return max(lo, min(hi, v))


def _render_anim_sheet(kai_arm: bpy.types.Object) -> None:
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "TEXTURE"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 640

    cam_d = bpy.data.cameras.new("AnimCam")
    cam = bpy.data.objects.new("AnimCam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam

    samples = [
        ("anim_idle.png", "idle", 0.3, Vector((0.6, -2.3, 1.05))),
        ("anim_sprint.png", "sprint", 0.45, Vector((1.6, -1.8, 1.05))),
        ("anim_slide.png", "slide", 0.5, Vector((2.1, -1.9, 0.65))),
        ("anim_vault.png", "vault", 0.5, Vector((1.8, -1.9, 1.10))),
        ("anim_ledge_hang.png", "ledge_hang", 0.4, Vector((1.2, -2.2, 1.15))),
        ("anim_crouch_walk.png", "crouch_walk", 0.35, Vector((1.5, -1.9, 0.90))),
        ("anim_wall_climb.png", "wall_climb", 0.35, Vector((1.6, -1.8, 1.05))),
    ]
    kai_arm.animation_data_create()
    for fname, clip, frac, loc in samples:
        act = bpy.data.actions.get(clip)
        if not act:
            continue
        kai_arm.animation_data.action = act
        f0, f1 = act.frame_range
        f = f0 + (f1 - f0) * frac
        scene.frame_set(int(round(f)))
        bpy.context.view_layer.update()
        cam.location = loc
        cam.rotation_euler = (Vector((0.0, 0.0, 0.88)) - loc).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(PREVIEW_DIR, fname)
        bpy.ops.render.render(write_still=True)

    _clear_kai_pose(kai_arm)
    bpy.data.objects.remove(cam, do_unlink=True)
    bpy.data.cameras.remove(cam_d)


def main() -> None:
    bpy.ops.wm.open_mainfile(filepath=IN_BLEND)
    bpy.context.scene.render.fps = int(FPS)
    bpy.context.scene.render.fps_base = 1.0
    kai_arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    kai_mesh = next(o for o in bpy.data.objects if o.type == "MESH")
    _clear_kai_pose(kai_arm)

    all_actions: list[bpy.types.Action] = []
    speed_report: dict[str, float] = {}

    for clip_name, rel_fbx, t_s, t_e, cyclic, sm_passes, lean_deg in MIXAMO_SPECS:
        fbx_p = os.path.join(FBX_ROOT, rel_fbx)
        if not os.path.exists(fbx_p):
            print(f"WARN: Missing FBX {fbx_p}", flush=True)
            continue
        act, nat_spd = _retarget_mixamo_clip(
            kai_arm, clip_name, fbx_p, t_s, t_e, cyclic, sm_passes, lean_deg
        )
        # Ensure scene FPS stays 30 across sub-imports so glTF exports exact real-time durations!
        bpy.context.scene.render.fps = int(FPS)
        bpy.context.scene.render.fps_base = 1.0
        all_actions.append(act)
        speed_report[clip_name] = nat_spd
        f0, f1 = act.frame_range
        print(
            f"BAKED_CLIP={clip_name:14s} frames={int(f1 - f0 + 1):3d} "
            f"dur={(f1 - f0)/FPS:.2f}s nat_speed={nat_spd:.2f}m/s cyclic={cyclic}",
            flush=True,
        )

    wall_run_base = bpy.data.actions.get("wall_run")
    if wall_run_base:
        wr_r, wr_l = _make_mirrored_wall_run_pair(kai_arm, wall_run_base)
        all_actions.extend([wr_r, wr_l])

    proc_acts = _author_procedural_parkour_actions(kai_arm)
    all_actions.extend(proc_acts)

    # Render pose check BEFORE pushing NLA strips so direct action playback works cleanly
    _render_anim_sheet(kai_arm)

    # Push every action onto NLA tracks on KaiArmature so glTF exports all 25 named animations cleanly
    _clear_kai_pose(kai_arm)
    kai_arm.animation_data_create()
    for trk in list(kai_arm.animation_data.nla_tracks):
        kai_arm.animation_data.nla_tracks.remove(trk)
    for act in all_actions:
        trk = kai_arm.animation_data.nla_tracks.new()
        trk.name = act.name
        f0, _ = act.frame_range
        strip = trk.strips.new(act.name, int(f0), act)
        strip.name = act.name

    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    print(f"SAVED_ANIM_BLEND: {OUT_BLEND} clips={len(all_actions)}", flush=True)

    bpy.ops.object.select_all(action="DESELECT")
    kai_arm.select_set(True)
    kai_mesh.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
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
    print(f"EXPORTED_ANIM_GLB: {OUT_GLB} animations={len(all_actions)}", flush=True)


if __name__ == "__main__":
    main()
