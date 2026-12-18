"""Blender 5.1 animation validation, rig inspection, and contact-sheet toolkit for ECHOBOUND.

Supports both headless Blender CLI execution and direct import inside `# blender` MCP sessions.

Usage:
  blender.exe -b Models\\characters\\kai_animated.blend --python Tools\\asset_factory\\anim_validator.py -- \\
      --manifest Tools\\asset_factory\\anim_manifest.json --all-manifest --strict
"""
from __future__ import annotations

import argparse
import json
import math
import os
import sys
import tempfile
from pathlib import Path
from typing import Any

import bpy
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector


DEFAULT_FOOT_BONES = ("LeftToeBase", "RightToeBase", "LeftFoot", "RightFoot")


def extract_action_fcurves(action: bpy.types.Action) -> list[Any]:
    """Extracts F-Curves cleanly across Blender 5.1 layered Actions and legacy 4.x Actions."""
    if action is None:
        return []
    fcurves: list[Any] = []
    if hasattr(action, "layers"):
        for layer in action.layers:
            for strip in getattr(layer, "strips", []):
                for bag in getattr(strip, "channelbags", []):
                    fcurves.extend(list(getattr(bag, "fcurves", [])))
    if not fcurves and hasattr(action, "fcurves"):
        fcurves.extend(list(action.fcurves))
    return fcurves


def find_primary_armature(preferred_name: str | None = None) -> bpy.types.Object:
    """Locates the target Armature object cleanly in the active Blender scene."""
    arms = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    if not arms:
        raise RuntimeError("No Armature object found in active Blender scene.")
    if preferred_name:
        for arm in arms:
            if arm.name == preferred_name:
                return arm
        raise RuntimeError(f"Requested armature '{preferred_name}' not found among {[a.name for a in arms]}.")
    return arms[0]


def _bound_meshes_for_armature(armature_obj: bpy.types.Object) -> list[bpy.types.Object]:
    meshes: list[bpy.types.Object] = []
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        if obj.parent == armature_obj or any(
            m.type == "ARMATURE" and m.object == armature_obj for m in obj.modifiers
        ):
            meshes.append(obj)
    return meshes


def _compute_mesh_world_bounds_z(meshes: list[bpy.types.Object]) -> tuple[float, float] | None:
    if not meshes:
        return None
    min_z = float("inf")
    max_z = float("-inf")
    for obj in meshes:
        mw = obj.matrix_world
        for v in obj.data.vertices:
            wz = (mw @ v.co).z
            if wz < min_z:
                min_z = wz
            if wz > max_z:
                max_z = wz
    if not math.isfinite(min_z) or not math.isfinite(max_z):
        return None
    return (min_z, max_z)


