class_name EchoStateRig
extends RefCounted
## Manages Kai's three Echo power models sharing the unified 20-bone Root skeleton:
##   NORMAL   [N]: kai_normal.glb   — restrained Echo, crisp ink outline
##   MODERATE [M]: kai_moderate.glb — active Echo, cyan rim, surge_sprint_loop
##   HYPER    [K]: kai_hyper.glb    — overpowered Echo, blazing rim, hover & slam dive

enum Tier { NORMAL = 0, MODERATE = 1, HYPER = 2 }

const NORMAL_SCENE := preload("res://entities/player/kai_normal.glb")
const MODERATE_SCENE := preload("res://entities/player/kai_moderate.glb")
const HYPER_SCENE := preload("res://entities/player/kai_hyper.glb")
const PARKOUR_FALLBACK_SCENE := preload("res://entities/player/parkour_moves.glb")

const TIER_SPECS: Array[Dictionary] = [
	{
		"name": "NORMAL",
		"hud_color": Color(0.76, 0.86, 0.96),
		"outline": Vector3(0.015, 0.012, 0.028),
		"w_bias": 0.001,
		"rim_col": Vector3(0.95, 0.62, 0.16),
		"rim_amt": 0.14,
		"emit_amt": 0.06,
		"ring": Color(0.72, 0.84, 0.96),
		"speed_mult": 1.0,
		"jump_mult": 1.0,
		"grav_mult": 1.0,
		"fov_punch": 0.0,
	},
	{
		"name": "ECHO ACTIVE",
		"hud_color": Color(0.18, 0.92, 1.0),
		"outline": Vector3(0.10, 0.86, 1.0),
		"w_bias": 0.0032,
		"rim_col": Vector3(0.18, 0.90, 1.0),
		"rim_amt": 0.56,
		"emit_amt": 0.14,
		"ring": Color(0.18, 0.92, 1.0),
		"speed_mult": 1.18,
		"jump_mult": 1.12,
		"grav_mult": 0.90,
		"fov_punch": 4.5,
	},
	{
		"name": "ECHO OVERPOWER",
		"hud_color": Color(0.38, 1.0, 0.94),
		"outline": Vector3(0.32, 1.0, 0.96),
		"w_bias": 0.0056,
		"rim_col": Vector3(0.32, 1.0, 0.98),
		"rim_amt": 1.05,
		"emit_amt": 0.24,
		"ring": Color(0.36, 1.0, 0.96),
		"speed_mult": 1.38,
		"jump_mult": 1.24,
		"grav_mult": 0.78,
		"fov_punch": 8.5,
	},
]

const LOOP_ALIASES: Dictionary = {
	"idle_loop": "idle",
	"idle_relaxed_loop": "idle_relaxed",
	"run_loop": "run",
	"run_back_loop": "run_back",
	"sprint_loop": "sprint",
	"surge_sprint_loop": "surge_sprint",
	"wall_run_loop": "wall_run",
	"wall_run_left_loop": "wall_run_left",
	"wall_climb_loop": "wall_climb",
	"wall_slide_loop": "wall_slide",
	"antigrav_float_loop": "antigrav_float",
	"strafe_left_loop": "strafe_left",
	"strafe_right_loop": "strafe_right",
	"crouch_walk_loop": "crouch_walk",
	"crouch_idle_loop": "crouch_idle",
	"balance_walk_loop": "balance_walk",
	"ledge_hang_loop": "ledge_hang",
	"ledge_shimmy_right_loop": "ledge_shimmy_right",
	"ledge_shimmy_left_loop": "ledge_shimmy_left",
	"bar_swing_loop": "bar_swing",
	"fall_loop": "fall",
	"lie_dazed_loop": "lie_dazed",
	"zerog_drift_loop": "zerog_drift",
	"hover_loop": "hover",
	"slam_dive_loop": "slam_dive",
}


static func get_spec(tier: int) -> Dictionary:
	return TIER_SPECS[clampi(tier, 0, TIER_SPECS.size() - 1)]


