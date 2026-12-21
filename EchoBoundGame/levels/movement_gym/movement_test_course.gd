extends Node3D

## Dedicated cel-shaded low-poly Movement Test Course for TASK 01.
## Tests all 10 parkour mechanics without unrelated combat/city systems.

const CelLib := preload("res://materials/cel_material_library.gd")
const SCIFI_CRATE_SCENE := preload("res://assets/props/scifi_crate/SciFiCrate.tscn")

var _shared_cel_mat: ShaderMaterial
var _parkour_cel_mat: ShaderMaterial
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
	_build_station_climb_tower()
	_build_station_skydrop_rings()
	_build_station_echo_and_flow()
	_build_course_exit_hint()


func _build_course_exit_hint() -> void:
	var gm := get_node_or_null("/root/GameManager")
	var in_story: bool = gm != null and gm.is_campaign_stage(gm.CampaignStage.TRAINING)
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	var hint := Label.new()
	hint.text = (
		"TRAINING INTERLUDE   ·   Explore the stations   ·   [G / X] Continue to Daybreak"
		if in_story else "PARKOUR TRAINING   ·   [G / X] Return to main menu"
	)
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_constant_override("outline_size", 5)
	hint.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hint.offset_top = 20.0
	hint.offset_bottom = 48.0


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pk_interact"):
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.advance_campaign(gm.CampaignStage.TRAINING):
		get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	get_tree().call_deferred("change_scene_to_file", "res://ui/MainMenu.tscn")


func _init_material() -> void:
	_shared_cel_mat = CelLib.architecture()
	_parkour_cel_mat = CelLib.parkour_surface()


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
	inst.material_override = _parkour_cel_mat if wall_runnable else _shared_cel_mat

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
		"CourseFloor", Vector3(160.0, 1.0, 170.0),
		Vector3(0.0, -0.5, -35.0), Color(0.24, 0.27, 0.34)
	)
	_add_block(
		"SpawnPad", Vector3(6.0, 0.06, 6.0),
		Vector3(0.0, 0.03, 4.0), Color(0.14, 0.78, 0.92), self, 0.4, false
	)
	_add_block(
		"EmoteDais", Vector3(4.5, 0.14, 4.5),
		Vector3(7.5, 0.07, 4.0), Color(0.18, 0.85, 0.78), self, 0.35, true
	)
	_add_label(
		"SPAWN | SHIFT SPRINT | F AIR DASH | Q/E FLIPS | V SLOW-MO CAM | H CONTROLS SHEET",
		Vector3(0.0, 3.1, 1.2),
		Color(0.18, 0.90, 1.0)
	)
	_add_label(
		"EXPRESSIONS (KEYS 1-5 | STAND STILL FOR RELAXED IDLE)",
		Vector3(7.5, 2.2, 4.0),
		Color(0.45, 0.95, 0.88)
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
	_add_label("1. RUN / SLIDE (C) / STRAFE LOCK (TAB)", Vector3(0.0, 2.8, -12.0))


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
	_add_label("2. SPRINT JUMP (SHIFT+SPACE) / F AIR DASH / Q-E FLIPS", Vector3(14.0, 2.8, -6.0))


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
		"Hurdle1", Vector3(4.5, 0.72, 0.34),
		Vector3(0.0, 0.36, -26.0), Color(0.95, 0.72, 0.29), root, 0.3
	)
	_add_block(
		"Hurdle2", Vector3(4.5, 0.95, 0.34),
		Vector3(0.0, 0.475, -31.5), Color(0.95, 0.72, 0.29), root, 0.3
	)
	_add_block(
		"Hurdle3", Vector3(4.5, 1.12, 0.34),
		Vector3(0.0, 0.56, -36.5), Color(0.95, 0.72, 0.29), root, 0.3
	)
	_add_block(
		"MantleDeck", Vector3(5.0, 1.5, 4.0),
		Vector3(0.0, 0.75, -43.5), Color(0.68, 0.72, 0.78), root
	)

	for cx: float in [-3.4, 3.4]:
		var crate := SCIFI_CRATE_SCENE.instantiate() as Node3D
		if crate:
			crate.position = Vector3(cx, 0.0, -39.5)
			root.add_child(crate)

	_add_label("4. AMBER VAULTS, SIDE VAULTS & CRATE MANTLE", Vector3(0.0, 2.5, -26.0))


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
	_add_label("5. LEDGE MANTLE STAIRCASE (SPACE NEAR EDGE)", Vector3(26.5, 3.3, -17.0))


