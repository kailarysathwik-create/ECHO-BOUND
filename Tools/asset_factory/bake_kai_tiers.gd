extends SceneTree
## Bake the supplied in-place clips onto the read-only KaiArmature scene.
## Run with Godot --headless --path EchoBoundGame --script ../Tools/asset_factory/bake_kai_tiers.gd

const MODEL := "res://entities/player/kai_refined.glb"
const SOURCE := "res://assets/animations/kai_source/kai_%s.glb"
const OUT := "res://entities/player/animations/"
const TIERS := ["normal", "moderate", "hyper"]
const FPS := 60.0
const Markers := preload("kai_clip_markers.gd")
const BONES := {
	"Hips": "Hips", "Spine": "Spine", "Chest": "Spine2",
	"Neck": "Neck", "Head": "Head",
	"LeftShoulder": "LeftShoulder", "LeftUpperArm": "LeftArm",
	"LeftLowerArm": "LeftForeArm", "LeftHand": "LeftHand",
	"RightShoulder": "RightShoulder", "RightUpperArm": "RightArm",
	"RightLowerArm": "RightForeArm", "RightHand": "RightHand",
	"LeftUpperLeg": "LeftUpLeg", "LeftLowerLeg": "LeftLeg", "LeftFoot": "LeftFoot",
	"RightUpperLeg": "RightUpLeg", "RightLowerLeg": "RightLeg", "RightFoot": "RightFoot",
}
const CHILD := {
	"Hips": "Spine", "Spine": "Chest", "Chest": "Neck", "Neck": "Head",
	"LeftShoulder": "LeftUpperArm", "LeftUpperArm": "LeftLowerArm",
	"LeftLowerArm": "LeftHand", "RightShoulder": "RightUpperArm",
	"RightUpperArm": "RightLowerArm", "RightLowerArm": "RightHand",
	"LeftUpperLeg": "LeftLowerLeg", "LeftLowerLeg": "LeftFoot",
	"RightUpperLeg": "RightLowerLeg", "RightLowerLeg": "RightFoot",
}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var model := (load(MODEL) as PackedScene).instantiate()
	var target := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var target_path := model.get_path_to(target)
	if target.get_bone_count() != 41:
		push_error("Expected the 41-bone KaiArmature")
		model.free()
		quit(1)
		return
	for tier: String in TIERS:
		var scene := (load(SOURCE % tier) as PackedScene).instantiate()
		var source := scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var mapping := _mapping(source, target)
		if mapping.is_empty():
			scene.free()
			model.free()
			quit(1)
			return
		var library := AnimationLibrary.new()
		for clip: String in player.get_animation_list():
			if clip == "RESET":
				continue
			var baked := _bake(player.get_animation(clip), source, target, target_path, mapping, clip)
			if library.add_animation(clip, baked) != OK:
				push_error("Could not add " + clip)
				quit(1)
				return
		var result := ResourceSaver.save(library, OUT + "kai_%s.res" % tier, ResourceSaver.FLAG_COMPRESS)
		if result != OK:
			push_error("Could not save %s: %s" % [tier, result])
			quit(1)
			return
		var bone_map := BoneMap.new()
		bone_map.profile = SkeletonProfileHumanoid.new()
		for profile_name: String in BONES:
			bone_map.set_skeleton_bone_name(profile_name, BONES[profile_name])
		ResourceSaver.save(bone_map, OUT + "kai_humanoid_map.tres")
		print("Baked ", tier, " clips: ", library.get_animation_list().size())
		scene.free()
	model.free()
	quit()

func _rotation(t: Transform3D) -> Quaternion:
	return t.basis.orthonormalized().get_rotation_quaternion()

func _mapping(source: Skeleton3D, target: Skeleton3D) -> Dictionary:
	var result := {}
	var corrections := {}
	for key: String in BONES:
		var s := source.find_bone(key)
		var t := target.find_bone(BONES[key])
		if s < 0 or t < 0:
			push_error("Missing mapped bone: " + key)
			return {}
		var correction := Quaternion.IDENTITY
		if CHILD.has(key):
			var child: String = CHILD[key]
			var sc := source.find_bone(child)
			var tc := target.find_bone(BONES[child])
			var sd := source.get_bone_global_rest(sc).origin - source.get_bone_global_rest(s).origin
			var td := target.get_bone_global_rest(tc).origin - target.get_bone_global_rest(t).origin
			if sd.length_squared() > 0.00001 and td.length_squared() > 0.00001:
				correction = Quaternion(td.normalized(), sd.normalized())
		else:
			var parent := source.get_bone_parent(s)
			if corrections.has(parent):
				correction = corrections[parent]
		corrections[s] = correction
		result[t] = {
			"source": s, "correction": correction,
			"source_rest": _rotation(source.get_bone_global_rest(s)),
			"target_rest": _rotation(target.get_bone_global_rest(t)),
		}
	return result

