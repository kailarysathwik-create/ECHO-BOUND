class_name PhaseCRooftopCourse
extends Node3D
## PHASE C: Multi-district rooftop parkour composition & flow beacons across Helios City.
## Links CourierSpawn -> Block1 -> Block3 -> Block4 -> CommOffice4 -> Monorail -> CommPlaza1.

var _beacons: Array[Dictionary] = []
var _collected: int = 0


func build(box_fn: Callable, parkour_mat: ShaderMaterial, city_mat: ShaderMaterial) -> void:
	name = "PhaseCRooftopCourse"
	# Grounded parkour pillars anchoring West & Skyline express fixtures cleanly to ground
	var steel := Color(0.20, 0.24, 0.30)
	for gp: Array in [
		["WestGapLegL", Vector3(-44.4, 7.8, 25.0), 15.6],
		["WestGapLegR", Vector3(-40.6, 7.8, 26.5), 15.6],
		["Block4Leg", Vector3(-13.8, 5.1, 14.2), 10.2],
		["PlazaPadLeg", Vector3(95.0, 7.55, 20.0), 15.1],
		["SkyBridgeLegA", Vector3(54.0, 9.2, 25.0), 18.4],
		["SkyBridgeLegB", Vector3(82.0, 12.6, 25.0), 25.2],
		["MonorailPlatLeg", Vector3(32.0, 13.1, 34.0), 26.2],
	]:
		_box(gp[0], Vector3(1.1, float(gp[2]), 1.1), gp[1], steel, box_fn, city_mat)
	for sp: Array in [
		["SkyWallLegL", Vector3(4.2, 11.4, 13.0), 22.8],
		["SkyWallLegR", Vector3(6.2, 11.4, 16.8), 22.8],
	]:
		_box(sp[0], Vector3(0.75, float(sp[2]), 0.75), sp[1], steel, box_fn, city_mat)
	_build_courier_west_route(box_fn, parkour_mat, city_mat)
	_build_skyline_express_route(box_fn, parkour_mat, city_mat)
	_spawn_flow_beacons(box_fn, parkour_mat)


func _box(
	bname: String,
	size: Vector3,
	pos: Vector3,
	color: Color,
	box_fn: Callable,
	mat: ShaderMaterial,
	emit: float = 0.0,
	wall_runnable: bool = false,
	rot_deg: Vector3 = Vector3.ZERO,
) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = bname
	inst.mesh = box_fn.call(size)
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.material_override = mat
	var body := StaticBody3D.new()
	body.collision_layer = 3 if wall_runnable else 1
	if wall_runnable:
		body.add_to_group(&"wall_run_surface")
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


func _build_courier_west_route(
	box_fn: Callable, parkour_mat: ShaderMaterial, city_mat: ShaderMaterial
) -> void:
	var amber := Color(0.95, 0.72, 0.29)
	var steel := Color(0.46, 0.50, 0.58)
	var wall_col := Color(0.48, 0.42, 0.66)
	var cyan := Color(0.18, 0.88, 0.82)

	# Block1 (y=14) -> Block3 (y=12) parallel wall-run & wall-leap gap
	_box("WestMantleA", Vector3(3.2, 1.5, 2.5), Vector3(-37.0, 10.75, 19.0), steel, box_fn, city_mat)
	_box(
		"WestRampB1", Vector3(3.5, 0.4, 5.5), Vector3(-40.5, 13.0, 15.0),
		amber, box_fn, parkour_mat, 0.25, false, Vector3(0, 0, -22)
	)
	_box(
		"WestGapWallL", Vector3(0.5, 4.5, 11.0), Vector3(-44.4, 15.5, 25.0),
		wall_col, box_fn, parkour_mat, 0.3, true
	)
	_box(
		"WestGapWallR", Vector3(0.5, 4.5, 11.0), Vector3(-40.6, 15.5, 26.5),
		wall_col, box_fn, parkour_mat, 0.3, true
	)
	_box(
		"Block3Hurdle", Vector3(4.0, 0.85, 0.35), Vector3(-40.0, 12.42, 33.0),
		amber, box_fn, parkour_mat, 0.35
	)
	_box(
		"Block3Pad", Vector3(4.5, 0.14, 4.5), Vector3(-40.0, 12.08, 39.0),
		cyan, box_fn, parkour_mat, 0.5
	)


