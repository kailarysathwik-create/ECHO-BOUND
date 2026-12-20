## Procedural city generator for the ECHOBOUND vertical slice level.
## Master HELIOS City using shared cel-shaded materials, primitive colliders,
## cached BoxMesh geometry, async navmesh baking, and lightweight parkour obstacles.
extends Node3D

const NPC_SCENE := preload("res://entities/npc/NPC.tscn")
const HELIOS_CITY_SCENE := preload("res://assets/environments/helios_city_v2/helios_city.tscn")
const CelLib := preload("res://materials/cel_material_library.gd")
const CityFurnitureScript := preload("res://levels/vertical_slice/city_furniture.gd")
const DayNightScript := preload("res://levels/vertical_slice/day_night_cycle.gd")
const KaiDenScript := preload("res://levels/vertical_slice/kai_den.gd")
const PhaseCScript := preload("res://levels/vertical_slice/rooftop_course.gd")

# ─── COLOR PALETTES ──────────────────────────────────────────────────────────

const CLEAN_WALL := Color(0.92, 0.94, 0.97)
const CLEAN_ACCENT := Color(0.10, 0.78, 0.90)
const CLEAN_WINDOW := Color(0.45, 0.80, 0.96)
const CLEAN_ROOF := Color(0.80, 0.83, 0.87)

const HARBOR_WALL := Color(0.36, 0.39, 0.44)
const HARBOR_ACCENT := Color(0.85, 0.52, 0.14)
const HARBOR_WINDOW := Color(0.24, 0.30, 0.36)
const HARBOR_ROOF := Color(0.29, 0.31, 0.34)

const WATER_TANK_COLOR := Color(0.62, 0.42, 0.22)
const SOLAR_PANEL_COLOR := Color(0.06, 0.11, 0.22)
const AC_UNIT_COLOR := Color(0.62, 0.64, 0.67)

const ROAD_COLOR := Color(0.17, 0.18, 0.20)
const SIDEWALK_COLOR := Color(0.56, 0.57, 0.60)
const ROAD_LINE_COLOR := Color(0.90, 0.78, 0.28)
const BARRIER_COLOR := Color(0.75, 0.78, 0.82)
const RAMP_COLOR := Color(0.62, 0.65, 0.69)

# Each entry: [name, size_x, height, size_z, pos_x, pos_z, district_type]
# district_type: 0 = Corporate/Commercial, 1 = Rooftop Courier, 2 = Harbor
const BUILDINGS := [
	# --- Rooftop Courier District (Spawn at -25, 10.05, 20) ---
	["CourierSpawn",    20.0, 10.0, 20.0, -25.0,  20.0, 1],
	["CourierBlock1",   15.0, 14.0, 15.0, -45.0,  15.0, 1],
	["CourierBlock2",   18.0, 18.0, 12.0, -15.0,  40.0, 1],
	["CourierBlock3",   12.0, 12.0, 20.0, -40.0,  35.0, 1],
	["CourierBlock4",   16.0, 20.0, 16.0,  -5.0,  20.0, 1],
	["CourierBlock5",   20.0,  8.0, 14.0, -25.0, -10.0, 1],
	["CourierBlock6",   14.0, 16.0, 12.0, -45.0,  -5.0, 1],

	# --- Corporate Core ---
	["HeliosPrime",     40.0, 80.0, 40.0,  30.0, -30.0, 0],
	["CorpTower1",      20.0, 50.0, 20.0,  75.0, -25.0, 0],
	["CorpTower2",      25.0, 60.0, 25.0,  15.0, -75.0, 0],
	["CorpTower3",      18.0, 45.0, 18.0,  60.0, -70.0, 0],
	["CorpTower4",      22.0, 55.0, 22.0, -15.0, -55.0, 0],

	# --- Commercial Core ---
	["CommPlaza1",      30.0, 15.0, 30.0, 100.0,  20.0, 0],
	["CommOffice1",     25.0, 25.0, 20.0,  85.0,  60.0, 0],
	["CommOffice2",     20.0, 30.0, 20.0,  50.0,  40.0, 0],
	["CommMall",        40.0, 12.0, 35.0,  60.0,  95.0, 0],
	["CommOffice3",     15.0, 28.0, 25.0, 115.0,  75.0, 0],
	["CommOffice4",     25.0, 22.0, 20.0,  10.0,  10.0, 0],

	# --- Industrial Harbor ---
	["HarborWhse1",     30.0, 12.0, 40.0, -40.0, 120.0, 2],
	["HarborWhse2",     35.0, 10.0, 25.0,  10.0, 140.0, 2],
	["HarborWhse3",     25.0, 14.0, 30.0,  60.0, 130.0, 2],
	["HarborOffice",    15.0,  8.0, 15.0,  95.0, 125.0, 2],
	["HarborCraneBase", 10.0,  5.0, 10.0, -15.0, 160.0, 2],
	["HarborCraneBase2",10.0,  5.0, 10.0,  45.0, 160.0, 2],
]