def inspect_rig(
    armature_obj: bpy.types.Object,
    expected_bones: list[str] | None = None,
    expected_height_m: float | None = None,
    height_tol_pct: float = 1.0,
) -> dict[str, Any]:
    """Audits skeleton hierarchy, bone axes, unit scale, vertex-group skinning, and proportions."""
    errors: list[str] = []
    warnings: list[str] = []

    arm_scale = [round(float(v), 5) for v in armature_obj.scale]
    if any(abs(v - 1.0) > 1e-3 for v in arm_scale):
        errors.append(f"Armature scale {arm_scale} deviates from uniform (1, 1, 1).")

    bones = list(armature_obj.data.bones)
    bone_names = [b.name for b in bones]
    hierarchy = {b.name: (b.parent.name if b.parent else None) for b in bones}

    bone_axes: dict[str, dict[str, list[float]]] = {}
    for b in bones:
        rot3 = (armature_obj.matrix_world.to_3x3() @ b.matrix_local.to_3x3()).normalized()
        bone_axes[b.name] = {
            "head_m": [round(float(x), 4) for x in (armature_obj.matrix_world @ b.head_local)],
            "tail_m": [round(float(x), 4) for x in (armature_obj.matrix_world @ b.tail_local)],
            "axis_x": [round(float(x), 4) for x in (rot3 @ Vector((1.0, 0.0, 0.0)))],
            "axis_y": [round(float(x), 4) for x in (rot3 @ Vector((0.0, 1.0, 0.0)))],
            "axis_z": [round(float(x), 4) for x in (rot3 @ Vector((0.0, 0.0, 1.0)))],
        }

    meshes = _bound_meshes_for_armature(armature_obj)
    bounds_z = _compute_mesh_world_bounds_z(meshes)
    height_m = round(bounds_z[1] - bounds_z[0], 4) if bounds_z else None

    if expected_bones:
        missing_bones = [name for name in expected_bones if name not in hierarchy]
        extra_bones = [name for name in bone_names if name not in expected_bones]
        if missing_bones:
            errors.append(f"Missing expected bones: {missing_bones}")
        if extra_bones:
            warnings.append(f"Extra unmanifested bones present: {extra_bones}")

    if expected_height_m and height_m is not None:
        pct_diff = abs(height_m - expected_height_m) / max(expected_height_m, 1e-4) * 100.0
        if pct_diff > height_tol_pct:
            errors.append(
                f"Measured rig height {height_m:.4f}m differs from expected "
                f"{expected_height_m:.4f}m by {pct_diff:.2f}% (limit {height_tol_pct:.2f}%)."
            )

    missing_vgs: list[str] = []
    if meshes:
        vgroup_names = {vg.name for m in meshes for vg in m.vertex_groups}
        deform_bones = [b.name for b in bones if b.use_deform]
        missing_vgs = [b for b in deform_bones if b not in vgroup_names]
        if missing_vgs:
            warnings.append(f"{len(missing_vgs)} deform bone(s) have no matching mesh vertex group.")

    return {
        "ok": len(errors) == 0,
        "armature": armature_obj.name,
        "bone_count": len(bone_names),
        "bone_names": bone_names,
        "hierarchy": hierarchy,
        "armature_scale": arm_scale,
        "height_m": height_m,
        "min_z_m": round(bounds_z[0], 4) if bounds_z else None,
        "max_z_m": round(bounds_z[1], 4) if bounds_z else None,
        "bound_meshes": [m.name for m in meshes],
        "missing_vertex_groups_for_deform_bones": missing_vgs,
        "bone_axes": bone_axes,
        "errors": errors,
        "warnings": warnings,
    }


def _snapshot_anim_state(armature_obj: bpy.types.Object) -> dict[str, Any]:
    ad = armature_obj.animation_data
    pose_snapshot = {}
    for pb in armature_obj.pose.bones:
        pose_snapshot[pb.name] = (
            pb.location.copy(),
            pb.rotation_mode,
            pb.rotation_quaternion.copy(),
            pb.rotation_euler.copy(),
            pb.scale.copy(),
        )
    return {
        "has_ad": ad is not None,
        "action": ad.action if ad else None,
        "use_nla": ad.use_nla if ad else False,
        "frame": bpy.context.scene.frame_current,
        "pose": pose_snapshot,
    }


def _restore_anim_state(armature_obj: bpy.types.Object, state: dict[str, Any]) -> None:
    ad = armature_obj.animation_data
    if ad and state["has_ad"]:
        ad.action = state["action"]
        ad.use_nla = state["use_nla"]
    elif ad and not state["has_ad"]:
        armature_obj.animation_data_clear()

    for bname, (loc, mode, quat, euler, scl) in state["pose"].items():
        pb = armature_obj.pose.bones.get(bname)
        if not pb:
            continue
        pb.location = loc
        pb.rotation_mode = mode
        pb.rotation_quaternion = quat
        pb.rotation_euler = euler
        pb.scale = scl

    bpy.context.scene.frame_set(state["frame"])
    bpy.context.view_layer.update()


def _quat_angle_deg(q1: Quaternion, q2: Quaternion) -> float:
    dot = min(1.0, abs(float(q1.normalized().dot(q2.normalized()))))
    return math.degrees(2.0 * math.acos(dot))


