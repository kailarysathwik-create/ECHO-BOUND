class_name KaiDen
extends Node3D
## Kai's Den mounted directly inside Helios rooftops: Blender-authored loft interior,
## real hinged openable steel rooftop door, and 4 interactive stations.

const CelLib := preload("res://materials/cel_material_library.gd")
const SCIFI_CRATE_SCENE := preload("res://assets/props/scifi_crate/SciFiCrate.tscn")
const WORKSTATION_SCENE := preload("res://assets/environments/kais_den/loft_workstation_kit.glb")
const BED_SET_SCENE := preload("res://assets/environments/kais_den/loft_bed_set.glb")
const KITCHEN_SET_SCENE := preload("res://assets/environments/kais_den/loft_kitchen_set.glb")
const COURIER_CORNER_SCENE := preload("res://assets/environments/kais_den/loft_courier_corner.glb")
const COURIER_PACK_SCENE := preload("res://assets/characters/courier_pack.glb")

const INTEL_LOGS: Array[String] = [
	"SECTOR 04 LOG: Strange harmonic echoes recorded below CorpTower 4 around Sunset.",
	"TRANSIT WATCH: Automated Maglev loop active across Helios skyline. Rooftop access open.",
	"SIGNAL TRACE: Three Courier Beacons offline along the Commercial Plaza corridor.",
]
const CORKBOARD_NOTES: Array[String] = [
	"CLUE 1 OF 3: Resonance echoes match an unlogged sub-basement facility under Helios Core.",
	"CLUE 2 OF 3: Previous runner left rooftop markers heading North-East past CourierBlock 4.",
	"CLUE 3 OF 3: Skyway route connects Kai's Den, Commercial Office, and Helios Plaza.",
]

var _stations: Array[Dictionary] = []
var _loft_door_pos := Vector3(3.8, 0.9, 0.0)
var _near_loft_door: bool = false
var _door_open: bool = true
var _door_pivot: Node3D
var _door_collider: CollisionShape3D
var _door_tween: Tween
var _active_idx: int = -1
var _intel_idx: int = 0
var _clue_idx: int = 0
var _ring_mesh: TorusMesh
var _active_marker: MeshInstance3D


func build(
	box_fn: Callable,
	mat: ShaderMaterial,
	night_lamps: Array[MeshInstance3D],
) -> void:
	name = "Safehouse"
	_build_architecture_and_furniture(box_fn, mat, night_lamps)
	_register_interactables(box_fn, mat)


func _box(
	bname: String,
	size: Vector3,
	pos: Vector3,
	color: Color,
	box_fn: Callable,
	mat: ShaderMaterial,
	emit: float = 0.0,
	with_col: bool = false,
) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = bname
	inst.mesh = box_fn.call(size)
	inst.position = pos
	inst.material_override = mat
	if with_col:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		col.shape = bs
		body.add_child(col)
		inst.add_child(body)
	add_child(inst)
	if DisplayServer.get_name() != "headless":
		inst.set_instance_shader_parameter("instance_tint", color)
		inst.set_instance_shader_parameter("instance_emission", emit)
	return inst


func _mount_glb(
	scene: PackedScene, node_name: String, pos: Vector3, rot_y: float, emissive: float = 1.25
) -> void:
	if not scene:
		return
	var inst := scene.instantiate() as Node3D
	if not inst:
		return
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	CelLib.apply_sculta_cel(inst, Color.WHITE, emissive)
	add_child(inst)