var nav_region: NavigationRegion3D
var day_night: Node
var _city_cel_mat: ShaderMaterial
var _cylinder_cel_mat: ShaderMaterial
var _box_mesh_cache: Dictionary = {}
var _flying_cars: Array[Dictionary] = []
var _night_windows: Array[MeshInstance3D] = []
var _night_lamps: Array[MeshInstance3D] = []
var _plaza_lights: Array[OmniLight3D] = []
var _city_elapsed: float = 0.0


func _ready() -> void:
	_init_shared_materials()

	nav_region = NavigationRegion3D.new()
	nav_region.name = "CityNavRegion"
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = 0.5
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nav_mesh.geometry_source_group_name = &"nav_source"
	nav_region.navigation_mesh = nav_mesh
	add_child(nav_region)

	_add_helios_city(nav_region)
	_build_ground(nav_region)
	_build_water()
	_build_all_buildings()
	_build_parkour_elements()

	CityFurnitureScript.populate(
		self, _get_box_mesh, _city_cel_mat, _night_lamps, _plaza_lights, _flying_cars
	)
	CityFurnitureScript.build_boundaries_and_transit(
		self, _get_box_mesh, _city_cel_mat, _night_lamps, _flying_cars
	)
	var phase_c := PhaseCScript.new()
	add_child(phase_c)
	phase_c.build(_get_box_mesh, CelLib.parkour_surface(), _city_cel_mat)
	_ensure_city_surface_collision_layers()

	day_night = DayNightScript.new()
	day_night.name = "DayNightCycle"
	add_child(day_night)
	var parent_node := get_parent()
	if parent_node:
		day_night.configure(
			parent_node.get_node_or_null("Sun") as DirectionalLight3D,
			parent_node.get_node_or_null("FillLight") as DirectionalLight3D,
			parent_node.get_node_or_null("WorldEnvironment") as WorldEnvironment,
			_city_cel_mat,
		)
	day_night.register_visuals(_night_windows, _night_lamps, _plaza_lights)
	_apply_pending_save(phase_c, parent_node)

	nav_region.bake_finished.connect(_on_nav_baked)
	nav_region.bake_navigation_mesh(true)


func _add_helios_city(parent: Node3D) -> void:
	var city_art := HELIOS_CITY_SCENE.instantiate() as Node3D
	city_art.name = "HeliosCityV2"
	city_art.position = Vector3(-18.0, -10.0, 20.0)
	city_art.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	city_art.add_to_group(&"nav_source")
	var imported_environment := city_art.get_node_or_null("Env") as WorldEnvironment
	if imported_environment:
		imported_environment.environment = null
	var imported_sun := city_art.get_node_or_null("Sun") as DirectionalLight3D
	if imported_sun:
		imported_sun.visible = false
	parent.add_child(city_art)
	_add_road_pedestrians(city_art)


func _add_road_pedestrians(city_art: Node3D) -> void:
	var prototypes: Array[Node3D] = []
	for child: Node in city_art.get_children():
		if child is Node3D and child.is_in_group(&"people") and child.position.y <= 0.01:
			prototypes.append(child as Node3D)
	if prototypes.is_empty():
		return

	var road_positions: Array[Vector3] = [
		Vector3(-18.0, 0.0, 8.0),
		Vector3(-10.0, 0.0, 8.0),
		Vector3(7.0, 0.0, 8.0),
		Vector3(15.0, 0.0, 8.0),
		Vector3(-18.0, 0.0, -16.0),
		Vector3(-10.0, 0.0, -16.0),
		Vector3(7.0, 0.0, -16.0),
		Vector3(15.0, 0.0, -16.0),
	]
	for index: int in road_positions.size():
		var pedestrian := prototypes[index % prototypes.size()].duplicate() as Node3D
		pedestrian.name = "RoadPedestrian_%02d" % index
		pedestrian.position = road_positions[index]
		pedestrian.set_meta("home", road_positions[index])
		pedestrian.set_meta("along", Vector3.BACK)
		pedestrian.set_meta("span", 4.0)
		pedestrian.set_meta("phase", float(index) * 1.7)
		pedestrian.add_to_group(&"people")
		city_art.add_child(pedestrian)


