class_name KaiDen
extends Node3D
## Interactive Kai's Den Sanctuary atop CourierSpawn: furnished interior + 4 working interactables.

const SCIFI_CRATE_SCENE := preload("res://assets/props/scifi_crate/SciFiCrate.tscn")

const INTEL_LOGS: Array[String] = [
	"SECTOR 04 LOG: Strange harmonic echoes recorded below CorpTower 4 around Sunset.",
	"TRANSIT WATCH: Automated Maglev loop active across Helios skyline — rooftop access open.",
	"SIGNAL TRACE: Three Courier Beacons offline along the Commercial Plaza corridor.",
]
const CORKBOARD_NOTES: Array[String] = [
	"CLUE 1/3: Resonance echoes match an unlogged sub-basement facility under Helios Core.",
	"CLUE 2/3: Previous runner left rooftop markers heading North-East past CourierBlock 4.",
	"CLUE 3/3: Skyway route connects Kai's Den -> Commercial Office -> Helios Plaza.",
]

var _stations: Array[Dictionary] = []
var _loft_door_pos := Vector3(3.8, 0.8, 0.0)
var _near_loft_door: bool = false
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


func _build_architecture_and_furniture(
	box_fn: Callable, mat: ShaderMaterial, night_lamps: Array[MeshInstance3D]
) -> void:
	var wall_col := Color(0.90, 0.92, 0.96)
	var roof_col := Color(0.78, 0.82, 0.88)
	var accent := Color(0.14, 0.88, 1.0)
	var wood := Color(0.46, 0.30, 0.18)

	# Structural shell with framed East doorway facing Spawn patio
	_box("DenWall1", Vector3(8, 4, 0.5), Vector3(0, 2, -4), wall_col, box_fn, mat, 0.0, true)
	_box("DenWall2", Vector3(8, 4, 0.5), Vector3(0, 2, 4), wall_col, box_fn, mat, 0.0, true)
	_box("DenWall3", Vector3(0.5, 4, 8), Vector3(-4, 2, 0), wall_col, box_fn, mat, 0.0, true)
	_box("DenDoorN", Vector3(0.5, 4, 2.2), Vector3(4, 2, -2.9), wall_col, box_fn, mat, 0.0, true)
	_box("DenDoorS", Vector3(0.5, 4, 2.2), Vector3(4, 2, 2.9), wall_col, box_fn, mat, 0.0, true)
	_box("DenDoorTop", Vector3(0.5, 1.2, 3.8), Vector3(4, 3.4, 0), wall_col, box_fn, mat, 0.0, true)
	_box("DenRoof", Vector3(8.6, 0.5, 8.6), Vector3(0, 4.25, 0), roof_col, box_fn, mat, 0.0, true)
	_box("PatioAwning", Vector3(2.4, 0.25, 4.8), Vector3(5.0, 3.3, 0), wood, box_fn, mat)

	# Interior floor rug + warm ceiling light strip + OmniLight
	_box(
		"DenRug", Vector3(4.2, 0.05, 4.6), Vector3(0.2, 0.04, 0.2),
		Color(0.20, 0.26, 0.36), box_fn, mat
	)
	var strip := _box(
		"DenLightStrip", Vector3(5.0, 0.12, 0.35), Vector3(0, 3.9, 0), Color(0.95, 0.96, 1.0),
		box_fn, mat, 1.8
	)
	night_lamps.append(strip)
	if DisplayServer.get_name() != "headless":
		var den_light := OmniLight3D.new()
		den_light.light_color = Color(0.84, 0.92, 1.0)
		den_light.light_energy = 0.95
		den_light.omni_range = 7.5
		den_light.position = Vector3(0, 3.4, 0)
		add_child(den_light)

	# Hacker Terminal Desk + 3 glowing monitors
	_box(
		"HackerDesk", Vector3(3.2, 1.0, 1.4), Vector3(-2.0, 0.5, -3.0),
		Color(0.14, 0.16, 0.22), box_fn, mat, 0.0, true
	)
	night_lamps.append(_box(
		"Monitor1", Vector3(0.95, 0.6, 0.08), Vector3(-2.8, 1.4, -3.3),
		accent, box_fn, mat, 1.7
	))
	night_lamps.append(_box(
		"Monitor2", Vector3(1.1, 0.68, 0.08), Vector3(-1.8, 1.45, -3.3),
		accent, box_fn, mat, 1.7
	))
	night_lamps.append(_box(
		"Monitor3", Vector3(0.8, 0.55, 0.08), Vector3(-0.85, 1.38, -3.2),
		Color(0.95, 0.62, 0.22), box_fn, mat, 1.5
	))

	# Case Investigation Corkboard on West wall
	_box("CorkboardFrame", Vector3(0.14, 1.8, 3.0), Vector3(-3.68, 2.0, 0.0), wood, box_fn, mat)
	_box(
		"CorkNote1", Vector3(0.06, 0.45, 0.55), Vector3(-3.58, 2.3, -0.7),
		Color(0.98, 0.88, 0.42), box_fn, mat, 0.5
	)
	_box("CorkNote2", Vector3(0.06, 0.50, 0.60), Vector3(-3.58, 1.8, 0.1), accent, box_fn, mat, 0.8)
	_box(
		"CorkNote3", Vector3(0.06, 0.42, 0.50), Vector3(-3.58, 2.25, 0.85),
		Color(0.95, 0.35, 0.45), box_fn, mat, 0.6
	)

	# Sleeper Bunk + Pillow
	_box(
		"BedFrame", Vector3(2.0, 0.4, 3.8), Vector3(2.4, 0.2, 1.6),
		Color(0.20, 0.22, 0.28), box_fn, mat, 0.0, true
	)
	_box(
		"Mattress", Vector3(1.8, 0.22, 3.6), Vector3(2.4, 0.5, 1.6),
		Color(0.58, 0.16, 0.20), box_fn, mat
	)
	_box(
		"Pillow", Vector3(1.4, 0.16, 0.7), Vector3(2.4, 0.66, 3.0),
		Color(0.90, 0.92, 0.96), box_fn, mat
	)

	# Gear Workbench + Visor Prop + Server Rack + Patio Lantern
	_box(
		"GearBench", Vector3(2.4, 0.95, 1.1), Vector3(0.8, 0.475, -3.2),
		Color(0.24, 0.26, 0.32), box_fn, mat, 0.0, true
	)
	_box("VisorDisplay", Vector3(0.35, 0.25, 0.35), Vector3(0.8, 1.12, -3.2), accent, box_fn, mat, 1.6)
	_box(
		"ServerRack", Vector3(1.4, 3.4, 1.4), Vector3(-2.6, 1.7, 2.6),
		Color(0.09, 0.10, 0.14), box_fn, mat, 0.0, true
	)
	for i in range(5):
		night_lamps.append(_box(
			"ServerLight%d" % i, Vector3(1.1, 0.1, 0.1),
			Vector3(-2.5, 0.5 + float(i) * 0.6, 3.35), Color(0.0, 1.0, 0.55), box_fn, mat, 2.0
		))

	var crate := SCIFI_CRATE_SCENE.instantiate() as Node3D
	if crate:
		crate.position = Vector3(5.5, 0.0, 3.2)
		add_child(crate)


