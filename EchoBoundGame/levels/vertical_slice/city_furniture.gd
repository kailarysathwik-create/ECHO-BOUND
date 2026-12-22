class_name CityFurniture
extends Node
## Furnishes Helios City with Sculta low-poly cel-shaded streetlamps, cyber-kiosks,
## benches, planters, rooftop turbines, skybridges, cyber sedans, Maglev Express, & strict bounds.

const CelLib := preload("res://materials/cel_material_library.gd")
const SCIFI_CRATE_SCENE := preload("res://assets/props/scifi_crate/SciFiCrate.tscn")
const SEDAN_SCENE := preload("res://assets/vehicles/cyber_sedan.glb")
const MAGLEV_SCENE := preload("res://assets/vehicles/maglev_train.glb")
const LAMP_SCENE := preload("res://assets/city/street_lamp.glb")
const KIOSK_SCENE := preload("res://assets/city/cyber_kiosk.glb")
const TURBINE_SCENE := preload("res://assets/city/rooftop_turbine.glb")
const PYLON_SCENE := preload("res://assets/city/perimeter_pylon.glb")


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
	_build_streetlamps(furn, night_lamps, plaza_lights)
	_build_kiosks_and_benches(furn, box_fn, mat, night_lamps)
	_build_trees_and_planters(furn, box_fn, mat)
	_build_rooftop_catwalks_and_signs(furn, box_fn, mat, night_lamps)
	_build_city_improv_props(furn, box_fn, mat, night_lamps)
	_build_street_traffic(city, traffic_list)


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


static func _spawn_sculta_prop(
	scene: PackedScene,
	node_name: String,
	pos: Vector3,
	parent: Node3D,
	tint: Color = Color.WHITE,
	rot_y: float = 0.0,
) -> Node3D:
	var inst := scene.instantiate() as Node3D if scene else Node3D.new()
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees.y = rot_y
	parent.add_child(inst)
	CelLib.apply_sculta_cel(inst, tint, 2.0)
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
	night_lamps: Array[MeshInstance3D],
	plaza_lights: Array[OmniLight3D],
) -> void:
	var spots: Array[Vector3] = []
	for d: float in [-40.0, -18.0, 18.0, 42.0, 72.0]:
		spots.append(Vector3(d, 0.2, -9.2))
		spots.append(Vector3(d, 0.2, 9.2))
		spots.append(Vector3(-9.2, 0.2, d))
		spots.append(Vector3(9.2, 0.2, d))

	var omni_budget: int = 6
	for i in spots.size():
		var p: Vector3 = spots[i]
		var rot_y: float = 90.0 if absf(p.x) < 12.0 else 0.0
		var lamp := _spawn_sculta_prop(
			LAMP_SCENE, "StreetLamp_%d" % i, p, parent, Color.WHITE, rot_y
		)
		var glow_node := lamp.find_child("head_glow", true, false) as MeshInstance3D
		if glow_node:
			night_lamps.append(glow_node)
		if omni_budget > 0 and i % 3 == 0:
			omni_budget -= 1
			var ol := OmniLight3D.new()
			ol.light_color = Color(1.0, 0.84, 0.55)
			ol.omni_range = 17.0
			ol.light_energy = 0.0
			ol.visible = false
			ol.position = Vector3(0.0, 5.4, 0.0)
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
		var rot_y: float = 90.0 if ki < 3 or ki == 6 else 0.0
		var k_node := _spawn_sculta_prop(
			KIOSK_SCENE, "HoloKiosk_%d" % ki, kiosk_pts[ki], parent, Color.WHITE, rot_y
		)
		k_node.add_to_group(&"city_poi")
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.1, 2.7, 0.9)
		cs.shape = bs
		cs.position = Vector3(0.0, 1.35, 0.0)
		sb.add_child(cs)
		k_node.add_child(sb)
		var scr := k_node.find_child("screen", true, false) as MeshInstance3D
		if scr:
			night_lamps.append(scr)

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


