class_name HeliosCitySim
extends Node
## Manages Helios City perimeter containment, smart stopping/damaging street vehicles,
## Maglev Express collision/dodge alert system, and Phase E facility portal trigger.

const INCIDENT_CINEMATIC_SCENE := "res://levels/cinematics/IncidentCinematic.tscn"

@export var bounds_min := Vector2(-102.0, -224.0)
@export var bounds_max := Vector2(178.0, 183.0)
@export var sky_ceiling_y: float = 95.0
@export var car_brake_dist: float = 8.0
@export var train_alert_dist: float = 70.0

var _vehicles: Array[Dictionary] = []
var _portal_positions: Array[Vector3] = [Vector3(104.0, 16.5, 20.0)]
var _portal_ready: bool = false
var _car_hit_cd: float = 0.0
var _train_hit_cd: float = 0.0
var _dodge_cd: float = 0.0
var _entering_phase_e: bool = false


func setup(
	vehicles: Array[Dictionary],
	portal_pos: Vector3 = Vector3(104.0, 16.5, 20.0),
	extra_portals: Array[Vector3] = [],
) -> void:
	_vehicles = vehicles
	_portal_positions = [portal_pos]
	for p: Vector3 in extra_portals:
		_portal_positions.append(p)
	_portal_ready = true


func _physics_process(delta: float) -> void:
	_car_hit_cd = maxf(0.0, _car_hit_cd - delta)
	_train_hit_cd = maxf(0.0, _train_hit_cd - delta)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)

	var players := get_tree().get_nodes_in_group(&"player")
	var player := players[0] as Player if not players.is_empty() else null
	var hud := get_tree().get_first_node_in_group(&"player_hud")

	if player and is_instance_valid(player):
		_enforce_city_parameters(player, hud)
		_check_phase_e_portal(player, hud)

	_step_vehicles(delta, player, hud)


func _enforce_city_parameters(player: Player, hud: Node) -> void:
	var p: Vector3 = player.global_position
	var near_edge: bool = (
		p.x < bounds_min.x + 4.5 or p.x > bounds_max.x - 4.5
		or p.z < bounds_min.y + 4.5 or p.z > bounds_max.y - 4.5
		or p.y > sky_ceiling_y - 4.0
	)
	if near_edge and hud and hud.has_method("show_alert"):
		hud.show_alert("HELIOS QUARANTINE BOUNDARY — STAY INSIDE CITY PERIMETER", false, 0.35)

	var clamped := Vector3(
		clampf(p.x, bounds_min.x, bounds_max.x),
		minf(p.y, sky_ceiling_y),
		clampf(p.z, bounds_min.y, bounds_max.y),
	)
	if clamped != p:
		player.global_position = clamped
		if p.x <= bounds_min.x or p.x >= bounds_max.x:
			player.velocity.x = 0.0
		if p.z <= bounds_min.y or p.z >= bounds_max.y:
			player.velocity.z = 0.0
		if p.y >= sky_ceiling_y and player.velocity.y > 0.0:
			player.velocity.y = 0.0


func _check_phase_e_portal(player: Player, hud: Node) -> void:
	if not _portal_ready or _entering_phase_e or DisplayServer.get_name() == "headless":
		return
	var campaign := get_node_or_null("/root/GameManager")
	if campaign and campaign.is_campaign_stage(campaign.CampaignStage.CITY):
		return
	var near := false
	for p_pos: Vector3 in _portal_positions:
		if player.global_position.distance_to(p_pos) < 3.6:
			near = true
			break
	if near:
		if hud and hud.has_method("show_interact_prompt"):
			hud.show_interact_prompt("[G / X] Enter Sector-07 Research Facility")
		if Input.is_action_just_pressed("pk_interact"):
			_entering_phase_e = true
			var gm := get_node_or_null("/root/GameManager")
			if gm:
				gm.current_state = gm.GameState.CUTSCENE
			get_tree().call_deferred("change_scene_to_file", INCIDENT_CINEMATIC_SCENE)


func _step_vehicles(delta: float, player: Player, hud: Node) -> void:
	for entry: Dictionary in _vehicles:
		var node := entry.get("node") as Node3D
		if not node or not is_instance_valid(node):
			continue
		var kind: String = str(entry.get("kind", "air"))
		var axis: String = str(entry.get("axis", "x"))
		var base_speed: float = float(entry.get("speed", 20.0))

		if kind == "car":
			_step_street_car(entry, node, axis, base_speed, delta, player)
		elif kind == "train":
			_step_maglev_train(node, base_speed, delta, player, hud)
		else:
			_advance_looped(node, axis, base_speed, delta, -120.0, 200.0)