func _apply_pending_save(phase_c: Node, level_root: Node) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if not gm or not gm.pending_restore_save:
		return
	gm.pending_restore_save = false
	if day_night:
		day_night.set("time_hours", gm.saved_time_hours)
		if day_night.has_method("_apply_cycle"):
			day_night.call("_apply_cycle", true)
	if phase_c and phase_c.has_method("restore_beacons"):
		phase_c.call("restore_beacons", gm.saved_beacons)
	if level_root:
		var player := level_root.get_node_or_null("Player") as Node3D
		if player:
			player.call_deferred("set", "global_position", gm.saved_player_pos)


func _process(delta: float) -> void:
	_city_elapsed += delta
	_animate_imported_city(delta)

	for car_entry: Dictionary in _flying_cars:
		var mesh: Node3D = car_entry["node"]
		if bool(mesh.get_meta("traffic_stopped", false)):
			continue
		var axis: String = car_entry["axis"]
		var speed: float = car_entry["speed"]
		if axis == "x":
			mesh.position.x += speed * delta
			if mesh.position.x > 200.0:
				mesh.position.x = -120.0
			elif mesh.position.x < -120.0:
				mesh.position.x = 200.0
		else:
			mesh.position.z += speed * delta
			if mesh.position.z > 200.0:
				mesh.position.z = -120.0
			elif mesh.position.z < -120.0:
				mesh.position.z = 200.0


func handle_traffic_collision(body: Node3D, vehicle: Node3D) -> void:
	if not body.is_in_group(&"player") or bool(vehicle.get_meta("traffic_stopped", false)):
		return
	vehicle.set_meta("traffic_stopped", true)
	var impact_area: Area3D = vehicle.get_node_or_null("TrafficImpactArea") as Area3D
	if impact_area:
		impact_area.set_deferred("monitoring", false)
	if body.has_method("take_vehicle_impact"):
		body.call("take_vehicle_impact", vehicle.global_position)


func _ensure_city_surface_collision_layers() -> void:
	for node: Node in find_children("*", "StaticBody3D", true, false):
		var body: StaticBody3D = node as StaticBody3D
		body.collision_layer |= 1
		body.add_to_group(&"climbable_surface")


func _animate_imported_city(delta: float) -> void:
	if not nav_region:
		return
	var city_art := nav_region.get_node_or_null("HeliosCityV2")
	if not city_art:
		return

	for vehicle: Node3D in get_tree().get_nodes_in_group(&"traffic"):
		if not city_art.is_ancestor_of(vehicle) or not vehicle.has_meta("vel"):
			continue
		vehicle.position += vehicle.get_meta("vel") * delta
		vehicle.position.x = wrapf(vehicle.position.x, -140.0, 190.0)
		vehicle.position.z = wrapf(vehicle.position.z, -230.0, 130.0)

	for person: Node3D in get_tree().get_nodes_in_group(&"people"):
		if not city_art.is_ancestor_of(person) or not person.has_meta("span"):
			continue
		var span := float(person.get_meta("span"))
		var along: Vector3 = person.get_meta("along")
		var phase := float(person.get_meta("phase", 0.0))
		var t := fposmod((_city_elapsed + phase) * 1.1, span * 4.0)
		var forward := t < span * 2.0
		var offset := t - span if forward else span * 3.0 - t
		var home: Vector3 = person.get_meta("home")
		person.position = home + along * offset
		person.rotation.y = atan2(along.x, along.z) + (0.0 if forward else PI)
		var swing := sin((_city_elapsed + phase) * 5.5) * 0.5
		var left_leg := person.find_child("leg_l", true, false) as Node3D
		var right_leg := person.find_child("leg_r", true, false) as Node3D
		var left_arm := person.find_child("arm_l", true, false) as Node3D
		var right_arm := person.find_child("arm_r", true, false) as Node3D
		if left_leg:
			left_leg.rotation.x = swing
		if right_leg:
			right_leg.rotation.x = -swing
		if left_arm:
			left_arm.rotation.x = -swing * 0.8
		if right_arm:
			right_arm.rotation.x = swing * 0.8


func _init_shared_materials() -> void:
	_city_cel_mat = CelLib.architecture().duplicate() as ShaderMaterial
	_cylinder_cel_mat = CelLib.prop_outlined()


