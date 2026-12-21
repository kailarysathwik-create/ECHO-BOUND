extends Node3D
## Courier Delivery loop across Helios City:
## Act II runs the Central Core route; Free Roam cycles 3 district contracts with credits.

const GAME_SCENE: String = "res://levels/vertical_slice/VerticalSliceLevel.tscn"
const MISSION_ID: String = "central_core_delivery"
const OBJECTIVES: PackedStringArray = [
	"PICK UP THE PARCEL",
	"TAKE THE RAMP",
	"CROSS THE ROOFTOP",
	"DELIVER TO CENTRAL PLAZA",
]
const CHECKPOINTS: Array[Vector3] = [
	Vector3(10.0, 0.1, -26.0),
	Vector3(-4.0, 3.6, -20.0),
	Vector3(-20.0, 7.1, -20.0),
	Vector3(0.0, 0.1, 5.0),
]
const REACH_RADII: Array[float] = [3.2, 2.8, 3.4, 3.6]

const CONTRACTS: Array = [
	{
		"title": "CENTRAL CORE EXPRESS",
		"reward": 120,
		"par": 45.0,
		"fragile": false,
		"objectives": [
			"PICK UP DISPATCH PARCEL",
			"TAKE THE CENTRAL RAMP",
			"CROSS BUILDING A ROOF",
			"DROP AT CENTRAL PLAZA",
		],
		"points": [
			Vector3(10.0, 0.1, -26.0),
			Vector3(-4.0, 3.6, -20.0),
			Vector3(-20.0, 7.1, -20.0),
			Vector3(0.0, 0.1, 5.0),
		],
	},
	{
		"title": "RESIDENTIAL SKYLINE RUN",
		"reward": 180,
		"par": 65.0,
		"fragile": false,
		"objectives": [
			"COLLECT FROM KAI'S LOFT PATIO",
			"CLIMB RESIDENTIAL RAMP",
			"CROSS WEST SKYWALK",
			"DROP AT SOUTH HARBOR GATE",
		],
		"points": [
			Vector3(2.2, 0.1, -34.0),
			Vector3(-50.5, 12.1, -38.5),
			Vector3(-58.0, 14.5, -3.0),
			Vector3(0.0, 0.1, 88.0),
		],
	},
	{
		"title": "HARBOR & TOWERS HAUL",
		"reward": 240,
		"par": 85.0,
		"fragile": false,
		"objectives": [
			"PICK UP DOCK CARGO",
			"ASCEND HARBOR WAREHOUSE",
			"HEAD TO CORPORATE PODIUM",
			"DELIVER AT TOWER DECK",
		],
		"points": [
			Vector3(-6.0, 0.1, 96.0),
			Vector3(18.0, 12.1, 118.0),
			Vector3(78.0, 2.2, -48.0),
			Vector3(62.0, 28.2, -48.0),
		],
	},
	{
		"title": "FRAGILE RELAY — SPIRE EDGE",
		"reward": 320,
		"par": 75.0,
		"fragile": true,
		"objectives": [
			"PICK UP FRAGILE RELAY CASE",
			"CROSS WEST ECHO BRIDGE",
			"THREAD CORPORATE ATRIUM",
			"DELIVER INTACT TO SKYWAY",
		],
		"points": [
			Vector3(10.0, 0.1, -26.0),
			Vector3(-40.5, 11.4, 0.0),
			Vector3(78.0, 2.2, -48.0),
			Vector3(79.0, 28.5, -34.0),
		],
	},
]

const DispatchUIScript := preload("res://ui/courier_dispatch_ui.gd")

@export var free_roam_contracts: bool = false

var _player: CharacterBody3D
var _city: Node3D
var _step: int = 0
var _contract_idx: int = 0
var _contract_time: float = 0.0
var _cargo_integrity: float = 100.0
var _dispatch_ui: CanvasLayer
var _marker: Node3D
var _ring: MeshInstance3D
var _label: Label3D
var _ping: AudioStreamPlayer
var _elapsed: float = 0.0
var _finished: bool = false
var _transition_queued: bool = false


func _cur_objectives() -> Array:
	if free_roam_contracts:
		return CONTRACTS[_contract_idx % CONTRACTS.size()]["objectives"]
	return Array(OBJECTIVES)


func _cur_points() -> Array:
	if free_roam_contracts:
		return CONTRACTS[_contract_idx % CONTRACTS.size()]["points"]
	return CHECKPOINTS


func _cur_radius(idx: int) -> float:
	if free_roam_contracts:
		return 3.8
	return REACH_RADII[clampi(idx, 0, REACH_RADII.size() - 1)]