func _step_street_car(
	entry: Dictionary, node: Node3D, axis: String, base_spd: float, delta: float, player: Player
) -> void:
	var dir_s: float = signf(base_spd)
	var stop_t: float = maxf(0.0, float(entry.get("stop_t", 0.0)) - delta)
	entry["stop_t"] = stop_t
	node.set_meta("traffic_stopped", stop_t > 0.0)

	var target_spd: float = base_spd
	if stop_t > 0.0:
		target_spd = 0.0
	elif player and is_instance_valid(player) and player.global_position.y < 2.4:
		var rel: Vector3 = player.global_position - node.global_position
		var fwd: float = (rel.x * dir_s) if axis == "x" else (rel.z * dir_s)
		var lat: float = absf(rel.z) if axis == "x" else absf(rel.x)
		if fwd > 0.8 and fwd < car_brake_dist and lat < 1.85:
			target_spd = 0.0
	if target_spd != 0.0:
		for other: Dictionary in _vehicles:
			var o_node := other.get("node") as Node3D
			if not o_node or o_node == node or str(other.get("kind", "")) != "car":
				continue
			if str(other.get("axis", "")) != axis:
				continue
			var o_rel: Vector3 = o_node.global_position - node.global_position
			var o_fwd: float = (o_rel.x * dir_s) if axis == "x" else (o_rel.z * dir_s)
			var o_lat: float = absf(o_rel.z) if axis == "x" else absf(o_rel.x)
			if o_fwd > 1.2 and o_fwd < 9.5 and o_lat < 2.2:
				target_spd = 0.0
				break

	var prev_spd: float = float(entry.get("cur_speed", base_spd))
	var cur_spd: float = lerpf(prev_spd, target_spd, 1.0 - exp(-9.0 * delta))
	entry["cur_speed"] = cur_spd
	if stop_t <= 0.0:
		_advance_looped(node, axis, cur_spd, delta, -104.0, 104.0)

	if player and is_instance_valid(player) and _car_hit_cd <= 0.0 and not player.is_reloading:
		var rel2: Vector3 = player.global_position - node.global_position
		var fwd_abs: float = absf(rel2.x) if axis == "x" else absf(rel2.z)
		var lat_abs: float = absf(rel2.z) if axis == "x" else absf(rel2.x)
		var fast_hit: bool = (
			player.global_position.y < 2.1 and fwd_abs < 2.25
			and lat_abs < 1.25 and absf(prev_spd) > 4.5
		)
		if fast_hit:
			_car_hit_cd = 1.6
			entry["stop_t"] = 1.6
			entry["cur_speed"] = 0.0
			node.set_meta("traffic_stopped", true)
			player.take_vehicle_impact(node.global_position)


func _step_maglev_train(
	node: Node3D, base_spd: float, delta: float, player: Player, hud: Node
) -> void:
	_advance_looped(node, "z", base_spd, delta, -120.0, 175.0)
	if not player or not is_instance_valid(player) or player.is_reloading:
		return

	var p: Vector3 = player.global_position
	var dx: float = p.x - node.global_position.x
	var dz: float = p.z - node.global_position.z
	var on_corridor: bool = absf(dx) < 5.6 and p.y > 22.0 and p.y < 32.0
	var ahead_dist: float = dz * signf(base_spd)

	if on_corridor and ahead_dist > 8.0 and ahead_dist < train_alert_dist:
		if hud and hud.has_method("show_alert"):
			hud.show_alert(
				"MAGLEV EXPRESS INCOMING!  PRESS [Q / E / F] TO DODGE OFF TRACK!",
				true, 0.35
			)

	if absf(dx) >= 2.2 and absf(dx) < 5.2 and absf(dz) < 9.8 and p.y > 25.0 and p.y < 31.0:
		var dodge_states := [Player.S.DASH, Player.S.AIR, Player.S.SLIDE, Player.S.ROLL]
		if _dodge_cd <= 0.0 and player.state in dodge_states:
			_dodge_cd = 2.8
			player._register_combo("MAGLEV DODGE")
			if player._vfx:
				player._vfx.spawn_ring(p + Vector3.UP * 0.3, Color(0.24, 0.96, 1.0))

	if _train_hit_cd <= 0.0 and absf(dx) < 1.95 and absf(dz) < 10.0 and p.y > 25.4 and p.y < 29.6:
		_train_hit_cd = 1.6
		var side: float = 1.0 if dx >= 0.0 else -1.0
		var knock := Vector3(side * 14.0, 9.5, signf(base_spd) * 8.0)
		player.apply_impact_damage(55.0, knock, "MAGLEV STRIKE -55 HP")


func _advance_looped(
	node: Node3D, axis: String, spd: float, delta: float, min_lim: float, max_lim: float
) -> void:
	if axis == "x":
		node.position.x += spd * delta
		if node.position.x > max_lim:
			node.position.x = min_lim
		elif node.position.x < min_lim:
			node.position.x = max_lim
	else:
		node.position.z += spd * delta
		if node.position.z > max_lim:
			node.position.z = min_lim
		elif node.position.z < min_lim:
			node.position.z = max_lim
