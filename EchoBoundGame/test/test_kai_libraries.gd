extends SceneTree
## Structural verification of the baked libraries on the actual character.

const MODEL := preload("res://entities/player/kai_refined.glb")
const LIBS := [
	preload("res://entities/player/animations/kai_normal.res"),
	preload("res://entities/player/animations/kai_moderate.res"),
	preload("res://entities/player/animations/kai_hyper.res"),
]

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var model := MODEL.instantiate()
	root.add_child(model)
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var player := AnimationPlayer.new()
	model.add_child(player)
	player.root_node = NodePath("..")
	var failures := 0
	if skeleton.get_bone_count() != 41:
		failures += 1
		push_error("Expected 41 bones")
	for tier in LIBS.size():
		var library: AnimationLibrary = LIBS[tier]
		player.add_animation_library("", library)
		var worst_step := 0.0
		var worst_seam := 0.0
		var loops := 0
		for name: StringName in library.get_animation_list():
			var clip := library.get_animation(name)
			for track in clip.get_track_count():
				var path := clip.track_get_path(track)
				if model.get_node_or_null(NodePath(path.get_concatenated_names())) != skeleton:
					failures += 1
					push_error("Invalid skeleton path: %s %s" % [name, path])
				elif skeleton.find_bone(path.get_subname(0)) < 0:
					failures += 1
					push_error("Invalid bone: %s %s" % [name, path])
				if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
					continue
				var first := clip.rotation_track_interpolate(track, 0.0)
				var last := clip.rotation_track_interpolate(track, clip.length)
				if clip.loop_mode == Animation.LOOP_LINEAR:
					worst_seam = maxf(worst_seam, rad_to_deg(first.angle_to(last)))
				var previous := first
				for frame in range(1, ceili(clip.length * 60.0) + 1):
					var q := clip.rotation_track_interpolate(track, minf(frame / 60.0, clip.length))
					worst_step = maxf(worst_step, rad_to_deg(previous.angle_to(q)))
					previous = q
			if clip.loop_mode == Animation.LOOP_LINEAR:
				loops += 1
			player.play(name)
			player.seek(clip.length * 0.5, true)
			skeleton.force_update_all_bone_transforms()
		print("KAI tier=%d clips=%d loops=%d max_step_deg=%.3f seam_deg=%.3f" %
			[tier, library.get_animation_list().size(), loops, worst_step, worst_seam])
		player.stop()
		player.remove_animation_library("")
	model.queue_free()
	quit(1 if failures else 0)
