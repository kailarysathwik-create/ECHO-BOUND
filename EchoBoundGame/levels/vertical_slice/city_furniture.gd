class_name CityFurniture
extends Node
## Furnishes Helios City with crosswalks, streetlamps, holo-kiosks, benches, planters/trees,
## neon billboards, rooftop catwalks/crates, and street traffic cruisers.

const SCIFI_CRATE_SCENE := preload("res://assets/props/scifi_crate/SciFiCrate.tscn")


static func populate(
	city: Node3D,
	box_fn: Callable,
	mat: ShaderMaterial,
	night_lamps: Array[MeshInstance3D],
	plaza_lights: Array[OmniLight3D],
	traffic_list: Array[Dictionary],
) -> void:
	var furn := Node3D.new()
	furn.name = "CityFurniture"
	city.add_child(furn)

	_build_crosswalks(furn, box_fn, mat)
	_build_streetlamps(furn, box_fn, mat, night_lamps, plaza_lights)
	_build_kiosks_and_benches(furn, box_fn, mat, night_lamps)
	_build_trees_and_planters(furn, box_fn, mat)
	_build_rooftop_catwalks_and_signs(furn, box_fn, mat, night_lamps)
	_build_street_traffic(city, box_fn, mat, traffic_list)


static func _box(
	bname: String,
	size: Vector3,
	pos: Vector3,
	color: Color,
	parent: Node3D,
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
	parent.add_child(inst)
	if DisplayServer.get_name() != "headless":
		inst.set_instance_shader_parameter("instance_tint", color)
		inst.set_instance_shader_parameter("instance_emission", emit)
	return inst


static func _build_crosswalks(parent: Node3D, box_fn: Callable, mat: ShaderMaterial) -> void:
	var cw_col := Color(0.92, 0.94, 0.98)
	var hubs: Array[Vector2] = [Vector2(0, 0), Vector2(50, 0), Vector2(0, 50), Vector2(50, 50)]
	for h_i in hubs.size():
		var cx: float = hubs[h_i].x
		var cz: float = hubs[h_i].y
		for s in range(-3, 4):
			_box(
				"CW_X_%d_%d" % [h_i, s], Vector3(2.8, 0.07, 0.55),
				Vector3(cx + 9.5, 0.04, cz + float(s) * 1.3), cw_col, parent, box_fn, mat
			)
			_box(
				"CW_Z_%d_%d" % [h_i, s], Vector3(0.55, 0.07, 2.8),
				Vector3(cx + float(s) * 1.3, 0.04, cz + 9.5), cw_col, parent, box_fn, mat
			)


static func _build_streetlamps(
	parent: Node3D,
	box_fn: Callable,
	mat: ShaderMaterial,
	night_lamps: Array[MeshInstance3D],
	plaza_lights: Array[OmniLight3D],
) -> void:
	var pole_col := Color(0.18, 0.20, 0.26)
	var bulb_col := Color(0.98, 0.90, 0.58)
	var spots: Array[Vector3] = []
	for d: float in [-40.0, -18.0, 18.0, 42.0, 72.0]:
		spots.append(Vector3(d, 0.2, -9.2))
		spots.append(Vector3(d, 0.2, 9.2))
		spots.append(Vector3(-9.2, 0.2, d))
		spots.append(Vector3(9.2, 0.2, d))

	var omni_budget: int = 6
	for i in spots.size():
		var p: Vector3 = spots[i]
		var lamp := Node3D.new()
		lamp.name = "StreetLamp_%d" % i
		lamp.position = p
		parent.add_child(lamp)
		_box("Pole", Vector3(0.18, 4.6, 0.18), Vector3(0, 2.3, 0), pole_col, lamp, box_fn, mat, 0.0, true)
		var arm_x: float = (
			(-0.55 if p.x < 0.0 else 0.55) if absf(p.x) < 12.0 else 0.0
		)
		var arm_z: float = (
			(-0.55 if p.z < 0.0 else 0.55) if absf(p.z) < 12.0 else 0.0
		)
		var head_pos := Vector3(arm_x, 4.6, arm_z)
		var arm_size := Vector3(1.1 if arm_x != 0.0 else 0.22, 0.16, 1.1 if arm_z != 0.0 else 0.22)
		_box("Arm", arm_size, Vector3(arm_x * 0.5, 4.62, arm_z * 0.5), pole_col, lamp, box_fn, mat)
		var bulb := _box(
			"Bulb", Vector3(0.45, 0.14, 0.45), head_pos - Vector3(0, 0.1, 0),
			bulb_col, lamp, box_fn, mat, 0.1
		)
		night_lamps.append(bulb)
		if omni_budget > 0 and i % 3 == 0:
			omni_budget -= 1
			var ol := OmniLight3D.new()
			ol.light_color = Color(1.0, 0.84, 0.55)
			ol.omni_range = 17.0
			ol.light_energy = 0.0
			ol.visible = false
			ol.position = head_pos + Vector3(0, -0.35, 0)
			lamp.add_child(ol)
			plaza_lights.append(ol)


static func _build_kiosks_and_benches(
	parent: Node3D,
	box_fn: Callable,
	mat: ShaderMaterial,
	night_lamps: Array[MeshInstance3D],
) -> void:
	var kiosk_pts: Array[Vector3] = [
		Vector3(-9.5, 0.2, 22.0), Vector3(9.5, 0.2, 24.0), Vector3(9.5, 0.2, -22.0),
		Vector3(24.0, 0.2, 9.5), Vector3(64.0, 0.2, 9.5), Vector3(45.0, 0.2, -9.5),
		Vector3(-9.5, 0.2, 68.0), Vector3(12.0, 0.2, 118.0),
	]
	for ki in kiosk_pts.size():
		var k_node := Node3D.new()
		k_node.name = "HoloKiosk_%d" % ki
		k_node.position = kiosk_pts[ki]
		k_node.add_to_group(&"city_poi")
		parent.add_child(k_node)
		_box(
			"Base", Vector3(1.1, 1.35, 0.7), Vector3(0, 0.675, 0),
			Color(0.18, 0.22, 0.30), k_node, box_fn, mat, 0.0, true
		)
		var screen := _box(
			"Screen", Vector3(0.95, 1.1, 0.08), Vector3(0, 1.75, 0), Color(0.12, 0.90, 1.0),
			k_node, box_fn, mat, 1.6
		)
		night_lamps.append(screen)

	var bench_pts: Array[Vector3] = [
		Vector3(16.0, 0.2, 9.8), Vector3(32.0, 0.2, 9.8), Vector3(54.0, 0.2, 9.8),
		Vector3(-9.8, 0.2, 14.0), Vector3(-9.8, 0.2, 34.0), Vector3(9.8, 0.2, -16.0),
		Vector3(9.8, 0.2, 46.0), Vector3(78.0, 0.2, 10.0), Vector3(26.0, 0.2, -9.8),
		Vector3(-25.0, 10.0, 25.2),
	]
	for bi in bench_pts.size():
		var b_node := Node3D.new()
		b_node.name = "CityBench_%d" % bi
		b_node.position = bench_pts[bi]
		b_node.add_to_group(&"city_poi")
		parent.add_child(b_node)
		_box(
			"Seat", Vector3(2.2, 0.16, 0.68), Vector3(0, 0.48, 0),
			Color(0.76, 0.50, 0.24), b_node, box_fn, mat, 0.0, true
		)
		_box(
			"Back", Vector3(2.2, 0.45, 0.12), Vector3(0, 0.78, -0.28),
			Color(0.24, 0.28, 0.36), b_node, box_fn, mat
		)
		_box(
			"Leg", Vector3(1.9, 0.42, 0.5), Vector3(0, 0.21, 0),
			Color(0.20, 0.22, 0.28), b_node, box_fn, mat
		)


static func _build_trees_and_planters(
	parent: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	var spots: Array[Vector3] = [
		Vector3(20.0, 0.2, 9.6), Vector3(38.0, 0.2, 9.6), Vector3(72.0, 0.2, 9.6),
		Vector3(20.0, 0.2, -9.6), Vector3(38.0, 0.2, -9.6), Vector3(-9.6, 0.2, -26.0),
		Vector3(-9.6, 0.2, 28.0), Vector3(9.6, 0.2, 30.0), Vector3(9.6, 0.2, 60.0),
		Vector3(78.0, 0.2, 22.0), Vector3(78.0, 0.2, 36.0), Vector3(-20.0, 0.2, 95.0),
	]
	for ti in spots.size():
		var t_node := Node3D.new()
		t_node.name = "PlanterTree_%d" % ti
		t_node.position = spots[ti]
		t_node.add_to_group(&"city_poi")
		parent.add_child(t_node)
		_box(
			"Planter", Vector3(1.8, 0.55, 1.8), Vector3(0, 0.275, 0),
			Color(0.46, 0.50, 0.56), t_node, box_fn, mat, 0.0, true
		)
		_box(
			"Trunk", Vector3(0.38, 2.2, 0.38), Vector3(0, 1.5, 0),
			Color(0.42, 0.28, 0.18), t_node, box_fn, mat
		)
		_box(
			"CanopyLow", Vector3(2.2, 1.4, 2.2), Vector3(0, 2.9, 0),
			Color(0.16, 0.64, 0.44), t_node, box_fn, mat
		)
		_box(
			"CanopyTop", Vector3(1.4, 1.1, 1.4), Vector3(0, 3.85, 0),
			Color(0.22, 0.78, 0.52), t_node, box_fn, mat
		)


static func _build_rooftop_catwalks_and_signs(
	parent: Node3D,
	box_fn: Callable,
	mat: ShaderMaterial,
	night_lamps: Array[MeshInstance3D],
) -> void:
	# Bridge linking CourierSpawn (-25,10,20) to CourierBlock1 (-45,14,15) & CourierBlock4 (-5,20,20)
	_box(
		"CourierCatwalkW", Vector3(11.0, 0.4, 3.2), Vector3(-35.0, 12.2, 17.5),
		Color(0.32, 0.36, 0.46), parent, box_fn, mat, 0.0, true
	)
	var b1 := _box(
		"Billboard_Helios", Vector3(14.0, 5.0, 0.4), Vector3(30.0, 84.5, -10.5),
		Color(0.08, 0.90, 1.0), parent, box_fn, mat, 1.8
	)
	var b2 := _box(
		"Billboard_Corp1", Vector3(10.0, 3.6, 0.4), Vector3(75.0, 53.5, -15.5),
		Color(0.98, 0.24, 0.78), parent, box_fn, mat, 1.8
	)
	var b3 := _box(
		"SafehouseNeonSign", Vector3(4.5, 0.9, 0.25), Vector3(-25.0, 14.8, 16.0),
		Color(0.18, 0.96, 0.88), parent, box_fn, mat, 2.0
	)
	night_lamps.append(b1)
	night_lamps.append(b2)
	night_lamps.append(b3)

	for ci: Vector3 in [Vector3(-18.5, 10.0, 15.0), Vector3(-31.5, 10.0, 26.0)]:
		var crate := SCIFI_CRATE_SCENE.instantiate() as Node3D
		if crate:
			crate.position = ci
			parent.add_child(crate)


static func _build_street_traffic(
	city: Node3D,
	box_fn: Callable,
	mat: ShaderMaterial,
	traffic_list: Array[Dictionary],
) -> void:
	var lanes: Array = [
		["CruiserX_0", Vector3(-60.0, 0.7, 3.8), "x", 18.0, Color(0.16, 0.82, 0.95)],
		["CruiserX_1", Vector3(45.0, 0.7, -3.8), "x", -20.0, Color(0.95, 0.42, 0.22)],
		["CruiserZ_0", Vector3(3.8, 0.7, -70.0), "z", 22.0, Color(0.92, 0.78, 0.28)],
		["CruiserZ_1", Vector3(-3.8, 0.7, 80.0), "z", -18.0, Color(0.28, 0.92, 0.62)],
	]
	for entry: Array in lanes:
		var car := Node3D.new()
		car.name = entry[0]
		car.position = entry[1]
		if entry[2] == "z":
			car.rotation_degrees.y = 90.0
		city.add_child(car)
		_box("Body", Vector3(4.2, 0.75, 1.9), Vector3.ZERO, entry[4], car, box_fn, mat, 0.2)
		var impact_area := Area3D.new()
		impact_area.name = "TrafficImpactArea"
		impact_area.collision_layer = 0
		impact_area.collision_mask = 1
		var impact_shape := CollisionShape3D.new()
		var impact_box := BoxShape3D.new()
		impact_box.size = Vector3(4.5, 1.5, 2.2)
		impact_shape.shape = impact_box
		impact_area.add_child(impact_shape)
		car.add_child(impact_area)
		impact_area.body_entered.connect(Callable(city, "handle_traffic_collision").bind(car))
		_box(
			"Cabin", Vector3(2.2, 0.55, 1.6), Vector3(0, 0.62, 0),
			Color(0.14, 0.16, 0.24), car, box_fn, mat
		)
		_box(
			"HeadL", Vector3(0.12, 0.24, 1.5), Vector3(2.12, 0.05, 0),
			Color(0.85, 0.98, 1.0), car, box_fn, mat, 2.2
		)
		_box(
			"TailL", Vector3(0.12, 0.24, 1.5), Vector3(-2.12, 0.05, 0),
			Color(1.0, 0.18, 0.18), car, box_fn, mat, 2.0
		)
		traffic_list.append({"node": car, "axis": entry[2], "speed": entry[3]})


static func build_boundaries_and_transit(
	city: Node3D,
	box_fn: Callable,
	mat: ShaderMaterial,
	night_lamps: Array[MeshInstance3D],
	traffic_list: Array[Dictionary],
) -> void:
	var bounds := Node3D.new()
	bounds.name = "CityBoundaries"
	city.add_child(bounds)

	var wall_col := Color(0.22, 0.25, 0.32)
	var trim_col := Color(0.12, 0.88, 1.0)
	var quay_col := Color(0.34, 0.36, 0.40)

	# Perimeter seawall / highway containment around playable bounds [-76..156, -136..196]
	var segments: Array = [
		["WestWall", Vector3(3.0, 9.0, 336.0), Vector3(-76.0, 4.5, 30.0), wall_col],
		["EastWall", Vector3(3.0, 9.0, 336.0), Vector3(156.0, 4.5, 30.0), wall_col],
		["NorthWall", Vector3(236.0, 9.0, 3.0), Vector3(40.0, 4.5, -136.0), wall_col],
		["SouthHarborQuay", Vector3(236.0, 2.2, 4.0), Vector3(40.0, 1.1, 186.0), quay_col],
	]
	for seg: Array in segments:
		_box(seg[0], seg[1], seg[2], seg[3], bounds, box_fn, mat, 0.0, true)

	# High invisible containment above perimeter walls so flyers/jumpers stay inside Helios
	for inv: Array in [
		["WestSkyClip", Vector3(2.0, 90.0, 340.0), Vector3(-77.0, 48.0, 30.0)],
		["EastSkyClip", Vector3(2.0, 90.0, 340.0), Vector3(157.0, 48.0, 30.0)],
		["NorthSkyClip", Vector3(240.0, 90.0, 2.0), Vector3(40.0, 48.0, -137.0)],
		["SouthSkyClip", Vector3(240.0, 90.0, 2.0), Vector3(40.0, 48.0, 194.0)],
	]:
		var sb := StaticBody3D.new()
		sb.name = inv[0]
		sb.position = inv[2]
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = inv[1]
		cs.shape = bs
		sb.add_child(cs)
		bounds.add_child(sb)

	# Perimeter neon warning beacons & Sector boundary archways
	for bx: float in [-55.0, -10.0, 35.0, 80.0, 125.0]:
		var beacon := _box(
			"NorthBeacon_%d" % int(bx), Vector3(2.0, 0.6, 0.6),
			Vector3(bx, 9.2, -135.2), trim_col, bounds, box_fn, mat, 1.6
		)
		night_lamps.append(beacon)
	var arch_z: Array = [
		["SectorGate_North", Vector3(0.0, 0.0, -32.0), Color(0.12, 0.90, 1.0)],
		["SectorGate_Harbor", Vector3(0.0, 0.0, 108.0), Color(0.95, 0.52, 0.16)],
	]
	for g: Array in arch_z:
		var gp: Vector3 = g[1]
		_box(
			g[0] + "_L", Vector3(1.4, 9.0, 1.4),
			gp + Vector3(-11.0, 4.5, 0), wall_col, bounds, box_fn, mat, 0.0, true
		)
		_box(
			g[0] + "_R", Vector3(1.4, 9.0, 1.4),
			gp + Vector3(11.0, 4.5, 0), wall_col, bounds, box_fn, mat, 0.0, true
		)
		var g_beam := _box(
			g[0] + "_Top", Vector3(23.6, 1.4, 1.6),
			gp + Vector3(0, 9.2, 0), g[2], bounds, box_fn, mat, 1.4
		)
		night_lamps.append(g_beam)

	# Elevated Maglev Monorail Line along X = 32 (spanning Corporate -> Harbor) & moving Shuttle
	# Crown HeliosPrime (30, 80, -30) with Iconic Twin-Pylon Halo Orbital Ring Spire
	var halo_ring := MeshInstance3D.new()
	halo_ring.name = "HeliosHaloSpireRing"
	var h_torus := TorusMesh.new()
	h_torus.inner_radius = 20.0
	h_torus.outer_radius = 24.5
	h_torus.rings = 32
	h_torus.ring_segments = 12
	halo_ring.mesh = h_torus
	halo_ring.material_override = mat
	halo_ring.position = Vector3(30.0, 96.0, -30.0)
	halo_ring.rotation_degrees = Vector3(12.0, 0.0, -10.0)
	halo_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bounds.add_child(halo_ring)
	if DisplayServer.get_name() != "headless":
		halo_ring.set_instance_shader_parameter("instance_tint", Color(0.70, 0.84, 0.98))
		halo_ring.set_instance_shader_parameter("instance_emission", 1.35)
	_box(
		"HaloSpireCore", Vector3(4.5, 42.0, 4.5), Vector3(30.0, 98.0, -30.0),
		wall_col, bounds, box_fn, mat
	)
	var spire_beacon := _box(
		"HaloSpireBeacon", Vector3(1.2, 16.0, 1.2), Vector3(30.0, 126.0, -30.0),
		trim_col, bounds, box_fn, mat, 2.2
	)
	night_lamps.append(spire_beacon)

	_box(
		"MonorailDeck", Vector3(4.0, 1.0, 300.0),
		Vector3(32.0, 26.0, 25.0), wall_col, bounds, box_fn, mat, 0.0, true
	)
	var rail := _box(
		"MonorailGlow", Vector3(0.4, 0.3, 298.0),
		Vector3(32.0, 26.6, 25.0), trim_col, bounds, box_fn, mat, 1.8
	)
	night_lamps.append(rail)
	for pz: float in [-90.0, -45.0, 0.0, 45.0, 90.0, 135.0]:
		_box(
			"MonorailPillar_%d" % int(pz), Vector3(1.8, 26.0, 1.8),
			Vector3(32.0, 13.0, pz), quay_col, bounds, box_fn, mat, 0.0, true
		)

	var train := Node3D.new()
	train.name = "MaglevTrain"
	train.position = Vector3(32.0, 27.6, -40.0)
	bounds.add_child(train)
	_box("Coach1", Vector3(2.8, 2.2, 16.0), Vector3.ZERO, Color(0.86, 0.90, 0.96), train, box_fn, mat)
	_box(
		"CoachStripe", Vector3(2.9, 0.35, 15.6),
		Vector3(0, 0.3, 0), trim_col, train, box_fn, mat, 1.8
	)
	traffic_list.append({"node": train, "axis": "z", "speed": 36.0})

	# Real environment coastal hills, bay islands, & harbor cargo vessels across horizon
	var hill_col := Color(0.22, 0.34, 0.42)
	var ridge_col := Color(0.16, 0.25, 0.34)
	var horizon_hills: Array = [
		["WestRidge1", Vector3(48, 30, 120), Vector3(-140, 11, -20), ridge_col, 14.0],
		["WestRidge2", Vector3(54, 38, 130), Vector3(-146, 15, 100), hill_col, -12.0],
		["NorthRange1", Vector3(135, 42, 52), Vector3(-12, 16, -205), ridge_col, 8.0],
		["NorthRange2", Vector3(128, 34, 48), Vector3(115, 13, -200), hill_col, -9.0],
		["BayIsland1", Vector3(88, 22, 54), Vector3(-95, 7, 295), hill_col, 18.0],
		["BayIsland2", Vector3(96, 28, 58), Vector3(72, 10, 310), ridge_col, -16.0],
	]
	for h: Array in horizon_hills:
		var base := _box(h[0], h[1], h[2], h[3], bounds, box_fn, mat)
		base.rotation_degrees.y = float(h[4])
		base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pk := _box(
			str(h[0]) + "_Peak", (h[1] as Vector3) * Vector3(0.54, 0.78, 0.56),
			(h[2] as Vector3) + Vector3(0, (h[1] as Vector3).y * 0.62, 0), h[3], bounds, box_fn, mat
		)
		pk.rotation_degrees.y = float(h[4]) + 26.0
		pk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for bi in range(3):
		var boat := Node3D.new()
		boat.name = "HarborVessel_%d" % bi
		boat.position = Vector3(-70.0 + float(bi) * 65.0, 0.5, 225.0 + float(bi % 2) * 22.0)
		bounds.add_child(boat)
		_box(
			"Hull", Vector3(16.0, 2.2, 4.8), Vector3.ZERO,
			Color(0.26, 0.30, 0.36), boat, box_fn, mat
		)
		_box(
			"Bridge", Vector3(4.2, 2.8, 3.6), Vector3(-4.5, 2.2, 0),
			Color(0.86, 0.88, 0.92), boat, box_fn, mat
		)
		var b_light := _box(
			"NavBeacon", Vector3(0.4, 0.5, 0.4), Vector3(-4.5, 4.0, 0), trim_col, boat, box_fn, mat, 2.0
		)
		night_lamps.append(b_light)
		traffic_list.append({"node": boat, "axis": "x", "speed": 6.5 + float(bi) * 1.5})