func _build_architecture_and_furniture(
	box_fn: Callable, mat: ShaderMaterial, night_lamps: Array[MeshInstance3D]
) -> void:
	var wall_col := Color(0.84, 0.87, 0.93)
	var roof_col := Color(0.68, 0.72, 0.80)
	var steel := Color(0.24, 0.28, 0.35)
	var accent := Color(0.14, 0.88, 1.0)
	var wood := Color(0.42, 0.27, 0.16)

	# Structural shell: West wall solid & climbable (DenWall3), North window slit, East open doorway
	_box(
		"DenWall1N", Vector3(2.1, 4.0, 0.5), Vector3(-2.95, 2.0, -4.0),
		wall_col, box_fn, mat, 0.0, true
	)
	_box(
		"DenWall1E", Vector3(2.1, 4.0, 0.5), Vector3(2.95, 2.0, -4.0),
		wall_col, box_fn, mat, 0.0, true
	)
	_box(
		"DenWall1Sill", Vector3(3.8, 1.05, 0.5), Vector3(0.0, 0.525, -4.0),
		wall_col, box_fn, mat, 0.0, true
	)
	_box(
		"DenWall1Top", Vector3(3.8, 0.95, 0.5), Vector3(0.0, 3.525, -4.0),
		wall_col, box_fn, mat, 0.0, true
	)
	_box("DenWall2", Vector3(8.0, 4.0, 0.5), Vector3(0.0, 2.0, 4.0), wall_col, box_fn, mat, 0.0, true)
	_box("DenWall3", Vector3(0.5, 4.0, 8.0), Vector3(-4.0, 2.0, 0.0), wall_col, box_fn, mat, 0.0, true)
	_box(
		"DenDoorN", Vector3(0.5, 4.0, 2.9), Vector3(4.0, 2.0, -2.55),
		wall_col, box_fn, mat, 0.0, true
	)
	_box("DenDoorS", Vector3(0.5, 4.0, 2.9), Vector3(4.0, 2.0, 2.55), wall_col, box_fn, mat, 0.0, true)
	_box(
		"DenDoorTop", Vector3(0.5, 1.4, 2.2), Vector3(4.0, 3.3, 0.0),
		wall_col, box_fn, mat, 0.0, true
	)
	_box("DenRoof", Vector3(8.6, 0.5, 8.6), Vector3(0.0, 4.25, 0.0), roof_col, box_fn, mat, 0.0, true)
	_box("PatioAwning", Vector3(2.4, 0.22, 4.6), Vector3(5.0, 3.25, 0.0), wood, box_fn, mat)
	_box("DenThreshold", Vector3(0.7, 0.06, 2.2), Vector3(4.0, 0.03, 0.0), steel, box_fn, mat)

	# Hinged Openable Rooftop Steel Door (swings cleanly outward onto patio)
	_build_hinged_door(box_fn, mat, steel, accent)

	# Ceiling light bar & patio keypad beacon
	var strip := _box(
		"DenLightStrip", Vector3(4.8, 0.12, 0.35), Vector3(0.0, 3.9, 0.0), Color(0.95, 0.96, 1.0),
		box_fn, mat, 1.8
	)
	night_lamps.append(strip)
	var keypad := _box(
		"DoorKeypadGlow", Vector3(0.12, 0.26, 0.18), Vector3(4.32, 1.38, -1.45),
		accent, box_fn, mat, 1.9
	)
	night_lamps.append(keypad)

	# Real Blender-authored Kai's Den loft furniture inside the rooftop shell
	_mount_glb(WORKSTATION_SCENE, "RooftopWorkstation", Vector3(-2.65, 0.0, -2.1), 0.0, 1.35)
	_mount_glb(BED_SET_SCENE, "RooftopBedSet", Vector3(1.65, 0.0, 2.45), 180.0, 1.15)
	_mount_glb(KITCHEN_SET_SCENE, "RooftopKitchenSet", Vector3(-2.1, 0.0, 3.15), -90.0, 1.15)
	_mount_glb(COURIER_CORNER_SCENE, "RooftopCourierCorner", Vector3(3.25, 0.0, -2.3), 0.0, 1.15)
	_mount_glb(COURIER_PACK_SCENE, "RooftopCourierPack", Vector3(3.2, 1.62, -2.65), 90.0, 1.35)

	# Compact interior floor rug + case investigation corkboard on West wall
	_box(
		"DenRug", Vector3(3.8, 0.04, 3.8), Vector3(0.2, 0.02, 0.0),
		Color(0.20, 0.26, 0.36), box_fn, mat
	)
	_box("CorkboardFrame", Vector3(0.14, 1.6, 2.4), Vector3(-3.68, 2.0, 0.1), wood, box_fn, mat)
	_box(
		"CorkNote1", Vector3(0.06, 0.42, 0.5), Vector3(-3.58, 2.25, -0.55),
		Color(0.98, 0.88, 0.42), box_fn, mat, 0.5
	)
	_box("CorkNote2", Vector3(0.06, 0.45, 0.55), Vector3(-3.58, 1.75, 0.15), accent, box_fn, mat, 0.8)
	_box(
		"CorkNote3", Vector3(0.06, 0.38, 0.46), Vector3(-3.58, 2.15, 0.78),
		Color(0.95, 0.35, 0.45), box_fn, mat, 0.6
	)

	var crate := SCIFI_CRATE_SCENE.instantiate() as Node3D
	if crate:
		crate.position = Vector3(5.5, 0.0, 3.2)
		add_child(crate)