func _build_station_wall_run_canyon() -> void:
	var root := Node3D.new()
	root.name = "Station6_DesignatedWallRun"
	add_child(root)

	_add_block(
		"CanyonLaunch", Vector3(4.2, 1.2, 4.0),
		Vector3(-28.6, 0.6, -14.5), Color(0.55, 0.60, 0.68), root
	)
	_add_block(
		"DesignatedWallL", Vector3(0.5, 4.8, 13.0),
		Vector3(-30.6, 2.5, -24.5), Color(0.48, 0.42, 0.66), root, 0.25, true, true
	)
	_add_block(
		"DesignatedWallR", Vector3(0.5, 4.8, 14.0),
		Vector3(-26.7, 2.8, -32.5), Color(0.48, 0.42, 0.66), root, 0.25, true, true
	)
	for si: int in range(8):
		var z_off: float = -19.0 - float(si) * 1.5
		_add_block(
			"SeamL_%d" % si, Vector3(0.06, 4.2, 0.10),
			Vector3(-30.32, 2.5, z_off), Color(0.18, 0.85, 0.78), root, 1.2, false
		)
		_add_block(
			"SeamR_%d" % si, Vector3(0.06, 4.2, 0.10),
			Vector3(-26.98, 2.8, z_off - 7.5), Color(0.18, 0.85, 0.78), root, 1.2, false
		)
	_add_block(
		"CanyonLanding", Vector3(5.6, 2.6, 5.5),
		Vector3(-28.6, 1.3, -44.0), Color(0.16, 0.88, 0.56), root, 0.35
	)
	_add_block(
		"NonRunnableWall", Vector3(0.5, 4.5, 10.0),
		Vector3(-36.5, 2.25, -24.0), Color(0.30, 0.32, 0.36), root, 0.0, true, false
	)
	_add_label(
		"6. PARALLEL WALL-RUN & WALL-LEAP CANYON (SPACE ACROSS)",
		Vector3(-28.6, 5.4, -20.0),
		Color(0.35, 0.96, 0.92)
	)
	_add_label("NON-RUNNABLE WALL (LAYER 1)", Vector3(-36.5, 5.0, -24.0), Color(0.75, 0.78, 0.82))


func _build_station_climb_tower() -> void:
	var root := Node3D.new()
	root.name = "Station7_ClimbAndWallLeapBack"
	add_child(root)

	_add_block(
		"ClimbApproachPad", Vector3(5.0, 0.12, 5.0),
		Vector3(0.0, 0.06, -51.0), Color(0.18, 0.85, 0.78), root, 0.3, false
	)
	_add_block(
		"ClimbTowerWall", Vector3(4.6, 9.2, 3.6),
		Vector3(0.0, 4.6, -57.8), Color(0.48, 0.42, 0.66), root, 0.15, true
	)
	for ri: int in range(15):
		_add_block(
			"ClimbRung_%d" % ri, Vector3(4.4, 0.08, 0.10),
			Vector3(0.0, 0.6 + float(ri) * 0.6, -55.94),
			Color(0.18, 0.88, 0.82), root, 1.35, false
		)
	_add_block(
		"WallLeapBackDeck", Vector3(5.0, 0.5, 4.0),
		Vector3(0.0, 4.2, -50.2), Color(0.16, 0.85, 0.68), root, 0.35, true
	)
	_add_block(
		"LeapDeckPillarL", Vector3(0.45, 4.0, 0.45),
		Vector3(-2.1, 2.0, -48.6), Color(0.42, 0.44, 0.52), root, 0.0, true
	)
	_add_block(
		"LeapDeckPillarR", Vector3(0.45, 4.0, 0.45),
		Vector3(2.1, 2.0, -48.6), Color(0.42, 0.44, 0.52), root, 0.0, true
	)
	_add_label(
		"7. LEDGE MANTLE & WALL REBOUND (SPACE NEAR LEDGE)",
		Vector3(0.0, 6.4, -55.2),
		Color(0.4, 0.96, 0.92)
	)


func _build_station_skydrop_rings() -> void:
	var root := Node3D.new()
	root.name = "Station8_SkyDropAndBulletTime"
	add_child(root)

	_add_block(
		"SkyBridge", Vector3(12.0, 0.5, 3.6),
		Vector3(8.2, 8.95, -57.8), Color(0.48, 0.42, 0.66), root, 0.15, true
	)
	_add_block(
		"SkyStepRamp", Vector3(4.0, 0.45, 4.8),
		Vector3(16.0, 10.1, -57.8), Color(0.95, 0.72, 0.29),
		root, 0.25, true, false, Vector3(0.0, 0.0, 22.0)
	)
	_add_block(
		"SkyDropDeck", Vector3(7.0, 0.6, 7.0),
		Vector3(20.5, 11.2, -57.8), Color(0.18, 0.85, 0.78), root, 0.35, true
	)
	_add_block(
		"RollImpactZone", Vector3(12.0, 0.12, 12.0),
		Vector3(20.5, 0.06, -71.0), Color(0.95, 0.72, 0.29), root, 0.45, true
	)

	var hoop_mesh := TorusMesh.new()
	hoop_mesh.inner_radius = 2.0
	hoop_mesh.outer_radius = 2.22
	hoop_mesh.rings = 24
	hoop_mesh.ring_segments = 8
	for hi: int in range(2):
		var hoop := MeshInstance3D.new()
		hoop.name = "AerialTrickRing_%d" % hi
		hoop.mesh = hoop_mesh
		hoop.material_override = _shared_cel_mat
		hoop.position = Vector3(20.5, 8.0 - float(hi) * 3.6, -65.5 - float(hi) * 4.2)
		hoop.rotation_degrees = Vector3(68.0, 0.0, 0.0)
		root.add_child(hoop)
		if DisplayServer.get_name() != "headless":
			hoop.set_instance_shader_parameter("instance_tint", Color(0.35, 0.96, 0.92))
			hoop.set_instance_shader_parameter("instance_emission", 1.8)

	_add_label(
		"8. SKY-DROP TRICKS (SPACE / Q / E / S+SPACE FLIPS | F DASH -> ROLL LAND)",
		Vector3(20.5, 12.8, -60.0),
		Color(1.0, 0.84, 0.38)
	)