func setup(player: CharacterBody3D, city: Node3D) -> void:
	_player = player
	_city = city
	var game_manager: Node = get_node_or_null("/root/GameManager")
	if (
		not free_roam_contracts
		and game_manager and bool(game_manager.get("has_active_save"))
		and not bool(game_manager.get("chapter_session"))
		and str(game_manager.get("saved_scene")) == GAME_SCENE
		and (
			bool(game_manager.get("pending_restore_save"))
			or game_manager.is_campaign_stage(game_manager.CampaignStage.CITY)
		)
	):
		if str(game_manager.get("saved_mission_id")) == MISSION_ID:
			_step = clampi(int(game_manager.get("saved_mission_step")), 0, CHECKPOINTS.size())
		_finished = _step >= CHECKPOINTS.size()
	_create_waypoint()
	_create_ping()
	if free_roam_contracts:
		_dispatch_ui = DispatchUIScript.new()
		_dispatch_ui.name = "CourierDispatchUI"
		add_child(_dispatch_ui)
		_dispatch_ui.connect("contract_selected", select_contract)
		_dispatch_ui.connect("closed", _on_dispatch_closed)
	_update_hud()


func open_dispatch_board() -> void:
	if not _dispatch_ui:
		return
	if _player:
		_player.set_physics_process(false)
	_dispatch_ui.call("open_board", CONTRACTS, _contract_idx)


func _on_dispatch_closed() -> void:
	if is_instance_valid(_player):
		_player.set_physics_process(true)


func select_contract(index: int) -> void:
	_contract_idx = clampi(index, 0, CONTRACTS.size() - 1)
	_step = 0
	_contract_time = 0.0
	_cargo_integrity = 100.0
	_finished = false
	_refresh_marker()
	_update_hud()
	if _city and _city.has_method("say"):
		_city.call("say", "Active Contract: %s" % str(CONTRACTS[_contract_idx]["title"]), 3.5)


func apply_cargo_shock(amount: float) -> void:
	if not free_roam_contracts or _finished:
		return
	if not bool(CONTRACTS[_contract_idx % CONTRACTS.size()].get("fragile", false)):
		return
	_cargo_integrity = maxf(0.0, _cargo_integrity - amount * 1.4)
	if _city and _city.has_method("say"):
		_city.call("say", "Fragile cargo jolted — Integrity %d%%" % int(round(_cargo_integrity)), 2.2)


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	_elapsed += delta
	if not _finished:
		_contract_time += delta
	var pts: Array = _cur_points()
	if _marker and not _finished and _step < pts.size():
		var target: Vector3 = pts[_step] as Vector3
		_marker.position = target + Vector3.UP * (0.45 + sin(_elapsed * 2.2) * 0.12)
		_marker.rotation.y = _elapsed * 0.65
		var distance: float = _player.global_position.distance_to(target)
		_update_hud(distance)
		if distance <= _cur_radius(_step):
			_complete_step()
	elif _finished and not free_roam_contracts:
		_update_hud(0.0)
		_queue_story_transition()


func _create_waypoint() -> void:
	_marker = Node3D.new()
	_marker.name = "DeliveryWaypoint"
	_marker.visible = not _finished
	add_child(_marker)
	var beacon := MeshInstance3D.new()
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.045
	beam_mesh.bottom_radius = 0.12
	beam_mesh.height = 3.2
	beam_mesh.radial_segments = 8
	beacon.mesh = beam_mesh
	var beam_material := StandardMaterial3D.new()
	beam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_material.albedo_color = Color(0.12, 0.84, 1.0, 0.34)
	beam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_material.emission_enabled = true
	beam_material.emission = Color(0.04, 0.65, 1.0)
	beam_material.emission_energy_multiplier = 2.0
	beacon.material_override = beam_material
	beacon.position.y = 1.4
	_marker.add_child(beacon)
	_ring = MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.9
	ring_mesh.outer_radius = 1.12
	ring_mesh.rings = 12
	ring_mesh.ring_segments = 20
	_ring.mesh = ring_mesh
	_ring.rotation.x = PI * 0.5
	var ring_material := StandardMaterial3D.new()
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.albedo_color = Color(0.1, 0.82, 1.0)
	ring_material.emission_enabled = true
	ring_material.emission = Color(0.05, 0.65, 1.0)
	ring_material.emission_energy_multiplier = 3.0
	_ring.material_override = ring_material
	_marker.add_child(_ring)
	_label = Label3D.new()
	_label.font_size = 48
	_label.pixel_size = 0.005
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.modulate = Color(0.74, 0.96, 1.0)
	_label.outline_size = 8
	_label.outline_modulate = Color(0.06, 0.08, 0.15)
	_label.position.y = 2.25
	_marker.add_child(_label)
	_refresh_marker()


func _create_ping() -> void:
	var sample_rate: int = 22050
	var sample_count: int = 3308
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	for sample_index: int in sample_count:
		var time: float = float(sample_index) / float(sample_rate)
		var envelope: float = exp(-time * 7.0)
		var tone: float = sin(TAU * 880.0 * time) * envelope * 0.15
		samples.encode_s16(sample_index * 2, int(tone * 32767.0))
	stream.data = samples
	_ping = AudioStreamPlayer.new()
	_ping.stream = stream
	_ping.volume_db = -7.0
	_ping.bus = "UI" if AudioServer.get_bus_index("UI") >= 0 else "Master"
	add_child(_ping)