func _get_box_mesh(size: Vector3) -> BoxMesh:
	var key := "%.2f_%.2f_%.2f" % [size.x, size.y, size.z]
	if _box_mesh_cache.has(key):
		return _box_mesh_cache[key]
	var mesh := BoxMesh.new()
	mesh.size = size
	_box_mesh_cache[key] = mesh
	return mesh


func _on_nav_baked() -> void:
	_spawn_npcs()


func _spawn_npcs() -> void:
	var world := get_world_3d()
	var map_rid: RID = world.navigation_map if world else RID()
	var spawned: int = 0
	var attempts: int = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 2147

	while spawned < 24 and attempts < 110:
		attempts += 1
		var cx: float = rng.randf_range(-10.0, 115.0)
		var cz: float = rng.randf_range(-10.0, 115.0)
		if _is_inside_building_xz(cx, cz, 2.0):
			continue

		var pos := Vector3(cx, 0.3, cz)
		if map_rid.is_valid() and NavigationServer3D.map_is_active(map_rid):
			pos = NavigationServer3D.map_get_closest_point(map_rid, pos)
			if _is_inside_building_xz(pos.x, pos.z, 1.5):
				continue

		var npc: Node3D = NPC_SCENE.instantiate() as Node3D
		npc.position = pos + Vector3(0.0, 0.15, 0.0)
		add_child(npc)
		spawned += 1

	for rooftop_pt: Vector3 in [Vector3(-22.0, 10.15, 24.0), Vector3(-43.0, 14.15, 16.0)]:
		var roof_npc: Node3D = NPC_SCENE.instantiate() as Node3D
		roof_npc.position = rooftop_pt
		add_child(roof_npc)


func _is_inside_building_xz(x: float, z: float, margin: float) -> bool:
	for b: Array in BUILDINGS:
		var half_x: float = (b[1] as float) * 0.5 + margin
		var half_z: float = (b[3] as float) * 0.5 + margin
		var bx: float = b[4]
		var bz: float = b[5]
		if absf(x - bx) <= half_x and absf(z - bz) <= half_z:
			return true
	return false


# ═══════════════════════════════════════════════════════════════════════════════
#  GROUND & WATER
# ═══════════════════════════════════════════════════════════════════════════════

func _build_ground(parent: Node3D) -> void:
	var ground := StaticBody3D.new()
	ground.name = "GroundCollision"
	ground.position = Vector3(0.0, -0.25, 0.0)
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(500.0, 0.5, 500.0)
	ground_shape.shape = ground_box
	ground.add_child(ground_shape)
	parent.add_child(ground)
	ground.add_to_group(&"nav_source")


func _build_water() -> void:
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(500.0, 200.0)
	water_mesh.subdivide_width = 32
	water_mesh.subdivide_depth = 16

	var water := MeshInstance3D.new()
	water.name = "Ocean"
	water.mesh = water_mesh
	water.material_override = CelLib.water()
	water.position = Vector3(0.0, -10.1, 200.0)
	add_child(water)

	# Primitive floor collider under the harbor water surface
	var col_body := StaticBody3D.new()
	col_body.name = "OceanCollider"
	col_body.position = Vector3(0.0, -11.1, 200.0)
	var col_shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(500.0, 2.0, 200.0)
	col_shape.shape = box_shape
	col_body.add_child(col_shape)
	add_child(col_body)


# ═══════════════════════════════════════════════════════════════════════════════
#  STREETS & SIDEWALKS
# ═══════════════════════════════════════════════════════════════════════════════

func _build_streets(parent: Node3D) -> void:
	var streets_node := Node3D.new()
	streets_node.name = "Streets"
	streets_node.add_to_group(&"nav_source")
	parent.add_child(streets_node)

	_add_cel_box("MainAvenueX", Vector3(500, 0.06, 16), Vector3(0, 0.03, 0), ROAD_COLOR, streets_node, 0.0, true)
	_add_cel_box("MainAvenueXLine", Vector3(480, 0.08, 0.2), Vector3(0, 0.04, 0), ROAD_LINE_COLOR, streets_node, 0.3, false)
	_add_cel_box("MainAvenueZ", Vector3(16, 0.06, 500), Vector3(0, 0.03, 0), ROAD_COLOR, streets_node, 0.0, true)
	_add_cel_box("MainAvenueZLine", Vector3(0.2, 0.08, 480), Vector3(0, 0.04, 0), ROAD_LINE_COLOR, streets_node, 0.3, false)

	var cross_positions: Array[float] = [-100.0, -50.0, 50.0, 100.0]
	for i in cross_positions.size():
		_add_cel_box("CrossStreetZ_%d" % i, Vector3(500, 0.05, 10), Vector3(0, 0.025, cross_positions[i]), ROAD_COLOR, streets_node, 0.0, true)
		_add_cel_box("CrossStreetX_%d" % i, Vector3(10, 0.05, 500), Vector3(cross_positions[i], 0.025, 0), ROAD_COLOR, streets_node, 0.0, true)


