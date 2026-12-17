extends Node3D

## Dedicated cel-shaded low-poly Movement Test Course for TASK 01.
## Tests all 10 parkour mechanics without unrelated combat/city systems.

const CEL_SHADER := preload("res://shaders/cel_shaded.gdshader")
const SCIFI_CRATE_SCENE := preload("res://assets/props/scifi_crate/SciFiCrate.tscn")

var _shared_cel_mat: ShaderMaterial
var _box_cache: Dictionary = {}


func _ready() -> void:
	_init_material()
	_build_floor_and_borders()
	_build_station_sprint_crouch()
	_build_station_jump_air()
	_build_station_slide_slope()
	_build_station_vault_crates()
	_build_station_ledge_tower()
	_build_station_wall_run_canyon()


func _init_material() -> void:
	_shared_cel_mat = ShaderMaterial.new()
	_shared_cel_mat.shader = CEL_SHADER
	_shared_cel_mat.set_shader_parameter("use_box_edge_lines", true)
	_shared_cel_mat.set_shader_parameter("edge_thickness", 1.35)
	_shared_cel_mat.set_shader_parameter("edge_strength", 0.55)
	_shared_cel_mat.set_shader_parameter("rim_strength", 0.28)
	_shared_cel_mat.set_shader_parameter("rim_color", Color(0.25, 0.88, 1.0))


func _get_box(size: Vector3) -> BoxMesh:
	var key := "%.2f_%.2f_%.2f" % [size.x, size.y, size.z]
	if not _box_cache.has(key):
		var m := BoxMesh.new()
		m.size = size
		_box_cache[key] = m
	return _box_cache[key]