def analyze_action(
    armature_obj: bpy.types.Object,
    action: bpy.types.Action,
    spec: dict[str, Any] | None = None,
) -> dict[str, Any]:
    """Evaluates motion continuity, seam closure, foot contacts, stride speed, and root drift."""
    spec = spec or {}
    errors: list[str] = []
    warnings: list[str] = []

    scene = bpy.context.scene
    fps = float(scene.render.fps) / float(scene.render.fps_base or 1.0)
    if fps <= 0.0:
        fps = 60.0

    fcurves = extract_action_fcurves(action)
    f0 = int(round(float(action.frame_range[0])))
    f1 = int(round(float(action.frame_range[1])))
    frame_count = max(1, f1 - f0 + 1)
    duration_sec = max(0.0, float(f1 - f0) / fps)

    cyclic = bool(spec.get("cyclic", True))
    in_place = bool(spec.get("in_place", True))
    grounded = bool(spec.get("grounded", False))
    expected_speed_mps = float(spec.get("expected_speed_mps", 0.0))
    max_ang_limit = float(spec.get("max_ang_deg_per_frame", 45.0))
    max_seam_limit = float(spec.get("max_cyclic_seam_deg", 2.0))
    max_drift_limit = float(spec.get("max_hips_xy_drift_m", 0.06))
    min_foot_z_limit = float(spec.get("min_foot_z_limit_m", -0.025))
    contact_z_thresh = float(spec.get("foot_contact_z_m", 0.09))

    if len(fcurves) == 0:
        errors.append(f"Action '{action.name}' contains 0 F-Curves.")

    saved = _snapshot_anim_state(armature_obj)
    try:
        armature_obj.animation_data_create()
        armature_obj.animation_data.use_nla = False
        armature_obj.animation_data.action = action

        core_bones = [
            b.name for b in armature_obj.data.bones if "Thumb" not in b.name and "Index" not in b.name
        ]
        prev_quats: dict[str, Quaternion] = {}
        first_quats: dict[str, Quaternion] = {}
        last_quats: dict[str, Quaternion] = {}
        prev_foot_xy: dict[str, Vector] = {}
        hips_start_xy: Vector | None = None

        max_ang_vel = 0.0
        worst_ang_bone = ""
        worst_ang_frame = f0
        max_scale_dev = 0.0
        max_hips_xy_drift = 0.0
        min_foot_z = float("inf")
        max_frame_min_foot_z = float("-inf")
        stance_speeds: list[float] = []
        max_planted_frame_slide = 0.0
        dt = 1.0 / fps

        for frame in range(f0, f1 + 1):
            scene.frame_set(frame)
            bpy.context.view_layer.update()

            hips_pb = armature_obj.pose.bones.get("Hips")
            if hips_pb:
                hw = armature_obj.matrix_world @ hips_pb.head
                hxy = Vector((hw.x, hw.y))
                if hips_start_xy is None:
                    hips_start_xy = hxy
                drift = (hxy - hips_start_xy).length
                if drift > max_hips_xy_drift:
                    max_hips_xy_drift = drift

            cur_quats: dict[str, Quaternion] = {}
            for bname in core_bones:
                pb = armature_obj.pose.bones.get(bname)
                if not pb:
                    continue
                for s_val in pb.scale:
                    max_scale_dev = max(max_scale_dev, abs(float(s_val) - 1.0))
                q_w = (armature_obj.matrix_world @ pb.matrix).to_quaternion().normalized()
                cur_quats[bname] = q_w
                if bname in prev_quats:
                    ang = _quat_angle_deg(prev_quats[bname], q_w)
                    if ang > max_ang_vel:
                        max_ang_vel = ang
                        worst_ang_bone = bname
                        worst_ang_frame = frame

            if frame == f0:
                first_quats = dict(cur_quats)
            if frame == f1:
                last_quats = dict(cur_quats)
            prev_quats = cur_quats

            frame_min_z = float("inf")
            for fbone in DEFAULT_FOOT_BONES:
                fpb = armature_obj.pose.bones.get(fbone)
                if not fpb:
                    continue
                fpos = armature_obj.matrix_world @ fpb.tail
                frame_min_z = min(frame_min_z, float(fpos.z))
                min_foot_z = min(min_foot_z, float(fpos.z))

                if "ToeBase" in fbone:
                    fxy = Vector((fpos.x, fpos.y))
                    if fpos.z <= contact_z_thresh and fbone in prev_foot_xy:
                        step_dist = (fxy - prev_foot_xy[fbone]).length
                        max_planted_frame_slide = max(max_planted_frame_slide, step_dist)
                        stance_speeds.append(step_dist / dt)
                    prev_foot_xy[fbone] = fxy

            if math.isfinite(frame_min_z):
                max_frame_min_foot_z = max(max_frame_min_foot_z, frame_min_z)

        seam_max_deg = 0.0
        seam_worst_bone = ""
        seam_angles: list[float] = []
        if cyclic and first_quats and last_quats:
            for bname, q0 in first_quats.items():
                if bname in last_quats:
                    ang = _quat_angle_deg(q0, last_quats[bname])
                    seam_angles.append(ang)
                    if ang > seam_max_deg:
                        seam_max_deg = ang
                        seam_worst_bone = bname

        seam_mean_deg = sum(seam_angles) / len(seam_angles) if seam_angles else 0.0
        median_stance_mps = float(np.median(stance_speeds)) if stance_speeds else 0.0

        if max_scale_dev > 0.02:
            errors.append(f"Non-unit bone scale deviation {max_scale_dev:.4f} > 0.02.")
        if max_ang_vel > max_ang_limit:
            errors.append(
                f"Angular spike {max_ang_vel:.2f} deg/frame on {worst_ang_bone} "
                f"(frame {worst_ang_frame}) > {max_ang_limit:.1f} deg/frame."
            )
        if cyclic and seam_max_deg > max_seam_limit:
            errors.append(
                f"Cyclic seam discontinuity {seam_max_deg:.2f} deg on {seam_worst_bone} "
                f"> {max_seam_limit:.1f} deg."
            )
        if in_place and max_hips_xy_drift > max_drift_limit:
            errors.append(
                f"In-place Hips XY drift {max_hips_xy_drift:.4f}m > {max_drift_limit:.4f}m."
            )
        if grounded and min_foot_z < min_foot_z_limit:
            errors.append(f"Foot penetration min_z={min_foot_z:.4f}m < {min_foot_z_limit:.4f}m.")
        if grounded and max_frame_min_foot_z > 0.16:
            warnings.append(
                f"Grounded clip lifts both feet simultaneously up to {max_frame_min_foot_z:.3f}m."
            )
        if expected_speed_mps == 0.0 and grounded and max_planted_frame_slide > 0.015:
            warnings.append(
                f"Stationary planted toe step slide {max_planted_frame_slide * 1000.0:.1f} mm/frame."
            )

        return {
            "clip": action.name,
            "ok": len(errors) == 0,
            "frame_range": [f0, f1],
            "frame_count": frame_count,
            "duration_sec": round(duration_sec, 4),
            "fps": round(fps, 2),
            "fcurve_count": len(fcurves),
            "cyclic": cyclic,
            "max_scale_dev": round(max_scale_dev, 5),
            "max_ang_vel_deg": round(max_ang_vel, 2),
            "worst_ang_bone": worst_ang_bone,
            "cyclic_seam_max_deg": round(seam_max_deg, 3) if cyclic else None,
            "cyclic_seam_mean_deg": round(seam_mean_deg, 3) if cyclic else None,
            "hips_xy_drift_m": round(max_hips_xy_drift, 4),
            "min_foot_z_m": round(min_foot_z, 4) if math.isfinite(min_foot_z) else None,
            "max_frame_min_foot_z_m": (
                round(max_frame_min_foot_z, 4) if math.isfinite(max_frame_min_foot_z) else None
            ),
            "stance_median_speed_mps": round(median_stance_mps, 3),
            "expected_speed_mps": expected_speed_mps,
            "max_planted_slide_mm": round(max_planted_frame_slide * 1000.0, 2),
            "errors": errors,
            "warnings": warnings,
        }
    finally:
        _restore_anim_state(armature_obj, saved)