func _build_skyline_express_route(
	box_fn: Callable, parkour_mat: ShaderMaterial, city_mat: ShaderMaterial
) -> void:
	var amber := Color(0.95, 0.72, 0.29)
	var steel := Color(0.42, 0.46, 0.55)
	var wall_col := Color(0.48, 0.42, 0.66)
	var cyan := Color(0.18, 0.88, 0.82)

	# Route CourierSpawn (y=10) -> CourierBlock4 (y=20): shifted north to keep Den door clear
	_box(
		"Block4ClimbWall", Vector3(3.8, 10.2, 2.2), Vector3(-13.8, 15.1, 14.2),
		wall_col, box_fn, city_mat, 0.15
	)
	for ri in range(16):
		_box(
			"Block4Rung_%d" % ri, Vector3(0.12, 0.08, 3.4),
			Vector3(-14.95, 10.6 + float(ri) * 0.6, 14.2), cyan, box_fn, parkour_mat, 1.35
		)
	_box(
		"Block4DeckBeam", Vector3(5.0, 0.45, 3.6), Vector3(-10.5, 19.8, 14.2),
		steel, box_fn, city_mat
	)
	_box(
		"Block4Vault1", Vector3(0.35, 0.85, 4.5), Vector3(-5.0, 20.42, 20.0),
		amber, box_fn, parkour_mat, 0.35
	)
	_box(
		"Block4Vault2", Vector3(0.35, 0.95, 4.5), Vector3(0.5, 20.47, 20.0),
		amber, box_fn, parkour_mat, 0.35
	)

	# Skyline Wall-Run Billboard Crossing: CourierBlock4 (x=3,y=20) -> CommOffice4 (-2,y=22)
	_box(
		"SkyWallPanelL", Vector3(11.0, 4.8, 0.45), Vector3(4.2, 22.8, 13.0),
		wall_col, box_fn, parkour_mat, 0.3, true
	)
	_box(
		"SkyWallPanelR", Vector3(11.0, 4.8, 0.45), Vector3(6.2, 22.8, 16.8),
		wall_col, box_fn, parkour_mat, 0.3, true
	)

	# CommOffice4 (y=22) -> CommOffice2 (y=30) -> Monorail Station -> CommPlaza1 (y=15)
	_box(
		"Office4AscentRamp", Vector3(4.2, 0.45, 10.5), Vector3(20.0, 24.5, 18.0),
		amber, box_fn, parkour_mat, 0.25, false, Vector3(-20, 0, 0)
	)
	_box(
		"SkywalkToMonorail", Vector3(18.0, 0.5, 4.0), Vector3(26.0, 26.2, 28.0),
		steel, box_fn, city_mat
	)
	_box(
		"MonorailPlatform", Vector3(7.0, 0.6, 11.0), Vector3(32.0, 26.2, 34.0),
		cyan, box_fn, parkour_mat, 0.35
	)
	_box(
		"PlazaRollLanding", Vector3(10.0, 0.16, 10.0), Vector3(95.0, 15.1, 20.0),
		amber, box_fn, parkour_mat, 0.5
	)
	_box(
		"SkyBridgeToPlaza", Vector3(42.0, 0.55, 3.8), Vector3(68.0, 22.0, 25.0),
		steel, box_fn, city_mat, 0.0, false, Vector3(0, 0, -14)
	)


func _spawn_flow_beacons(box_fn: Callable, parkour_mat: ShaderMaterial) -> void:
	var locs: Array = [
		["Courier Patio Launch", Vector3(-18.0, 11.2, 16.0)],
		["Courier West Block1", Vector3(-45.0, 15.2, 15.0)],
		["Courier Block3 Gap", Vector3(-40.0, 13.2, 39.0)],
		["Courier Block4 Summit", Vector3(-4.0, 21.2, 20.0)],
		["Monorail Skyway", Vector3(32.0, 27.6, 34.0)],
		["Helios CommPlaza Drop", Vector3(95.0, 16.2, 20.0)],
	]
	for idx in locs.size():
		var title: String = str(locs[idx][0])
		var pos: Vector3 = locs[idx][1]
		var inst := _box(
			"FlowBeacon_%d" % idx, Vector3(0.65, 1.4, 0.65), pos,
			Color(0.98, 0.78, 0.24), box_fn, parkour_mat, 1.8
		)
		_beacons.append({"node": inst, "title": title, "done": false})


func restore_beacons(indices: PackedInt32Array) -> void:
	for idx: int in indices:
		if idx >= 0 and idx < _beacons.size():
			var entry: Dictionary = _beacons[idx]
			if not bool(entry["done"]):
				entry["done"] = true
				_collected += 1
				var node := entry["node"] as MeshInstance3D
				if node and is_instance_valid(node) and DisplayServer.get_name() != "headless":
					node.set_instance_shader_parameter("instance_tint", Color(0.24, 1.0, 0.65))
					node.set_instance_shader_parameter("instance_emission", 2.4)
	var hud := get_tree().get_first_node_in_group(&"player_hud")
	if hud and hud.has_method("update_beacon_progress"):
		hud.update_beacon_progress(_collected, _beacons.size())


func _process(delta: float) -> void:
	var players := get_tree().get_nodes_in_group(&"player")
	var player := players[0] as Player if not players.is_empty() else null
	var hud := get_tree().get_first_node_in_group(&"player_hud")
	if hud and _collected == 0 and hud.has_method("update_beacon_progress"):
		hud.update_beacon_progress(_collected, _beacons.size())

	for bi in _beacons.size():
		var entry: Dictionary = _beacons[bi]
		var node := entry["node"] as MeshInstance3D
		if not node or not is_instance_valid(node):
			continue
		node.rotate_y(delta * 2.2)
		if entry["done"] or not player:
			continue
		if player.global_position.distance_to(node.global_position) < 2.6:
			entry["done"] = true
			_collected += 1
			if DisplayServer.get_name() != "headless":
				node.set_instance_shader_parameter("instance_tint", Color(0.24, 1.0, 0.65))
				node.set_instance_shader_parameter("instance_emission", 2.4)
				_save_checkpoint(player.global_position)
			if player._vfx:
				player._vfx.spawn_ring(node.global_position, Color(0.24, 1.0, 0.65))
			if player.has_method("_register_combo"):
				player._register_combo("BEACON %d/%d" % [_collected, _beacons.size()])
			if hud:
				hud.update_beacon_progress(_collected, _beacons.size())
				hud.show_lore_card(
					"SKYLINE FLOW BEACON %d / %d" % [_collected, _beacons.size()],
					str(entry["title"]), 3.2
				)


func _save_checkpoint(p_pos: Vector3) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if not gm:
		return
	var done_ids := PackedInt32Array()
	for i in _beacons.size():
		if bool(_beacons[i]["done"]):
			done_ids.append(i)
	var cycle := get_tree().get_first_node_in_group(&"day_night_cycle")
	var hr: float = float(cycle.get("time_hours")) if cycle else 6.5
	gm.save_progress(gm.VERTICAL_SLICE_SCENE, p_pos, hr, done_ids)