func _build_sidewalks(parent: Node3D) -> void:
	var sw_node := Node3D.new()
	sw_node.name = "Sidewalks"
	sw_node.add_to_group(&"nav_source")
	parent.add_child(sw_node)

	_add_cel_box("SidewalkXN", Vector3(500, 0.2, 3.0), Vector3(0, 0.1, -9.5), SIDEWALK_COLOR, sw_node, 0.0, true)
	_add_cel_box("SidewalkXS", Vector3(500, 0.2, 3.0), Vector3(0, 0.1, 9.5), SIDEWALK_COLOR, sw_node, 0.0, true)
	_add_cel_box("SidewalkZW", Vector3(3.0, 0.2, 500), Vector3(-9.5, 0.1, 0), SIDEWALK_COLOR, sw_node, 0.0, true)
	_add_cel_box("SidewalkZE", Vector3(3.0, 0.2, 500), Vector3(9.5, 0.1, 0), SIDEWALK_COLOR, sw_node, 0.0, true)


# ═══════════════════════════════════════════════════════════════════════════════
#  BUILDINGS & DISTRICTS
# ═══════════════════════════════════════════════════════════════════════════════

func _build_all_buildings() -> void:
	var buildings_node := Node3D.new()
	buildings_node.name = "Buildings"
	add_child(buildings_node)
	_build_safehouse(buildings_node, Vector3(-18.0, 10.0, 20.0))


func _build_single_building(bname: String, sx: float, height: float, sz: float,
		px: float, pz: float, district: int, parent: Node3D) -> void:
	var bnode := Node3D.new()
	bnode.name = bname
	bnode.position = Vector3(px, 0, pz)
	parent.add_child(bnode)

	var wall_color := CLEAN_WALL if district != 2 else HARBOR_WALL
	var window_color := CLEAN_WINDOW if district != 2 else HARBOR_WINDOW
	var roof_color := CLEAN_ROOF if district != 2 else HARBOR_ROOF

	_add_cel_box("Body", Vector3(sx, height, sz), Vector3(0, height * 0.5, 0), wall_color, bnode, 0.0, true)

	var parapet_h: float = 0.5
	var parapet_thick: float = 0.4
	_add_cel_box("ParapetN", Vector3(sx + parapet_thick * 2.0, parapet_h, parapet_thick), Vector3(0, height + parapet_h * 0.5, -sz * 0.5), roof_color, bnode, 0.0, true)
	_add_cel_box("ParapetS", Vector3(sx + parapet_thick * 2.0, parapet_h, parapet_thick), Vector3(0, height + parapet_h * 0.5, sz * 0.5), roof_color, bnode, 0.0, true)
	_add_cel_box("ParapetE", Vector3(parapet_thick, parapet_h, sz), Vector3(sx * 0.5, height + parapet_h * 0.5, 0), roof_color, bnode, 0.0, true)
	_add_cel_box("ParapetW", Vector3(parapet_thick, parapet_h, sz), Vector3(-sx * 0.5, height + parapet_h * 0.5, 0), roof_color, bnode, 0.0, true)

	if district == 0:
		var trim_color: Color = Color(0.05, 0.92, 1.0) if int(absf(px + pz)) % 2 == 0 else Color(0.95, 0.18, 0.85)
		var trim_mi := _add_cel_box("NeonTrim", Vector3(sx + 0.12, 0.4, sz + 0.12), Vector3(0, height - 1.0, 0), trim_color, bnode, 1.8, false)
		_night_lamps.append(trim_mi)

	# Decorative flush window bands (no extra colliders needed — Body collider covers walls)
	if district != 2:
		var window_rows: int = int(height / 5.0)
		var strip_h: float = 1.5
		var strip_d: float = 0.1
		var strip_wx: float = sx * 0.8
		var strip_wz: float = sz * 0.8
		for row: int in range(window_rows):
			var wy: float = 4.0 + float(row) * (height - 4.0) / float(maxi(window_rows, 1))
			if wy >= height - 2.0:
				continue
			_night_windows.append(_add_cel_box("WinN_%d" % row, Vector3(strip_wx, strip_h, strip_d), Vector3(0, wy, -(sz * 0.5 + strip_d * 0.5)), window_color, bnode, 0.6, false))
			_night_windows.append(_add_cel_box("WinS_%d" % row, Vector3(strip_wx, strip_h, strip_d), Vector3(0, wy, sz * 0.5 + strip_d * 0.5), window_color, bnode, 0.6, false))
			_night_windows.append(_add_cel_box("WinE_%d" % row, Vector3(strip_d, strip_h, strip_wz), Vector3(sx * 0.5 + strip_d * 0.5, wy, 0), window_color, bnode, 0.6, false))
			_night_windows.append(_add_cel_box("WinW_%d" % row, Vector3(strip_d, strip_h, strip_wz), Vector3(-(sx * 0.5 + strip_d * 0.5), wy, 0), window_color, bnode, 0.6, false))

	if district == 1:
		_populate_rooftop_props(bnode, sx, height, sz)