def render_contact_sheets(
    armature_obj: bpy.types.Object,
    actions: list[bpy.types.Action],
    out_dir: Path,
    frames_per_clip: int = 6,
    frame_w: int = 256,
    frame_h: int = 320,
    cam_loc: tuple[float, float, float] = (1.65, -2.10, 1.05),
    target_z: float = 0.90,
) -> list[str]:
    """Renders multi-frame horizontal contact-sheet strips via Workbench STUDIO lighting."""
    out_dir.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene

    saved_anim = _snapshot_anim_state(armature_obj)
    saved_engine = scene.render.engine
    saved_res_x = scene.render.resolution_x
    saved_res_y = scene.render.resolution_y
    saved_res_pct = scene.render.resolution_percentage
    saved_cam = scene.camera
    saved_fmt = scene.render.image_settings.file_format
    saved_light = scene.display.shading.light
    saved_ctype = scene.display.shading.color_type

    cam_data = bpy.data.cameras.new("_ValidatorCam")
    cam_obj = bpy.data.objects.new("_ValidatorCam", cam_data)
    scene.collection.objects.link(cam_obj)
    sheet_paths: list[str] = []

    try:
        scene.render.engine = "BLENDER_WORKBENCH"
        scene.display.shading.light = "STUDIO"
        scene.display.shading.color_type = "TEXTURE"
        scene.render.resolution_x = frame_w
        scene.render.resolution_y = frame_h
        scene.render.resolution_percentage = 100
        scene.render.image_settings.file_format = "PNG"
        scene.camera = cam_obj

        loc_v = Vector(cam_loc)
        cam_obj.location = loc_v
        cam_obj.rotation_euler = (Vector((0.0, 0.0, target_z)) - loc_v).to_track_quat("-Z", "Y").to_euler()

        armature_obj.animation_data_create()
        armature_obj.animation_data.use_nla = False

        with tempfile.TemporaryDirectory() as tmp_dir:
            tmp_path = Path(tmp_dir)
            for act in actions:
                armature_obj.animation_data.action = act
                f0, f1 = act.frame_range
                tiles: list[np.ndarray] = []
                for idx in range(frames_per_clip):
                    frac = float(idx) / float(max(1, frames_per_clip - 1))
                    scene.frame_set(int(round(f0 + (f1 - f0) * frac)))
                    bpy.context.view_layer.update()
                    tile_png = tmp_path / f"{act.name}_{idx}.png"
                    scene.render.filepath = str(tile_png)
                    bpy.ops.render.render(write_still=True)

                    loaded = bpy.data.images.load(str(tile_png))
                    arr = np.asarray(loaded.pixels[:], dtype=np.float32).reshape((frame_h, frame_w, 4))
                    tiles.append(arr.copy())
                    bpy.data.images.remove(loaded)

                canvas = np.concatenate(tiles, axis=1)
                sheet_w = frame_w * frames_per_clip
                sheet_img = bpy.data.images.new(
                    f"_sheet_{act.name}", width=sheet_w, height=frame_h, alpha=True
                )
                sheet_img.pixels.foreach_set(canvas.ravel())
                out_png = out_dir / f"contact_{act.name}.png"
                sheet_img.filepath_raw = str(out_png)
                sheet_img.file_format = "PNG"
                sheet_img.save()
                bpy.data.images.remove(sheet_img)
                sheet_paths.append(str(out_png))
    finally:
        scene.render.engine = saved_engine
        scene.render.resolution_x = saved_res_x
        scene.render.resolution_y = saved_res_y
        scene.render.resolution_percentage = saved_res_pct
        scene.render.image_settings.file_format = saved_fmt
        scene.display.shading.light = saved_light
        scene.display.shading.color_type = saved_ctype
        scene.camera = saved_cam
        bpy.data.objects.remove(cam_obj, do_unlink=True)
        bpy.data.cameras.remove(cam_data)
        _restore_anim_state(armature_obj, saved_anim)

    return sheet_paths