static func build_rig(
	player: Node3D, toon_mat: ShaderMaterial, outline_mat: ShaderMaterial
) -> Dictionary:
	for c: Node in player.get_children():
		if c.name in ["parkour_moves", "kai_hero", "kai_normal"]:
			player.remove_child(c)
			c.free()

	var root_inst := NORMAL_SCENE.instantiate() as Node3D
	root_inst.name = "kai_normal"
	player.add_child(root_inst)

	var skel := root_inst.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	skel.name = "Skeleton3D"

	var anim := root_inst.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	anim.name = "AnimationPlayer"
	_merge_animations(anim, HYPER_SCENE, skel.get_parent())
	_merge_animations(anim, PARKOUR_FALLBACK_SCENE, skel.get_parent())

	# Collect normal meshes and re-bind moderate/hyper skinned meshes onto the single Skeleton3D
	var tier_meshes: Array = [[], [], []]
	var runner_named: bool = false
	for mi in root_inst.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst := mi as MeshInstance3D
		if not mesh_inst:
			continue
		mesh_inst.material_override = toon_mat
		if not runner_named:
			mesh_inst.name = "Runner"
			runner_named = true
		tier_meshes[Tier.NORMAL].append(mesh_inst)

	for entry: Array in [[Tier.MODERATE, MODERATE_SCENE, "Mod"], [Tier.HYPER, HYPER_SCENE, "Hyp"]]:
		var tier_idx: int = int(entry[0])
		var scene: PackedScene = entry[1]
		var pfx: String = str(entry[2])
		var src := scene.instantiate() as Node3D
		var count: int = 0
		for smi in src.find_children("*", "MeshInstance3D", true, false):
			var orig := smi as MeshInstance3D
			if not orig or not orig.mesh:
				continue
			var copy := MeshInstance3D.new()
			copy.name = "%sMesh_%d" % [pfx, count]
			copy.mesh = orig.mesh
			copy.skin = orig.skin
			copy.transform = orig.transform
			copy.material_override = toon_mat
			copy.visible = false
			skel.add_child(copy)
			copy.skeleton = NodePath("..")
			tier_meshes[tier_idx].append(copy)
			count += 1
		src.free()

	toon_mat.next_pass = outline_mat
	return {
		"model": root_inst,
		"skel": skel,
		"anim": anim,
		"tier_meshes": tier_meshes,
	}


static func _merge_animations(
	target_ap: AnimationPlayer, src_scene: PackedScene, anim_root: Node
) -> void:
	if not src_scene:
		return
	var src_node := src_scene.instantiate()
	var aps := src_node.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		var src_ap := aps[0] as AnimationPlayer
		var lib: AnimationLibrary = target_ap.get_animation_library("")
		if not lib:
			lib = AnimationLibrary.new()
			target_ap.add_animation_library("", lib)
		for aname: String in src_ap.get_animation_list():
			if not lib.has_animation(aname):
				var dup := src_ap.get_animation(aname).duplicate(true) as Animation
				_retarget_tracks(dup)
				lib.add_animation(aname, dup)
		# Add short loop-stripped aliases (e.g. idle_loop -> idle, surge_sprint_loop -> surge_sprint)
		for full_name: String in LOOP_ALIASES:
			var short_name: String = str(LOOP_ALIASES[full_name])
			if lib.has_animation(full_name) and not lib.has_animation(short_name):
				var aliased := lib.get_animation(full_name).duplicate(true) as Animation
				aliased.loop_mode = Animation.LOOP_LINEAR
				lib.add_animation(short_name, aliased)
	src_node.free()
	target_ap.root_node = target_ap.get_path_to(anim_root)


static func _retarget_tracks(anim: Animation) -> void:
	for ti in anim.get_track_count():
		var pstr := str(anim.track_get_path(ti))
		var ci := pstr.find(":")
		if ci != -1:
			anim.track_set_path(ti, NodePath("Skeleton3D" + pstr.substr(ci)))


static func apply_tier_visuals(
	tier: int,
	tier_meshes: Array,
	toon_mat: ShaderMaterial,
	outline_mat: ShaderMaterial,
	owner_node: Node,
	smooth: bool = true,
) -> void:
	var clamped: int = clampi(tier, 0, TIER_SPECS.size() - 1)
	for t_i in tier_meshes.size():
		var show: bool = t_i == clamped
		for mi in tier_meshes[t_i]:
			if is_instance_valid(mi):
				(mi as MeshInstance3D).visible = show

	var spec: Dictionary = TIER_SPECS[clamped]
	if toon_mat and outline_mat:
		if not smooth or DisplayServer.get_name() == "headless" or not owner_node.is_inside_tree():
			toon_mat.set_shader_parameter("rim_col", spec["rim_col"])
			toon_mat.set_shader_parameter("rim_amt", float(spec["rim_amt"]))
			toon_mat.set_shader_parameter("emit_amt", float(spec["emit_amt"]))
			outline_mat.set_shader_parameter("col", spec["outline"])
			outline_mat.set_shader_parameter("w_bias", float(spec["w_bias"]))
		else:
			var tw := owner_node.create_tween()
			tw.set_parallel(true)
			tw.tween_property(toon_mat, "shader_parameter/rim_col", spec["rim_col"], 0.28)
			tw.tween_property(toon_mat, "shader_parameter/rim_amt", float(spec["rim_amt"]), 0.28)
			tw.tween_property(toon_mat, "shader_parameter/emit_amt", float(spec["emit_amt"]), 0.28)
			tw.tween_property(outline_mat, "shader_parameter/col", spec["outline"], 0.28)
			tw.tween_property(outline_mat, "shader_parameter/w_bias", float(spec["w_bias"]), 0.28)