func _populate_rooftop_props(parent: Node3D, sx: float, height: float, sz: float) -> void:
	var area: float = sx * sz
	if area > 100.0:
		_build_water_tank(parent, Vector3(-sx / 3.0, height, -sz / 3.0))
		_build_ac_unit(parent, Vector3(sx / 3.0, height, sz / 4.0))
		_build_solar_panel(parent, Vector3(0.0, height, -sz / 4.0))
	if area > 200.0:
		_build_water_tank(parent, Vector3(sx / 4.0, height, -sz / 3.0))
		_build_ac_unit(parent, Vector3(-sx / 4.0, height, sz / 3.0))
		_build_solar_panel(parent, Vector3(sx / 4.0, height, sz / 4.0))


func _build_water_tank(parent: Node3D, pos: Vector3) -> void:
	var tank_h: float = 3.0
	var tank_r: float = 2.0
	var cyl_mesh := CylinderMesh.new()
	cyl_mesh.top_radius = tank_r
	cyl_mesh.bottom_radius = tank_r
	cyl_mesh.height = tank_h
	cyl_mesh.radial_segments = 16

	var inst := MeshInstance3D.new()
	inst.name = "WaterTank"
	inst.mesh = cyl_mesh
	inst.material_override = _cylinder_cel_mat
	inst.position = pos + Vector3(0, tank_h * 0.5, 0)

	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = tank_r
	shape.height = tank_h
	col.shape = shape
	body.add_child(col)
	inst.add_child(body)
	parent.add_child(inst)
	if DisplayServer.get_name() != "headless":
		inst.set_instance_shader_parameter("instance_tint", WATER_TANK_COLOR)


func _build_ac_unit(parent: Node3D, pos: Vector3) -> void:
	_add_cel_box("ACUnit", Vector3(2, 1.5, 2), pos + Vector3(0, 0.75, 0), AC_UNIT_COLOR, parent, 0.0, true)


func _build_solar_panel(parent: Node3D, pos: Vector3) -> void:
	_add_cel_box("SolarStand", Vector3(0.4, 0.7, 0.4), pos + Vector3(0, 0.35, 0), AC_UNIT_COLOR, parent, 0.0, true)
	var p: MeshInstance3D = _add_cel_box("SolarPanel", Vector3(3, 0.12, 2), pos + Vector3(0, 0.9, 0), SOLAR_PANEL_COLOR, parent, 0.0, true)
	p.rotation_degrees.x = 24.0


func _populate_harbor_props(parent: Node3D) -> void:
	for i in range(5):
		_build_shipping_container(parent, Vector3(-30.0 + float(i) * 4.0, 0.0, 160.0), Color(0.8, 0.22, 0.22))
		_build_shipping_container(parent, Vector3(-30.0 + float(i) * 4.0, 2.5, 160.0), Color(0.22, 0.44, 0.85))
	for i in range(4):
		_build_shipping_container(parent, Vector3(20.0 + float(i) * 4.0, 0.0, 155.0), Color(0.85, 0.62, 0.14))


func _build_shipping_container(parent: Node3D, pos: Vector3, color: Color) -> void:
	_add_cel_box("Container", Vector3(6, 2.5, 2.5), pos + Vector3(0, 1.25, 0), color, parent, 0.0, true)