func _build_hinged_door(
	box_fn: Callable, mat: ShaderMaterial, steel: Color, accent: Color
) -> void:
	_door_pivot = Node3D.new()
	_door_pivot.name = "DenDoorPivot"
	_door_pivot.position = Vector3(4.0, 0.0, -1.08)
	_door_pivot.rotation_degrees.y = 105.0 if _door_open else 0.0
	add_child(_door_pivot)

	var leaf := MeshInstance3D.new()
	leaf.name = "DenDoorLeaf"
	leaf.mesh = box_fn.call(Vector3(0.14, 2.52, 2.12))
	leaf.position = Vector3(0.0, 1.28, 1.06)
	leaf.material_override = mat
	if DisplayServer.get_name() != "headless":
		leaf.set_instance_shader_parameter("instance_tint", steel)
	_door_pivot.add_child(leaf)

	var strip := MeshInstance3D.new()
	strip.mesh = box_fn.call(Vector3(0.18, 0.12, 0.65))
	strip.position = Vector3(0.0, 1.48, 1.65)
	strip.material_override = mat
	if DisplayServer.get_name() != "headless":
		strip.set_instance_shader_parameter("instance_tint", accent)
		strip.set_instance_shader_parameter("instance_emission", 1.8)
	_door_pivot.add_child(strip)

	var body := StaticBody3D.new()
	body.name = "DenDoorBody"
	_door_collider = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.16, 2.52, 2.12)
	_door_collider.shape = bs
	_door_collider.position = Vector3(0.0, 1.28, 1.06)
	_door_collider.disabled = _door_open
	body.add_child(_door_collider)
	_door_pivot.add_child(body)


func set_door_open(open_state: bool) -> void:
	if _door_open == open_state or not _door_pivot:
		return
	_door_open = open_state
	if _door_collider:
		_door_collider.disabled = open_state
	if _door_tween:
		_door_tween.kill()
	var target_deg: float = 105.0 if open_state else 0.0
	if DisplayServer.get_name() == "headless":
		_door_pivot.rotation_degrees.y = target_deg
	else:
		_door_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_door_tween.tween_property(_door_pivot, "rotation_degrees:y", target_deg, 0.45)
	var sm := get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("play_sfx"):
		sm.call("play_sfx", "beacon" if open_state else "ui", -6.0)


func _register_interactables(box_fn: Callable, mat: ShaderMaterial) -> void:
	_stations = [
		{
			"id": "terminal",
			"pos": Vector3(-2.15, 1.0, -1.65),
			"prompt": "[E / G / X] Check Helios Terminal",
		},
		{
			"id": "corkboard",
			"pos": Vector3(-2.85, 1.0, 0.1),
			"prompt": "[E / G / X] Inspect Case Corkboard",
		},
		{
			"id": "bunk",
			"pos": Vector3(1.4, 1.0, 1.5),
			"prompt": "[E / G / X] Rest & Shift Time (+6h + Full HP)",
		},
		{
			"id": "workbench",
			"pos": Vector3(2.55, 1.0, -1.95),
			"prompt": "[E / G / X] Tune Echo Visor & Restore HP",
		},
	]
	if DisplayServer.get_name() != "headless":
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.5
		_ring_mesh.outer_radius = 0.62
		_active_marker = _box(
			"DenFocusCue", Vector3(0.32, 0.32, 0.32), Vector3.ZERO,
			Color(0.25, 0.96, 0.92), box_fn, mat, 2.0
		)
		_active_marker.visible = false


