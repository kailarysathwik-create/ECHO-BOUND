class_name HeliosTrafficAndHazards
extends Node3D
## Living Helios aerial shuttles, delivery drones, and patrolling security scanner beams.

const CelLib := preload("res://materials/cel_material_library.gd")

var _shuttles: Array[Dictionary] = []
var _delivery_drones: Array[Dictionary] = []
var _scanners: Array[Dictionary] = []
var _elapsed: float = 0.0
var _shock_cd: float = 0.0


func build(box_fn: Callable, mat: ShaderMaterial) -> void:
	name = "HeliosTrafficAndHazards"
	_spawn_aerial_shuttles(box_fn, mat)
	_spawn_delivery_drones(box_fn, mat)
	_spawn_security_scanners(box_fn, mat)


func _part(
	parent: Node3D,
	n: String,
	sz: Vector3,
	pos: Vector3,
	col: Color,
	box_fn: Callable,
	mat: ShaderMaterial,
	emit: float = 0.0,
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = box_fn.call(sz)
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if DisplayServer.get_name() != "headless":
		mi.set_instance_shader_parameter("instance_tint", col)
		mi.set_instance_shader_parameter("instance_emission", emit)
	return mi


func _spawn_aerial_shuttles(box_fn: Callable, mat: ShaderMaterial) -> void:
	# Corporate & harbor twin-pod aerial shuttles cruising high above towers & docks
	var routes: Array = [
		[Vector3(-80.0, 44.0, -48.0), Vector3(135.0, 44.0, -48.0), 22.0, Color(0.18, 0.88, 1.0)],
		[Vector3(110.0, 56.0, -110.0), Vector3(110.0, 56.0, 120.0), 26.0, Color(0.95, 0.56, 0.18)],
		[Vector3(-55.0, 36.0, 130.0), Vector3(120.0, 36.0, 130.0), 18.0, Color(0.86, 0.90, 0.96)],
	]
	for ri in routes.size():
		var r: Array = routes[ri]
		var s := Node3D.new()
		s.name = "AerialShuttle_%d" % ri
		add_child(s)
		var body_col: Color = Color(0.18, 0.22, 0.30) if ri < 2 else Color(0.32, 0.36, 0.42)
		var trim_col: Color = r[3] as Color
		_part(s, "Hull", Vector3(3.6, 1.3, 8.2), Vector3.ZERO, body_col, box_fn, mat)
		_part(s, "Canopy", Vector3(2.8, 0.65, 3.6), Vector3(0.0, 0.62, 1.6), trim_col, box_fn, mat, 1.1)
		_part(s, "PodL", Vector3(1.1, 0.85, 5.4), Vector3(-2.3, -0.1, -0.4), body_col, box_fn, mat)
		_part(s, "PodR", Vector3(1.1, 0.85, 5.4), Vector3(2.3, -0.1, -0.4), body_col, box_fn, mat)
		_part(
			s, "ThrusterL", Vector3(0.8, 0.45, 0.4), Vector3(-2.3, -0.1, -3.2),
			trim_col, box_fn, mat, 2.2
		)
		_part(
			s, "ThrusterR", Vector3(0.8, 0.45, 0.4), Vector3(2.3, -0.1, -3.2),
			trim_col, box_fn, mat, 2.2
		)
		_shuttles.append({
			"node": s,
			"a": r[0] as Vector3,
			"b": r[1] as Vector3,
			"spd": float(r[2]),
			"phase": float(ri) * 0.33,
		})


func _spawn_delivery_drones(box_fn: Callable, mat: ShaderMaterial) -> void:
	# Amber & cyan rooftop courier delivery drones looping between districts
	var hubs: Array = [
		[Vector3(-18.0, 15.0, -18.0), 26.0, 0.32, Color(0.98, 0.72, 0.24)],
		[Vector3(-56.0, 22.0, 8.0), 18.0, 0.42, Color(0.24, 0.94, 1.0)],
		[Vector3(24.0, 20.0, 118.0), 24.0, 0.36, Color(0.98, 0.48, 0.18)],
		[Vector3(78.0, 24.0, -48.0), 22.0, 0.38, Color(0.24, 0.94, 1.0)],
	]
	for hi in hubs.size():
		var h: Array = hubs[hi]
		var d := Node3D.new()
		d.name = "DeliveryDrone_%d" % hi
		add_child(d)
		var trim: Color = h[3] as Color
		_part(d, "Core", Vector3(1.1, 0.48, 1.1), Vector3.ZERO, Color(0.20, 0.24, 0.32), box_fn, mat)
		_part(d, "CargoPod", Vector3(0.65, 0.42, 0.65), Vector3(0.0, -0.45, 0.0), trim, box_fn, mat, 0.7)
		_part(d, "WingBar", Vector3(2.2, 0.12, 0.28), Vector3(0.0, 0.26, 0.0), trim, box_fn, mat, 1.4)
		_delivery_drones.append({
			"node": d,
			"center": h[0] as Vector3,
			"radius": float(h[1]),
			"rate": float(h[2]),
			"ph": float(hi) * 1.57,
		})


func _spawn_security_scanners(box_fn: Callable, mat: ShaderMaterial) -> void:
	# Active patrolling security drones guarding Corporate Podium & Harbor Warehouse
	var spots: Array = [
		[Vector3(78.0, 5.2, -48.0), Vector3(8.0, 0.0, 0.0), 0.75],
		[Vector3(18.0, 15.2, 118.0), Vector3(0.0, 0.0, 8.5), 0.85],
	]
	for si in spots.size():
		var sp: Array = spots[si]
		var sec := Node3D.new()
		sec.name = "SecurityScanner_%d" % si
		sec.position = sp[0] as Vector3
		add_child(sec)
		_part(
			sec, "DroneBody", Vector3(1.2, 0.65, 1.2), Vector3.ZERO,
			Color(0.16, 0.18, 0.24), box_fn, mat
		)
		_part(
			sec, "Lens", Vector3(0.45, 0.28, 0.45), Vector3(0.0, -0.35, 0.0),
			Color(1.0, 0.22, 0.24), box_fn, mat, 2.5
		)
		var beam := MeshInstance3D.new()
		beam.name = "ScanBeam"
		var cone := CylinderMesh.new()
		cone.top_radius = 0.22
		cone.bottom_radius = 2.4
		cone.height = 3.2
		cone.radial_segments = 12
		beam.mesh = cone
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.albedo_color = Color(1.0, 0.24, 0.22, 0.22)
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		beam.material_override = bm
		beam.position = Vector3(0.0, -1.8, 0.0)
		sec.add_child(beam)
		_scanners.append({
			"node": sec,
			"origin": sp[0] as Vector3,
			"span": sp[1] as Vector3,
			"rate": float(sp[2]),
			"mat": bm,
		})


func _process(delta: float) -> void:
	_elapsed += delta
	_shock_cd = maxf(0.0, _shock_cd - delta)

	for entry: Dictionary in _shuttles:
		var node := entry["node"] as Node3D
		var a: Vector3 = entry["a"] as Vector3
		var b: Vector3 = entry["b"] as Vector3
		var len_ab: float = maxf(a.distance_to(b), 1.0)
		var t: float = fposmod(_elapsed * float(entry["spd"]) / len_ab + float(entry["phase"]), 1.0)
		node.position = a.lerp(b, t)
		var dir: Vector3 = (b - a).normalized()
		node.rotation.y = atan2(dir.x, dir.z)

	for d_entry: Dictionary in _delivery_drones:
		var dn := d_entry["node"] as Node3D
		var cen: Vector3 = d_entry["center"] as Vector3
		var rad: float = float(d_entry["radius"])
		var ang: float = _elapsed * float(d_entry["rate"]) + float(d_entry["ph"])
		dn.position = cen + Vector3(cos(ang) * rad, sin(ang * 2.5) * 1.4, sin(ang) * rad)
		dn.rotation.y = -ang

	var players := get_tree().get_nodes_in_group(&"player")
	var player := players[0] as Player if not players.is_empty() else null
	var hud := get_tree().get_first_node_in_group(&"player_hud")

	for sc: Dictionary in _scanners:
		var sn := sc["node"] as Node3D
		var orig: Vector3 = sc["origin"] as Vector3
		var span: Vector3 = sc["span"] as Vector3
		sn.position = orig + span * sin(_elapsed * float(sc["rate"]))
		sn.rotation.y = _elapsed * 1.4
		if not player or not is_instance_valid(player) or player.is_reloading:
			continue
		var dxz: float = Vector2(
			player.global_position.x - sn.position.x,
			player.global_position.z - sn.position.z,
		).length()
		var dy: float = sn.position.y - player.global_position.y
		var caught: bool = dxz < 2.25 and dy > 0.2 and dy < 3.6
		var bmat := sc["mat"] as StandardMaterial3D
		if caught:
			bmat.albedo_color = Color(1.0, 0.14, 0.14, 0.48)
			if hud and hud.has_method("show_alert"):
				hud.show_alert("SECURITY SCANNER LOCK — DASH OR SLIDE CLEAR!", true, 0.4)
			if _shock_cd <= 0.0 and player.state != Player.S.DASH:
				_shock_cd = 1.6
				var push := (player.global_position - sn.position)
				push.y = 0.0
				push = (push.normalized() if push.length_squared() > 0.01 else Vector3.RIGHT) * 5.0
				player.apply_impact_damage(12.0, push + Vector3.UP * 2.0, "SECURITY SHOCK -12 HP")
		else:
			bmat.albedo_color = Color(1.0, 0.24, 0.22, 0.22)