# ═══════════════════════════════════════════════════════════════════════════════
#  PARKOUR ELEMENTS
# ═══════════════════════════════════════════════════════════════════════════════

func _build_parkour_elements() -> void:
	var pk_node := Node3D.new()
	pk_node.name = "ParkourElements"
	add_child(pk_node)

	# Wall run & parallel wall-leap alleys (designated WallRunSurface Layer 2 + group)
	_add_cel_box("WallRunAlley1", Vector3(0.5, 8, 13), Vector3(-16.0, 12, 30), Color(0.48, 0.42, 0.66), pk_node, 0.3, true, true)
	_add_cel_box("WallRunAlley2", Vector3(0.5, 8, 13), Vector3(-12.2, 12, 33), Color(0.48, 0.42, 0.66), pk_node, 0.3, true, true)
	for si: int in range(6):
		_add_cel_box("AlleySeamL_%d" % si, Vector3(0.06, 7.0, 0.10), Vector3(-15.72, 12.0, 25.0 + float(si) * 2.0), CLEAN_ACCENT, pk_node, 1.3, false)
		_add_cel_box("AlleySeamR_%d" % si, Vector3(0.06, 7.0, 0.10), Vector3(-12.48, 12.0, 28.0 + float(si) * 2.0), CLEAN_ACCENT, pk_node, 1.3, false)

	# Ramps
	var ramp1: MeshInstance3D = _add_cel_box("Ramp1", Vector3(4, 0.5, 10), Vector3(-15, 5, 20), RAMP_COLOR, pk_node, 0.0, true)
	ramp1.rotation_degrees.x = -25.0

	var ramp2: MeshInstance3D = _add_cel_box("Ramp2", Vector3(4, 0.5, 10), Vector3(-35, 15, 20), RAMP_COLOR, pk_node, 0.0, true)
	ramp2.rotation_degrees.z = 25.0

	# Rooftop stepping stones + vault hurdles + mantle tiers
	_add_cel_box("GapStep1", Vector3(3, 0.5, 3), Vector3(-35, 12, 20), CLEAN_ROOF, pk_node, 0.0, true)
	_add_cel_box("GapStep2", Vector3(3, 0.5, 3), Vector3(-35, 14, 15), CLEAN_ROOF, pk_node, 0.0, true)
	_add_cel_box("VaultBlock1", Vector3(2.4, 0.9, 0.4), Vector3(-21.5, 10.45, 13.5), Color(0.95, 0.72, 0.29), pk_node, 0.35, true)
	_add_cel_box("VaultHurdle2", Vector3(2.6, 0.85, 0.35), Vector3(-28.5, 10.425, 16.0), Color(0.95, 0.72, 0.29), pk_node, 0.35, true)
	_add_cel_box("RooftopMantleStep", Vector3(3.6, 1.8, 3.0), Vector3(-21.0, 10.9, 25.5), CLEAN_ROOF, pk_node, 0.0, true)

	# Rooftop Climb Rung Tower & Rear Wall-Leap Deck
	_add_cel_box("RooftopClimbTower", Vector3(4.2, 8.0, 2.5), Vector3(-25.0, 14.0, 35.5), Color(0.48, 0.42, 0.66), pk_node, 0.2, true)
	for ri: int in range(12):
		_add_cel_box("RoofClimbRung_%d" % ri, Vector3(4.0, 0.08, 0.10), Vector3(-25.0, 10.6 + float(ri) * 0.6, 34.2), CLEAN_ACCENT, pk_node, 1.4, false)
	_add_cel_box("WallLeapBackDeck", Vector3(4.5, 0.45, 3.2), Vector3(-25.0, 13.8, 30.2), Color(0.16, 0.85, 0.68), pk_node, 0.35, true)

	# Slide barriers (0.95m clearance underneath for Slide/Crouch; 1.95m top height for Vaulting over!)
	_add_cel_box("SlideBarrier1", Vector3(6, 1.0, 0.5), Vector3(-25, 11.45, 28), BARRIER_COLOR, pk_node, 0.0, true)
	_add_cel_box("SlideBarrier2", Vector3(6, 1.0, 0.5), Vector3(-25, 11.45, 12), BARRIER_COLOR, pk_node, 0.0, true)

	# Pipes for vertical wall-runs / climbs
	_add_cel_box("ClimbPipe1", Vector3(0.4, 20, 0.4), Vector3(-15.2, 10, 14.5), Color(1.0, 0.16, 0.22), pk_node, 1.5, true)
	_add_cel_box("ClimbPipe2", Vector3(0.4, 20, 0.4), Vector3(-34.8, 10, 20), Color(1.0, 0.16, 0.22), pk_node, 1.5, true)