func _process(delta: float) -> void:
	var players := get_tree().get_nodes_in_group(&"player")
	if players.is_empty():
		return
	var player := players[0] as Player
	if not player or not is_instance_valid(player):
		return

	var hud := get_tree().get_first_node_in_group(&"player_hud")
	var best_idx: int = -1
	var best_dist: float = 2.5
	for si in _stations.size():
		var w_pos: Vector3 = to_global(_stations[si]["pos"] as Vector3)
		var d: float = player.global_position.distance_to(w_pos)
		if d < best_dist:
			best_dist = d
			best_idx = si

	_active_idx = best_idx
	var door_dist: float = player.global_position.distance_to(to_global(_loft_door_pos))
	_near_loft_door = _active_idx < 0 and door_dist < 2.6
	if _active_marker:
		_active_marker.visible = _active_idx >= 0
		if _active_idx >= 0:
			_active_marker.position = (_stations[_active_idx]["pos"] as Vector3) + Vector3(0, 0.9, 0)
			_active_marker.rotate_y(delta * 2.4)

	if hud:
		if _active_idx >= 0:
			hud.show_interact_prompt(str(_stations[_active_idx]["prompt"]))
		elif _near_loft_door:
			var door_lbl: String = "Close Door" if _door_open else "Open Door"
			hud.show_interact_prompt("[E / G / X] %s  •  [F] Enter Loft View" % door_lbl)
		elif hud.has_method("hide_interact_prompt"):
			hud.hide_interact_prompt()


func _unhandled_input(event: InputEvent) -> void:
	var is_e: bool = (
		event is InputEventKey and event.is_pressed() and not event.is_echo()
		and (event as InputEventKey).physical_keycode == KEY_E
	)
	var is_f: bool = (
		event is InputEventKey and event.is_pressed() and not event.is_echo()
		and (event as InputEventKey).physical_keycode == KEY_F
	)
	if _near_loft_door:
		if is_f:
			get_tree().call_deferred("change_scene_to_file", "res://levels/apartment/KaiApartment.tscn")
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("pk_interact") or is_e:
			set_door_open(not _door_open)
			get_viewport().set_input_as_handled()
			return
	if _active_idx < 0:
		return
	var triggered: bool = event.is_action_pressed("pk_interact") or is_e
	if not triggered:
		var players := get_tree().get_nodes_in_group(&"player")
		if not players.is_empty() and (players[0] as Player).is_on_floor():
			triggered = event.is_action_pressed("pk_air_dash")
	if triggered:
		_trigger_station(str(_stations[_active_idx]["id"]))
		get_viewport().set_input_as_handled()


func _trigger_station(sid: String) -> void:
	var hud := get_tree().get_first_node_in_group(&"player_hud")
	var players := get_tree().get_nodes_in_group(&"player")
	var player := players[0] as Player if not players.is_empty() else null
	match sid:
		"terminal":
			var msg: String = INTEL_LOGS[_intel_idx % INTEL_LOGS.size()]
			_intel_idx += 1
			if hud:
				var log_num: int = ((_intel_idx - 1) % INTEL_LOGS.size()) + 1
				hud.show_lore_card(
					"WORKSTATION LOG %d / %d" % [log_num, INTEL_LOGS.size()], msg
				)
		"corkboard":
			var note: String = CORKBOARD_NOTES[_clue_idx % CORKBOARD_NOTES.size()]
			_clue_idx += 1
			if hud:
				hud.show_lore_card("CASE BOARD — CITY NOTES", note)
		"bunk":
			var cycles := get_tree().get_nodes_in_group(&"day_night_cycle")
			if not cycles.is_empty() and cycles[0].has_method("advance_hours"):
				cycles[0].advance_hours(6.0)
			if player and player._health:
				player._health.heal(100.0)
			if hud:
				hud.show_lore_card(
					"RESTED IN KAI'S DEN",
					"Time shifted +6 hours and stamina & health restored.", 3.8
				)
		"workbench":
			if player and player._health:
				player._health.heal(100.0)
				if player._vfx:
					player._vfx.spawn_ring(player.global_position + Vector3.UP * 0.2, Color(0.25, 0.96, 0.92))
			if hud:
				hud.show_lore_card("ECHO GEAR WORKBENCH", "Visor resonance synced and pack tuned.", 3.8)
		"apartment":
			get_tree().call_deferred("change_scene_to_file", "res://levels/apartment/KaiApartment.tscn")