func _build_station_echo_and_flow() -> void:
	var root := Node3D.new()
	root.name = "Station9_EchoAndFlow"
	add_child(root)

	# Narrow balance beam ("beam" group) & elevated swing bar ("flow_bar" group)
	var beam := _add_block(
		"BalanceBeam", Vector3(0.38, 0.25, 10.0),
		Vector3(44.0, 1.15, -14.0), Color(0.95, 0.72, 0.28), root, 0.25
	)
	var beam_body := beam.get_node_or_null("StaticBody3D")
	if not beam_body:
		for ch in beam.get_children():
			if ch is StaticBody3D:
				ch.add_to_group(&"beam")
	else:
		beam_body.add_to_group(&"beam")
	_add_block(
		"BeamPadStart", Vector3(3.0, 1.0, 3.0),
		Vector3(44.0, 0.5, -7.5), Color(0.46, 0.52, 0.62), root
	)
	_add_block(
		"BeamPadEnd", Vector3(3.0, 1.0, 3.0),
		Vector3(44.0, 0.5, -20.5), Color(0.46, 0.52, 0.62), root
	)
	var bar := _add_block(
		"SwingBar", Vector3(3.2, 0.16, 0.16),
		Vector3(44.0, 3.2, -26.0), Color(0.18, 0.90, 1.0), root, 1.4
	)
	for ch in bar.get_children():
		if ch is StaticBody3D:
			ch.add_to_group(&"flow_bar")

	# Echo Layer Bridge ("echo" group) — hold Left Ctrl to solidify
	_add_block(
		"EchoStartPad", Vector3(5.0, 2.4, 5.0),
		Vector3(44.0, 1.2, -35.0), Color(0.40, 0.44, 0.56), root
	)
	_add_block(
		"EchoEndPad", Vector3(5.0, 2.4, 5.0),
		Vector3(44.0, 1.2, -55.0), Color(0.40, 0.44, 0.56), root
	)
	var echo_bridge := _add_block(
		"EchoLayerBridge", Vector3(3.2, 0.35, 14.0),
		Vector3(44.0, 2.22, -45.0), Color(0.22, 0.96, 0.90), root, 0.8
	)
	echo_bridge.add_to_group(&"echo")
	for ch in echo_bridge.get_children():
		if ch is StaticBody3D:
			ch.collision_layer = 2
			ch.collision_mask = 0
			ch.add_to_group(&"echo")

	# Antigravity Low-G Field ("antigrav" group) — V fires Zero-G Echo Pulse
	_add_block(
		"LowGPadEnd", Vector3(6.0, 2.4, 6.0),
		Vector3(44.0, 1.2, -77.0), Color(0.24, 0.58, 0.96), root, 0.3
	)
	var field := Area3D.new()
	field.name = "AntigravField"
	field.position = Vector3(44.0, 6.5, -66.0)
	field.add_to_group(&"antigrav")
	field.set_meta("g", 0.25)
	var fcs := CollisionShape3D.new()
	var fbs := BoxShape3D.new()
	fbs.size = Vector3(9.0, 12.0, 18.0)
	fcs.shape = fbs
	field.add_child(fcs)
	var vis := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = fbs.size
	var vmat := StandardMaterial3D.new()
	vmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vmat.albedo_color = Color(0.28, 0.68, 1.0, 0.08)
	vm.material = vmat
	vis.mesh = vm
	field.add_child(vis)
	root.add_child(field)
	_add_label(
		"9. BALANCE BEAM / SWING BAR / ECHO BRIDGE (HOLD CTRL) / LOW-G (V PULSE)",
		Vector3(44.0, 4.6, -35.0),
		Color(0.26, 0.98, 0.92)
	)