# ═══════════════════════════════════════════════════════════════════════════════
#  SHARED CEL MESH + PRIMITIVE COLLIDER HELPER
# ═════════════════════════════════════════════════════════════════════════════

func _add_cel_box(bname: String, size: Vector3, pos: Vector3, color: Color,
		parent: Node3D, emissive: float = 0.0, with_collision: bool = true,
		is_wall_run_surface: bool = false) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = bname
	inst.mesh = _get_box_mesh(size)
	inst.position = pos
	inst.material_override = _city_cel_mat

	if with_collision:
		var body := StaticBody3D.new()
		if is_wall_run_surface:
			body.collision_layer = 3
			body.add_to_group(&"wall_run_surface")
		var col := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		col.shape = box_shape
		body.add_child(col)
		inst.add_child(body)

	parent.add_child(inst)
	if DisplayServer.get_name() != "headless":
		inst.set_instance_shader_parameter("instance_tint", color)
		inst.set_instance_shader_parameter("instance_emission", emissive)
	return inst


func _spawn_steam_vent(pos: Vector3) -> void:
	var cpu := CPUParticles3D.new()
	cpu.amount = 20
	cpu.lifetime = 3.5
	cpu.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cpu.emission_box_extents = Vector3(2, 0.1, 2)
	cpu.direction = Vector3(0, 1, 0)
	cpu.gravity = Vector3(0, 0.5, 0)
	cpu.initial_velocity_min = 1.0
	cpu.initial_velocity_max = 2.0
	cpu.scale_amount_min = 1.0
	cpu.scale_amount_max = 3.5
	cpu.color = Color(0.85, 0.88, 0.95, 0.22)
	cpu.position = pos

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	var quad := QuadMesh.new()
	quad.material = mat
	cpu.mesh = quad
	add_child(cpu)


func _build_safehouse(parent: Node3D, base_pos: Vector3) -> void:
	var sh := KaiDenScript.new()
	sh.position = base_pos
	parent.add_child(sh)
	sh.build(_get_box_mesh, _city_cel_mat, _night_lamps)


func _spawn_holograms() -> void:
	var holo := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.0, 0.85, 1.0, 0.55)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mesh := QuadMesh.new()
	mesh.size = Vector2(80, 80)
	mesh.material = mat
	holo.mesh = mesh
	holo.position = Vector3(100, 120, 50)
	holo.rotation_degrees = Vector3(0, 45, 0)
	add_child(holo)

	var holo2 := holo.duplicate() as MeshInstance3D
	var mat2 := mat.duplicate() as StandardMaterial3D
	mat2.albedo_color = Color(1.0, 0.1, 0.8, 0.45)
	var mesh2 := QuadMesh.new()
	mesh2.size = Vector2(100, 30)
	mesh2.material = mat2
	holo2.mesh = mesh2
	holo2.position = Vector3(30, 80, 80)
	holo2.rotation_degrees = Vector3(0, -30, 0)
	add_child(holo2)


func _spawn_flying_cars() -> void:
	var car_mesh := _get_box_mesh(Vector3(2.0, 0.5, 4.0))

	var car1 := MeshInstance3D.new()
	car1.name = "FlyingCar1"
	car1.mesh = car_mesh
	car1.material_override = _city_cel_mat
	car1.position = Vector3(-100, 40, 50)
	add_child(car1)
	if DisplayServer.get_name() != "headless":
		car1.set_instance_shader_parameter("instance_tint", Color(1.0, 0.25, 0.15))
		car1.set_instance_shader_parameter("instance_emission", 2.2)
	_flying_cars.append({"node": car1, "axis": "x", "speed": 60.0})

	var car2 := MeshInstance3D.new()
	car2.name = "FlyingCar2"
	car2.mesh = car_mesh
	car2.material_override = _city_cel_mat
	car2.position = Vector3(150, 60, 20)
	add_child(car2)
	if DisplayServer.get_name() != "headless":
		car2.set_instance_shader_parameter("instance_tint", Color(0.15, 0.85, 1.0))
		car2.set_instance_shader_parameter("instance_emission", 2.2)
	_flying_cars.append({"node": car2, "axis": "z", "speed": 80.0})