def run_validation(
    armature_name: str | None = None,
    manifest_data: dict[str, Any] | None = None,
    clip_names: list[str] | None = None,
    contact_sheets_dir: Path | None = None,
    frames_per_clip: int = 6,
) -> dict[str, Any]:
    """Runs full rig inspection, per-clip kinematics QA, and optional contact-sheet generation."""
    arm = find_primary_armature(armature_name)
    rig_spec = (manifest_data or {}).get("rig", {})
    rig_report = inspect_rig(
        arm,
        expected_bones=rig_spec.get("expected_bones"),
        expected_height_m=rig_spec.get("expected_height_m"),
        height_tol_pct=float(rig_spec.get("height_tolerance_pct", 1.0)),
    )

    clips_spec = (manifest_data or {}).get("clips", {})
    if clip_names:
        target_names = clip_names
    elif clips_spec:
        target_names = list(clips_spec.keys())
    else:
        target_names = [a.name for a in bpy.data.actions if "mixamo.com" not in a.name.lower()]

    clip_reports: list[dict[str, Any]] = []
    missing_clips: list[str] = []
    matched_actions: list[bpy.types.Action] = []

    for cname in target_names:
        act = bpy.data.actions.get(cname)
        if not act:
            missing_clips.append(cname)
            clip_reports.append(
                {
                    "clip": cname,
                    "ok": False,
                    "errors": [f"Missing action '{cname}' in Blender file."],
                    "warnings": [],
                }
            )
            continue
        matched_actions.append(act)
        clip_reports.append(analyze_action(arm, act, clips_spec.get(cname)))

    sheets: list[str] = []
    if contact_sheets_dir and matched_actions:
        sheets = render_contact_sheets(
            arm, matched_actions, contact_sheets_dir, frames_per_clip=frames_per_clip
        )

    all_ok = rig_report["ok"] and not missing_clips and all(r["ok"] for r in clip_reports)
    return {
        "ok": all_ok,
        "rig": rig_report,
        "clips_checked": len(clip_reports),
        "missing_clips": missing_clips,
        "clips": clip_reports,
        "contact_sheets": sheets,
    }