func _bake(
	original: Animation, source: Skeleton3D, target: Skeleton3D,
	target_path: NodePath, mapping: Dictionary, clip_name: String
) -> Animation:
	var rotations := {}
	var hip_position := -1
	for track in original.get_track_count():
		var path := str(original.track_get_path(track))
		var colon := path.rfind(":")
		if colon < 0:
			continue
		var bone := source.find_bone(path.substr(colon + 1))
		if bone < 0:
			continue
		if original.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			rotations[bone] = track
		elif (
			original.track_get_type(track) == Animation.TYPE_POSITION_3D
			and source.get_bone_name(bone) == "Hips"
		):
			hip_position = track
	var baked := Animation.new()
	baked.length = original.length
	baked.loop_mode = original.loop_mode
	var output_tracks := {}
	for t: int in mapping:
		var track := baked.add_track(Animation.TYPE_ROTATION_3D)
		baked.track_set_path(track, NodePath("%s:%s" % [target_path, target.get_bone_name(t)]))
		output_tracks[t] = track
	var hip := target.find_bone("Hips")
	var pos_track := baked.add_track(Animation.TYPE_POSITION_3D)
	baked.track_set_path(pos_track, NodePath("%s:Hips" % target_path))
	var source_hip := source.find_bone("Hips")
	var hip_scale := (
		target.get_bone_global_rest(hip).origin.y
		/ source.get_bone_global_rest(source_hip).origin.y
	)
	var source_pose: Array[Quaternion] = []
	var target_pose: Array[Quaternion] = []
	var target_pos: Array[Vector3] = []
	source_pose.resize(source.get_bone_count())
	target_pose.resize(target.get_bone_count())
	target_pos.resize(target.get_bone_count())
	var grounded := clip_name in [
		"idle", "idle_relaxed", "walk", "run", "run_back", "sprint", "surge_sprint",
		"strafe_left", "strafe_right", "crouch_walk", "crouch_idle", "balance_walk",
	]
	var left_foot := target.find_bone("LeftFoot")
	var right_foot := target.find_bone("RightFoot")
	var previous := {}
	var frames := maxi(1, ceili(original.length * FPS))
	for frame in range(frames + 1):
		var time := minf(float(frame) / FPS, original.length)
		var hip_pos := target.get_bone_rest(hip).origin
		if hip_position >= 0:
			var source_pos := original.position_track_interpolate(hip_position, time)
			hip_pos += (source_pos - source.get_bone_rest(source_hip).origin) * hip_scale
		for s in source.get_bone_count():
			var local := _rotation(source.get_bone_rest(s))
			if rotations.has(s):
				local = original.rotation_track_interpolate(rotations[s], time)
			var parent := source.get_bone_parent(s)
			source_pose[s] = local if parent < 0 else source_pose[parent] * local
		for t in target.get_bone_count():
			var parent := target.get_bone_parent(t)
			var parent_pose := Quaternion.IDENTITY if parent < 0 else target_pose[parent]
			var local := _rotation(target.get_bone_rest(t))
			if mapping.has(t):
				var entry: Dictionary = mapping[t]
				var desired: Quaternion = (
					source_pose[entry.source] * (entry.source_rest as Quaternion).inverse()
					* entry.correction * entry.target_rest
				)
				local = (parent_pose.inverse() * desired).normalized()
				if previous.has(t) and (previous[t] as Quaternion).dot(local) < 0.0:
					local = Quaternion(-local.x, -local.y, -local.z, -local.w)
				previous[t] = local
				baked.rotation_track_insert_key(output_tracks[t], time, local)
			target_pose[t] = (parent_pose * local).normalized()
			var local_pos := hip_pos if t == hip else target.get_bone_rest(t).origin
			target_pos[t] = local_pos if parent < 0 else target_pos[parent] + parent_pose * local_pos
		if grounded and left_foot >= 0 and right_foot >= 0:
			var support := minf(target_pos[left_foot].y, target_pos[right_foot].y)
			# Keep the ankle above the sole and limit excess flight introduced by retargeting.
			hip_pos.y += clampf(support, 0.075, 0.24) - support
		baked.position_track_insert_key(pos_track, time, hip_pos)
	Markers.annotate(baked, clip_name)
	return baked