static func _build_city_improv_props(
	parent: Node3D,
	box_fn: Callable,
	mat: ShaderMaterial,
	night_lamps: Array[MeshInstance3D],
) -> void:
	# Sculta rooftop turbine units across courier & corporate roofs
	for idx in 6:
		var pts: Array[Vector3] = [
			Vector3(-48.0, 14.0, 18.0), Vector3(-5.0, 20.0, 14.5),
			Vector3(12.0, 22.0, 6.0), Vector3(52.0, 30.0, 36.0),
			Vector3(82.0, 25.0, 62.0), Vector3(-42.0, 12.0, 112.0),
		]
		var turb := _spawn_sculta_prop(
			TURBINE_SCENE, "RoofTurbine_%d" % idx, pts[idx], parent, Color.WHITE, float(idx) * 45.0
		)
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.4, 1.8, 2.4)
		cs.shape = bs
		cs.position = Vector3(0.0, 0.9, 0.0)
		sb.add_child(cs)
		turb.add_child(sb)

	# Elevated pedestrian corporate skybridges + avenue neon storefronts + parked cyber sedans
	_box(
		"SkybridgeCorpA", Vector3(28.0, 0.5, 3.6), Vector3(52.0, 34.0, -28.0),
		Color(0.28, 0.34, 0.44), parent, box_fn, mat, 0.0, true
	)
	night_lamps.append(_box(
		"SkybridgeTrimA", Vector3(27.5, 0.25, 3.8), Vector3(52.0, 33.7, -28.0),
		Color(0.14, 0.92, 1.0), parent, box_fn, mat, 1.7
	))
	_box(
		"SkybridgeCommB", Vector3(3.6, 0.5, 22.0), Vector3(85.0, 18.0, 40.0),
		Color(0.28, 0.34, 0.44), parent, box_fn, mat, 0.0, true
	)

	var awnings: Array = [
		[Vector3(10.0, 4.2, -1.0), Color(0.14, 0.94, 1.0)],
		[Vector3(60.0, 4.2, 78.0), Color(0.98, 0.34, 0.72)],
		[Vector3(86.0, 4.2, 49.0), Color(1.0, 0.68, 0.24)],
	]
	for ai in awnings.size():
		var a_mi := _box(
			"StoreAwning_%d" % ai, Vector3(12.0, 0.35, 2.8),
			awnings[ai][0], awnings[ai][1], parent, box_fn, mat, 1.5
		)
		night_lamps.append(a_mi)

	var parked: Array = [
		[Vector3(18.0, 0.0, 6.8), Color(0.18, 0.72, 0.92), 180.0],
		[Vector3(68.0, 0.0, -6.8), Color(0.92, 0.42, 0.24), 0.0],
		[Vector3(6.8, 0.0, 36.0), Color(0.78, 0.84, 0.92), -90.0],
	]
	for pi in parked.size():
		var pk := _spawn_sculta_prop(
			SEDAN_SCENE, "ParkedSedan_%d" % pi, parked[pi][0],
			parent, parked[pi][1], parked[pi][2]
		)
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(4.1, 1.3, 1.85)
		cs.shape = bs
		cs.position = Vector3(0.0, 0.65, 0.0)
		sb.add_child(cs)
		pk.add_child(sb)

	# Sector-07 Phase E Facility Access Gate on CommPlaza1 (100, 15, 20)
	_box(
		"Sector07GateFrame", Vector3(0.6, 4.6, 5.2), Vector3(106.0, 17.3, 20.0),
		Color(0.18, 0.22, 0.30), parent, box_fn, mat, 0.0, true
	)
	var gate_core := _box(
		"Sector07GateBeacon", Vector3(0.4, 3.6, 3.8), Vector3(105.6, 17.0, 20.0),
		Color(0.96, 0.22, 0.72), parent, box_fn, mat, 2.2
	)
	night_lamps.append(gate_core)