def _parse_cli_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="ECHOBOUND Blender 5.1 Animation Validator")
    parser.add_argument("--blend", type=Path, default=None, help="Optional .blend file to open")
    parser.add_argument("--glb", type=Path, default=None, help="Optional .glb file to import")
    parser.add_argument("--armature", type=str, default=None, help="Target Armature name")
    parser.add_argument("--manifest", type=Path, default=None, help="Path to anim_manifest.json")
    parser.add_argument("--clips", nargs="*", default=None, help="Specific clip names to check")
    parser.add_argument("--all-manifest", action="store_true", help="Check all clips listed in manifest")
    parser.add_argument("--contact-sheets", type=Path, default=None, help="Output dir for contact sheets")
    parser.add_argument("--frames-per-clip", type=int, default=6, help="Frames per contact sheet")
    parser.add_argument("--json-out", type=Path, default=None, help="Optional report JSON path")
    parser.add_argument("--strict", action="store_true", help="Exit 1 on validation failures")
    return parser.parse_args(argv)


def main() -> int:
    args = _parse_cli_args()
    if args.blend:
        bpy.ops.wm.open_mainfile(filepath=str(args.blend))
    elif args.glb:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(args.glb))

    manifest_data = None
    if args.manifest and args.manifest.exists():
        manifest_data = json.loads(args.manifest.read_text(encoding="utf-8"))

    target_clips = args.clips if args.clips else (None if args.all_manifest or manifest_data else None)
    report = run_validation(
        armature_name=args.armature,
        manifest_data=manifest_data,
        clip_names=target_clips,
        contact_sheets_dir=args.contact_sheets,
        frames_per_clip=args.frames_per_clip,
    )

    summary_out = dict(report)
    summary_out["rig"] = {k: v for k, v in report["rig"].items() if k not in ("bone_axes", "hierarchy")}
    payload = json.dumps(summary_out, indent=2)
    print(payload, flush=True)
    if args.json_out:
        args.json_out.parent.mkdir(parents=True, exist_ok=True)
        args.json_out.write_text(json.dumps(report, indent=2), encoding="utf-8")

    return 0 if (report["ok"] or not args.strict) else 1


if __name__ == "__main__":
    rc = main()
    if bpy.app.background and rc != 0:
        sys.exit(rc)