func _register_interactables(box_fn: Callable, mat: ShaderMaterial) -> void:
	_stations = [
		{
			"id": "terminal",
			"pos": Vector3(-2.0, 1.0, -2.0),
			"prompt": "[G / X] Check Helios Terminal",
		},
		{
			"id": "corkboard",
			"pos": Vector3(-2.6, 1.0, 0.0),
			"prompt": "[G / X] Inspect Case Corkboard",
		},
		{
			"id": "bunk",
			"pos": Vector3(1.4, 1.0, 1.6),
			"prompt": "[G / X] Rest & Shift Time (+6h + Full HP)",
		},
		{
			"id": "workbench",
			"pos": Vector3(0.8, 1.0, -2.1),
			"prompt": "[G / X] Tune Echo Visor & Restore HP",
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
	var best_dist: float = 2.6
	for si in _stations.size():
		var w_pos: Vector3 = to_global(_stations[si]["pos"] as Vector3)
		var d: float = player.global_position.distance_to(w_pos)
		if d < best_dist:
			best_dist = d
			best_idx = si

	_active_idx = best_idx
	var door_dist: float = player.global_position.distance_to(to_global(_loft_door_pos))
	_near_loft_door = _active_idx < 0 and door_dist < 2.2
	if _active_marker:
		_active_marker.visible = _active_idx >= 0
		if _active_idx >= 0:
			_active_marker.position = (_stations[_active_idx]["pos"] as Vector3) + Vector3(0, 0.9, 0)
			_active_marker.rotate_y(delta * 2.4)

	if hud:
		if _active_idx >= 0:
			hud.show_interact_prompt(str(_stations[_active_idx]["prompt"]))
		elif _near_loft_door:
			hud.show_interact_prompt("[G / X] Enter Kai's Loft Interior (Phase F)")
		elif hud.has_method("hide_interact_prompt"):
			hud.hide_interact_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if _near_loft_door and event.is_action_pressed("pk_interact"):
		get_tree().call_deferred("change_scene_to_file", "res://levels/apartment/KaiApartment.tscn")
		get_viewport().set_input_as_handled()
		return
	if _active_idx < 0:
		return
	var triggered: bool = event.is_action_pressed("pk_interact")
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
					"HACKER TERMINAL // LOG %d/%d" % [log_num, INTEL_LOGS.size()], msg
				)
		"corkboard":
			var note: String = CORKBOARD_NOTES[_clue_idx % CORKBOARD_NOTES.size()]
			_clue_idx += 1
			if hud:
				hud.show_lore_card("CASE CORKBOARD // MYSTERY ARCHIVE", note)
		"bunk":
			var cycles := get_tree().get_nodes_in_group(&"day_night_cycle")
			if not cycles.is_empty() and cycles[0].has_method("advance_hours"):
				cycles[0].advance_hours(6.0)
			if player and player._health:
				player._health.heal(100.0)
			if hud:
				hud.show_lore_card(
					"RESTED IN KAI'S DEN",
					"Time shifted +6 hours & stamina/health fully restored.", 3.8
				)
		"workbench":
			if player and player._health:
				player._health.heal(100.0)
				if player._vfx:
					player._vfx.spawn_ring(player.global_position + Vector3.UP * 0.2, Color(0.25, 0.96, 0.92))
			if hud:
				hud.show_lore_card("ECHO GEAR WORKBENCH", "Visor resonance synced & runner pack tuned.", 3.8)
		"apartment":
			get_tree().call_deferred("change_scene_to_file", "res://levels/apartment/KaiApartment.tscn")