static func _build_street_traffic(
	city: Node3D,
	traffic_list: Array[Dictionary],
) -> void:
	# Aligned strictly onto outer asphalt avenues (x/z = +/-58..66), clear of Central Core buildings
	var lanes: Array = [
		["CruiserX_0", Vector3(-60.0, 0.02, 58.0), "x", 16.0, Color(0.18, 0.82, 0.96), 0.0],
		["CruiserX_1", Vector3(45.0, 0.02, -58.0), "x", -17.0, Color(0.95, 0.42, 0.22), 180.0],
		["CruiserZ_0", Vector3(58.0, 0.02, -70.0), "z", 18.0, Color(0.92, 0.78, 0.28), -90.0],
		["CruiserZ_1", Vector3(-58.0, 0.02, 80.0), "z", -16.0, Color(0.28, 0.92, 0.62), 90.0],
	]
	for entry: Array in lanes:
		var car := _spawn_sculta_prop(
			SEDAN_SCENE, entry[0], entry[1], city, entry[4], float(entry[5])
		)
		traffic_list.append({
			"node": car,
			"axis": entry[2],
			"speed": entry[3],
			"cur_speed": entry[3],
			"kind": "car",
			"stop_t": 0.0,
		})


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
	var warn_col := Color(1.0, 0.34, 0.20)
	var quay_col := Color(0.34, 0.36, 0.40)

	# Perimeter seawall / containment around playable bounds [-106..182, -228..186]
	var segments: Array = [
		["WestWall", Vector3(3.0, 14.0, 418.0), Vector3(-106.0, 7.0, -21.0), wall_col],
		["EastWall", Vector3(3.0, 14.0, 418.0), Vector3(182.0, 7.0, -21.0), wall_col],
		["NorthWall", Vector3(292.0, 14.0, 3.0), Vector3(38.0, 7.0, -228.0), wall_col],
		["SouthHarborQuay", Vector3(292.0, 10.0, 4.0), Vector3(38.0, 5.0, 186.0), quay_col],
	]
	for seg: Array in segments:
		_box(seg[0], seg[1], seg[2], seg[3], bounds, box_fn, mat, 0.0, true)

	for inv: Array in [
		["WestSkyClip", Vector3(2.0, 140.0, 428.0), Vector3(-105.0, 68.0, -21.0)],
		["EastSkyClip", Vector3(2.0, 140.0, 428.0), Vector3(181.0, 68.0, -21.0)],
		["NorthSkyClip", Vector3(296.0, 140.0, 2.0), Vector3(38.0, 68.0, -227.0)],
		["SouthSkyClip", Vector3(296.0, 140.0, 2.0), Vector3(38.0, 68.0, 185.0)],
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

	# Sculta quarantine perimeter pylons + warning strips
	var pylon_pts: Array[Vector3] = [
		Vector3(-103.0, 0.0, -225.0), Vector3(179.0, 0.0, -225.0),
		Vector3(-103.0, 0.0, 183.0), Vector3(179.0, 0.0, 183.0),
		Vector3(38.0, 0.0, -225.0), Vector3(38.0, 0.0, 183.0),
	]
	for pi in pylon_pts.size():
		var pyl := _spawn_sculta_prop(
			PYLON_SCENE, "PerimeterPylon_%d" % pi, pylon_pts[pi], bounds
		)
		var bcn := pyl.find_child("beacon", true, false) as MeshInstance3D
		if bcn:
			night_lamps.append(bcn)

	for bx: float in [-85.0, -55.0, -10.0, 35.0, 80.0, 125.0, 165.0]:
		var beacon := _box(
			"NorthBeacon_%d" % int(bx), Vector3(2.4, 0.55, 0.6),
			Vector3(bx, 14.2, -227.2), warn_col, bounds, box_fn, mat, 1.4
		)
		night_lamps.append(beacon)
	var arch_z: Array = [
		["SectorGate_North", Vector3(0.0, 0.0, -46.0), Color(0.157, 0.725, 0.910)],
		["SectorGate_Harbor", Vector3(0.0, 0.0, 92.0), Color(0.914, 0.643, 0.373)],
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
			g[0] + "_Top", Vector3(23.6, 1.15, 1.5),
			gp + Vector3(0, 9.1, 0), g[2], bounds, box_fn, mat, 0.28
		)
		_box(
			g[0] + "_Cap", Vector3(24.6, 0.55, 1.95),
			gp + Vector3(0, 9.9, 0), wall_col, bounds, box_fn, mat, 0.0, false
		)
		for sx in [-10.8, 10.8]:
			_box(
				g[0] + "_Collar_%d" % int(sx), Vector3(2.0, 1.6, 2.0),
				gp + Vector3(sx, 8.9, 0), wall_col, bounds, box_fn, mat, 0.0, false
			)
		night_lamps.append(g_beam)

	# Grounded Iconic Twin-Ring Helios Halo Spire rising cleanly from Skyline plaza
	var spire_pos := Vector3(48.0, 0.0, -66.0)
	var halo_ring := MeshInstance3D.new()
	halo_ring.name = "HeliosHaloSpireRing"
	var h_torus := TorusMesh.new()
	h_torus.inner_radius = 20.0
	h_torus.outer_radius = 24.5
	h_torus.rings = 32
	h_torus.ring_segments = 12
	halo_ring.mesh = h_torus
	halo_ring.material_override = mat
	halo_ring.position = spire_pos + Vector3(0.0, 96.0, 0.0)
	halo_ring.rotation_degrees = Vector3(12.0, 0.0, -10.0)
	halo_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bounds.add_child(halo_ring)
	if DisplayServer.get_name() != "headless":
		halo_ring.set_instance_shader_parameter("instance_tint", Color(0.66, 0.78, 0.88))
		halo_ring.set_instance_shader_parameter("instance_emission", 0.38)
	var inner_ring := MeshInstance3D.new()
	inner_ring.name = "HeliosHaloInnerRing"
	var i_torus := TorusMesh.new()
	i_torus.inner_radius = 11.0
	i_torus.outer_radius = 13.0
	i_torus.rings = 24
	i_torus.ring_segments = 10
	inner_ring.mesh = i_torus
	inner_ring.material_override = mat
	inner_ring.position = spire_pos + Vector3(0.0, 82.0, 0.0)
	inner_ring.rotation_degrees = Vector3(-8.0, 0.0, 6.0)
	inner_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bounds.add_child(inner_ring)
	if DisplayServer.get_name() != "headless":
		inner_ring.set_instance_shader_parameter("instance_tint", trim_col)
		inner_ring.set_instance_shader_parameter("instance_emission", 0.55)
	_box(
		"HaloSpirePlinth", Vector3(15.0, 2.2, 15.0), spire_pos + Vector3(0.0, 1.1, 0.0),
		quay_col, bounds, box_fn, mat, 0.0, true
	)
	_box(
		"HaloSpireBase", Vector3(10.0, 12.0, 10.0), spire_pos + Vector3(0.0, 6.0, 0.0),
		wall_col, bounds, box_fn, mat, 0.0, true
	)
	_box(
		"HaloSpireCore", Vector3(4.5, 118.0, 4.5), spire_pos + Vector3(0.0, 59.0, 0.0),
		wall_col, bounds, box_fn, mat
	)
	for fin_dir: Vector2 in [
		Vector2(1.0, 0.0), Vector2(-1.0, 0.0), Vector2(0.0, 1.0), Vector2(0.0, -1.0)
	]:
		_box(
			"HaloSpireFin_%d_%d" % [int(fin_dir.x), int(fin_dir.y)],
			Vector3(2.8, 74.0, 0.9) if absf(fin_dir.x) > 0.5 else Vector3(0.9, 74.0, 2.8),
			spire_pos + Vector3(fin_dir.x * 3.1, 39.0, fin_dir.y * 3.1),
			quay_col, bounds, box_fn, mat, 0.0, false
		)
	var spire_beacon := _box(
		"HaloSpireBeacon", Vector3(1.2, 16.0, 1.2), spire_pos + Vector3(0.0, 126.0, 0.0),
		trim_col, bounds, box_fn, mat, 1.35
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
	train.position = Vector3(32.0, 26.55, -40.0)
	bounds.add_child(train)
	_spawn_sculta_prop(MAGLEV_SCENE, "CoachFront", Vector3(0, 0, 5.0), train)
	_spawn_sculta_prop(MAGLEV_SCENE, "CoachRear", Vector3(0, 0, -5.0), train)
	traffic_list.append({"node": train, "axis": "z", "speed": 40.0, "kind": "train"})

	# Coastal hills, bay islands, & harbor cargo vessels across horizon
	var hill_col := Color(0.22, 0.34, 0.42)
	var ridge_col := Color(0.16, 0.25, 0.34)
	var horizon_hills: Array = [
		["WestRidge1", Vector3(48, 30, 120), Vector3(-170, 11, -20), ridge_col, 14.0],
		["WestRidge2", Vector3(54, 38, 130), Vector3(-176, 15, 100), hill_col, -12.0],
		["NorthRange1", Vector3(145, 42, 52), Vector3(-12, 16, -295), ridge_col, 8.0],
		["NorthRange2", Vector3(138, 34, 48), Vector3(120, 13, -290), hill_col, -9.0],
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
			"NavBeacon", Vector3(0.4, 0.5, 0.4),
			Vector3(-4.5, 4.0, 0), trim_col, boat, box_fn, mat, 2.0
		)
		night_lamps.append(b_light)
		traffic_list.append({
			"node": boat, "axis": "x", "speed": 6.5 + float(bi) * 1.5, "kind": "boat"
		})