func _add_block(
	block_name: String,
	size: Vector3,
	pos: Vector3,
	color: Color,
	parent: Node3D = self,
	emissive: float = 0.0,
	with_col: bool = true,
	wall_runnable: bool = false,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = block_name
	inst.mesh = _get_box(size)
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.material_override = _shared_cel_mat

	if with_col:
		var body := StaticBody3D.new()
		body.collision_layer = 3 if wall_runnable else 1
		if wall_runnable:
			body.add_to_group(&"wall_run_surface")
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		inst.add_child(body)

	parent.add_child(inst)
	if DisplayServer.get_name() != "headless":
		inst.set_instance_shader_parameter("instance_tint", color)
		inst.set_instance_shader_parameter("instance_emission", emissive)
	return inst


func _add_label(title: String, pos: Vector3, color: Color = Color(0.92, 0.96, 1.0)) -> void:
	var lbl := Label3D.new()
	lbl.text = title
	lbl.position = pos
	lbl.font_size = 28
	lbl.pixel_size = 0.0055
	lbl.modulate = color
	lbl.outline_modulate = Color(0.04, 0.05, 0.08)
	lbl.outline_size = 8
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(lbl)


func _build_floor_and_borders() -> void:
	_add_block(
		"CourseFloor", Vector3(120.0, 1.0, 120.0),
		Vector3(0.0, -0.5, -18.0), Color(0.24, 0.27, 0.34)
	)
	_add_block(
		"SpawnPad", Vector3(6.0, 0.06, 6.0),
		Vector3(0.0, 0.03, 4.0), Color(0.14, 0.78, 0.92), self, 0.4, false
	)
	_add_label(
		"SPAWN | KAI VANCE PARKOUR TEST COURSE",
		Vector3(0.0, 3.1, 1.2),
		Color(0.18, 0.90, 1.0)
	)


func _build_station_sprint_crouch() -> void:
	var root := Node3D.new()
	root.name = "Station1_SprintCrouch"
	add_child(root)

	_add_block(
		"SprintStrip", Vector3(3.6, 0.04, 22.0),
		Vector3(0.0, 0.02, -10.0), Color(0.38, 0.42, 0.50), root, 0.0, false
	)
	_add_block(
		"ArchLeft", Vector3(0.6, 2.2, 1.6),
		Vector3(-2.4, 1.1, -12.0), Color(0.62, 0.66, 0.72), root
	)
	_add_block(
		"ArchRight", Vector3(0.6, 2.2, 1.6),
		Vector3(2.4, 1.1, -12.0), Color(0.62, 0.66, 0.72), root
	)
	_add_block(
		"CrouchArchBeam", Vector3(5.4, 0.85, 1.6),
		Vector3(0.0, 1.375, -12.0), Color(0.95, 0.62, 0.16), root
	)
	_add_label("1. SPRINT / CROUCH / SLIDE UNDER (0.95m)", Vector3(0.0, 2.8, -12.0))


func _build_station_jump_air() -> void:
	var root := Node3D.new()
	root.name = "Station2_JumpAirControl"
	add_child(root)

	_add_block(
		"JumpStep1", Vector3(3.5, 0.8, 3.0),
		Vector3(14.0, 0.4, -6.0), Color(0.55, 0.78, 0.92), root
	)
	_add_block(
		"JumpStep2", Vector3(3.5, 1.2, 3.0),
		Vector3(14.0, 0.6, -12.0), Color(0.45, 0.72, 0.90), root
	)
	_add_block(
		"JumpStep3", Vector3(3.5, 1.6, 3.5),
		Vector3(14.0, 0.8, -18.5), Color(0.35, 0.66, 0.88), root
	)
	_add_block(
		"AirSteerPad", Vector3(4.0, 1.6, 4.0),
		Vector3(19.0, 0.8, -24.5), Color(0.20, 0.88, 0.72), root, 0.35
	)
	_add_label("2. VARIABLE JUMP & AIR STEER", Vector3(14.0, 2.8, -6.0))


func _build_station_slide_slope() -> void:
	var root := Node3D.new()
	root.name = "Station3_SlideSlope"
	add_child(root)

	_add_block(
		"SlideSteps", Vector3(4.0, 0.5, 6.0), Vector3(-14.0, 1.1, 0.0),
		Color(0.58, 0.60, 0.66), root, 0.0, true, false, Vector3(22.0, 0.0, 0.0)
	)
	_add_block(
		"SlideLaunch", Vector3(4.0, 2.4, 4.5),
		Vector3(-14.0, 1.2, -5.0), Color(0.70, 0.74, 0.80), root
	)
	_add_block(
		"SlideRamp", Vector3(4.0, 0.5, 8.2), Vector3(-14.0, 1.15, -11.0),
		Color(0.18, 0.80, 0.95), root, 0.2, true, false, Vector3(-18.0, 0.0, 0.0)
	)
	_add_block(
		"TunnelRoof", Vector3(4.2, 0.7, 7.0),
		Vector3(-14.0, 1.30, -21.0), Color(0.92, 0.42, 0.14), root
	)
	_add_block(
		"TunnelSideL", Vector3(0.4, 1.6, 7.0),
		Vector3(-16.1, 0.8, -21.0), Color(0.45, 0.48, 0.54), root
	)
	_add_block(
		"TunnelSideR", Vector3(0.4, 1.6, 7.0),
		Vector3(-11.9, 0.8, -21.0), Color(0.45, 0.48, 0.54), root
	)
	_add_label("3. DOWNHILL SLIDE RAMP -> TUNNEL", Vector3(-14.0, 3.6, -5.0))


func _build_station_vault_crates() -> void:
	var root := Node3D.new()
	root.name = "Station4_VaultAndCrates"
	add_child(root)

	_add_block(
		"Hurdle1", Vector3(4.5, 0.85, 0.35),
		Vector3(0.0, 0.425, -26.0), Color(0.14, 0.88, 1.0), root, 0.4
	)
	_add_block(
		"Hurdle2", Vector3(4.5, 1.05, 0.35),
		Vector3(0.0, 0.525, -31.5), Color(0.14, 0.88, 1.0), root, 0.4
	)
	_add_block(
		"MantleDeck", Vector3(5.0, 1.5, 4.0),
		Vector3(0.0, 0.75, -42.5), Color(0.68, 0.72, 0.78), root
	)

	for cx: float in [-1.5, 1.5]:
		var crate := SCIFI_CRATE_SCENE.instantiate() as Node3D
		if crate:
			crate.position = Vector3(cx, 0.0, -37.0)
			root.add_child(crate)

	_add_label("4. OBSTACLE VAULT & CRATE MANTLE", Vector3(0.0, 2.5, -26.0))


func _build_station_ledge_tower() -> void:
	var root := Node3D.new()
	root.name = "Station5_LedgeGrab"
	add_child(root)

	_add_block(
		"LedgeTier1", Vector3(4.0, 2.0, 10.0),
		Vector3(28.0, 1.0, -20.0), Color(0.70, 0.74, 0.82), root
	)
	_add_block(
		"LedgeTrim1", Vector3(0.16, 0.16, 10.0),
		Vector3(26.0, 1.94, -20.0), Color(0.12, 0.92, 1.0), root, 1.5, false
	)
	_add_block(
		"LedgeTier2", Vector3(4.0, 2.45, 7.0),
		Vector3(33.5, 1.225, -20.0), Color(0.62, 0.68, 0.78), root
	)
	_add_block(
		"LedgeTrim2", Vector3(0.16, 0.16, 7.0),
		Vector3(31.5, 2.38, -20.0), Color(0.12, 0.92, 1.0), root, 1.5, false
	)
	_add_label("5. LEDGE GRAB (SPACE/W CLIMB, C/S DROP, A/D SHIMMY)", Vector3(26.5, 3.3, -17.0))


func _build_station_wall_run_canyon() -> void:
	var root := Node3D.new()
	root.name = "Station6_DesignatedWallRun"
	add_child(root)

	_add_block(
		"CanyonLaunch", Vector3(4.0, 1.2, 4.0),
		Vector3(-28.0, 0.6, -15.0), Color(0.55, 0.60, 0.68), root
	)
	_add_block(
		"DesignatedWallL", Vector3(0.5, 4.5, 11.0),
		Vector3(-30.5, 2.5, -24.0), Color(1.0, 0.22, 0.26), root, 1.4, true, true
	)
	_add_block(
		"DesignatedWallR", Vector3(0.5, 4.5, 11.0),
		Vector3(-25.5, 3.0, -34.0), Color(1.0, 0.22, 0.26), root, 1.4, true, true
	)
	_add_block(
		"CanyonLanding", Vector3(5.5, 2.4, 5.5),
		Vector3(-28.0, 1.2, -44.0), Color(0.16, 0.88, 0.56), root, 0.35
	)
	_add_block(
		"NonRunnableWall", Vector3(0.5, 4.5, 10.0),
		Vector3(-36.5, 2.25, -24.0), Color(0.30, 0.32, 0.36), root, 0.0, true, false
	)
	_add_label("6. DESIGNATED WALL-RUN CANYON", Vector3(-28.0, 5.2, -20.0), Color(1.0, 0.45, 0.35))
	_add_label("NON-RUNNABLE WALL (LAYER 1)", Vector3(-36.5, 5.0, -24.0), Color(0.75, 0.78, 0.82))
