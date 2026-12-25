class_name EchoStateRig
extends RefCounted
## One 41-bone KaiArmature, with a retargeted animation library for each power tier.

enum Tier { NORMAL = 0, MODERATE = 1, HYPER = 2 }

const KAI_MODEL := preload("res://entities/player/kai_refined.glb")
const LIBRARIES := {
	"normal": preload("res://entities/player/animations/kai_normal.res"),
	"moderate": preload("res://entities/player/animations/kai_moderate.res"),
	"hyper": preload("res://entities/player/animations/kai_hyper.res"),
}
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
	for child: Node in player.get_children():
		if child.name in ["parkour_moves", "kai_hero", "kai_normal"]:
			player.remove_child(child)
			child.free()
	var root_inst := KAI_MODEL.instantiate() as Node3D
	root_inst.name = "Kai"
	player.add_child(root_inst)
	var skel := root_inst.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var meshes: Array = []
	for node: Node in root_inst.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst := node as MeshInstance3D
		if meshes.is_empty():
			mesh_inst.name = "Runner"
			var material := mesh_inst.get_active_material(0) as BaseMaterial3D
			if material and material.albedo_texture:
				toon_mat.set_shader_parameter("albedo_tex", material.albedo_texture)
				toon_mat.set_shader_parameter("use_albedo_tex", true)
		mesh_inst.material_override = toon_mat
		meshes.append(mesh_inst)
	var anim := AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	root_inst.add_child(anim)
	anim.root_node = NodePath("..")
	for tier: String in ["moderate", "hyper"]:
		var library: AnimationLibrary = LIBRARIES[tier]
		anim.add_animation_library(tier, library.duplicate() as AnimationLibrary)
	anim.add_animation_library("", (LIBRARIES["normal"] as AnimationLibrary).duplicate())
	toon_mat.next_pass = outline_mat
	return {"model": root_inst, "skel": skel, "anim": anim, "tier_meshes": [meshes, [], []]}

static func activate_library(anim: AnimationPlayer, tier: int) -> void:
	var tier_name: String = ["normal", "moderate", "hyper"][clampi(tier, 0, 2)]
	anim.stop()
	if anim.has_animation_library(""):
		anim.remove_animation_library("")
	anim.add_animation_library("", (LIBRARIES[tier_name] as AnimationLibrary).duplicate())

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
		var show: bool = true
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