func _complete_step() -> void:
	var pts: Array = _cur_points()
	var objs: Array = _cur_objectives()
	if _finished or _step >= pts.size():
		return
	_step += 1
	if _ping and DisplayServer.get_name() != "headless":
		_ping.play()
	if _step >= pts.size():
		var gm := get_node_or_null("/root/GameManager")
		var reward: int = 120
		var c_title: String = "CENTRAL CORE EXPRESS"
		if free_roam_contracts:
			var contract: Dictionary = CONTRACTS[_contract_idx % CONTRACTS.size()]
			c_title = str(contract["title"])
			reward = int(contract["reward"])
			if _contract_time <= float(contract["par"]):
				reward += 60
			if bool(contract.get("fragile", false)) and _cargo_integrity >= 80.0:
				reward += 80
		if gm and gm.has_method("record_delivery_completion"):
			gm.call("record_delivery_completion", reward, c_title, _contract_time)
		var sm := get_node_or_null("/root/SoundManager")
		if sm and sm.has_method("play_sfx"):
			sm.call("play_sfx", "delivery_complete", -4.0)
		if free_roam_contracts:
			_contract_idx = (_contract_idx + 1) % CONTRACTS.size()
			_step = 0
			_contract_time = 0.0
			_cargo_integrity = 100.0
			if _city and _city.has_method("say"):
				var next_t: String = str(CONTRACTS[_contract_idx]["title"])
				_city.call(
					"say",
					"%s complete (+%d Cr). Next contract: %s" % [c_title, reward, next_t],
					4.5
				)
			_refresh_marker()
			_update_hud()
			return
		_finished = true
		_marker.visible = false
		var continue_story: bool = gm != null and gm.is_campaign_stage(gm.CampaignStage.CITY)
		if _city and _city.has_method("say"):
			var message: String = "Delivery complete (+%d Cr). Rooftop route cleared." % reward
			if continue_story:
				message = "Delivery complete (+%d Cr). An urgent signal is coming from Sector-07." % reward
			_city.call("say", message, 4.0)
		_save_progress(pts.back() as Vector3)
		if continue_story:
			_queue_story_transition()
	else:
		_player.set("_spawn_position", _player.global_position + Vector3.UP * 0.2)
		if _city:
			_city.set("spawn", _player.global_position + Vector3.UP * 0.2)
		if _city and _city.has_method("say"):
			_city.call(
				"say",
				"Checkpoint %d of %d — %s" % [_step, pts.size(), str(objs[_step])],
				2.8
			)
		_refresh_marker()
		if not free_roam_contracts:
			_save_progress(_player.global_position + Vector3.UP * 0.2)
	_update_hud()


func _queue_story_transition() -> void:
	if _transition_queued:
		return
	var gm := get_node_or_null("/root/GameManager")
	if not gm or not gm.is_campaign_stage(gm.CampaignStage.CITY):
		return
	_transition_queued = true
	var transition := create_tween()
	transition.tween_interval(2.5)
	transition.tween_callback(func() -> void:
		if is_instance_valid(gm):
			gm.advance_campaign(gm.CampaignStage.CITY)
	)


func _save_progress(position: Vector3) -> void:
	var game_manager: Node = get_node_or_null("/root/GameManager")
	if not game_manager:
		return
	var time_hours: float = 20.0
	var cycle: Node = _city.get("day_night") as Node
	if cycle:
		time_hours = float(cycle.get("time_hours"))
	if _player and _player._health:
		game_manager.set("saved_health", float(_player._health.current_health))
	(
		game_manager
		. call(
			"save_progress",
			GAME_SCENE,
			position,
			time_hours,
			PackedInt32Array(),
			MISSION_ID,
			_step,
		)
	)


func _refresh_marker() -> void:
	if not _marker or _finished:
		return
	var pts: Array = _cur_points()
	var objs: Array = _cur_objectives()
	if _step >= pts.size():
		return
	if _label:
		_label.text = str(objs[_step])
	_marker.position = (pts[_step] as Vector3) + Vector3.UP * 0.45
	_marker.visible = true


func _update_hud(distance: float = 0.0) -> void:
	var hud: Node = get_tree().get_first_node_in_group(&"player_hud")
	if not hud or not hud.has_method("show_delivery_status"):
		return
	var pts: Array = _cur_points()
	var objs: Array = _cur_objectives()
	var count: int = pts.size()
	var objective: String = "ROUTE COMPLETE" if _finished else str(objs[mini(_step, count - 1)])
	var cargo_pct: float = -1.0
	if free_roam_contracts and bool(CONTRACTS[_contract_idx % CONTRACTS.size()].get("fragile", false)):
		cargo_pct = _cargo_integrity
	hud.call(
		"show_delivery_status", objective, mini(_step + 1, count), count, distance, _finished, cargo_pct
	)
