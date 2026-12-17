## Procedural city generator for the ECHOBOUND vertical slice level.
## Master HELIOS City using shared cel-shaded materials, primitive colliders,
## cached BoxMesh geometry, async navmesh baking, and lightweight parkour obstacles.
extends Node3D

const CEL_SHADER := preload("res://shaders/cel_shaded.gdshader")
const OUTLINE_SHADER := preload("res://shaders/cel_outline.gdshader")
const WATER_SHADER := preload("res://shaders/cel_water.gdshader")
const NPC_SCENE := preload("res://entities/npc/NPC.tscn")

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

const GROUND_COLOR := Color(0.24, 0.25, 0.28)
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
var _city_cel_mat: ShaderMaterial
var _cylinder_cel_mat: ShaderMaterial
var _box_mesh_cache: Dictionary = {}
var _flying_cars: Array[Dictionary] = []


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

	_build_ground(nav_region)
	_build_streets(nav_region)
	_build_sidewalks(nav_region)
	_build_water()
	_build_all_buildings()
	_build_parkour_elements()

	_spawn_steam_vent(Vector3(30, 2, -30))
	_spawn_steam_vent(Vector3(-40, 2, 120))
	_spawn_holograms()
	_spawn_flying_cars()

	nav_region.bake_finished.connect(_on_nav_baked)
	nav_region.bake_navigation_mesh(true)


func _process(delta: float) -> void:
	for car_entry: Dictionary in _flying_cars:
		var mesh: MeshInstance3D = car_entry["node"]
		var axis: String = car_entry["axis"]
		var speed: float = car_entry["speed"]
		if axis == "x":
			mesh.position.x += speed * delta
			if mesh.position.x > 200.0:
				mesh.position.x = -120.0
		else:
			mesh.position.z += speed * delta
			if mesh.position.z > 200.0:
				mesh.position.z = -120.0


func _init_shared_materials() -> void:
	_city_cel_mat = ShaderMaterial.new()
	_city_cel_mat.shader = CEL_SHADER
	_city_cel_mat.set_shader_parameter("use_box_edge_lines", true)
	_city_cel_mat.set_shader_parameter("edge_thickness", 1.45)
	_city_cel_mat.set_shader_parameter("edge_strength", 0.65)
	_city_cel_mat.set_shader_parameter("rim_strength", 0.25)
	_city_cel_mat.set_shader_parameter("rim_color", Color(1.0, 0.72, 0.42))

	var outline_pass := ShaderMaterial.new()
	outline_pass.shader = OUTLINE_SHADER
	outline_pass.set_shader_parameter("outline_width", 0.012)
	outline_pass.set_shader_parameter("distance_scale", 0.001)
	outline_pass.set_shader_parameter("max_width", 0.045)

	_cylinder_cel_mat = ShaderMaterial.new()
	_cylinder_cel_mat.shader = CEL_SHADER
	_cylinder_cel_mat.set_shader_parameter("use_box_edge_lines", false)
	_cylinder_cel_mat.set_shader_parameter("rim_strength", 0.28)
	_cylinder_cel_mat.next_pass = outline_pass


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

	while spawned < 18 and attempts < 80:
		attempts += 1
		var cx: float = rng.randf_range(-10.0, 115.0)
		var cz: float = rng.randf_range(-10.0, 95.0)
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
	var ground: MeshInstance3D = _add_cel_box("Ground", Vector3(500, 0.5, 500), Vector3(0, -0.25, 0), GROUND_COLOR, parent, 0.0, true)
	ground.add_to_group(&"nav_source")


func _build_water() -> void:
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(500.0, 200.0)
	water_mesh.subdivide_width = 32
	water_mesh.subdivide_depth = 16

	var water_mat := ShaderMaterial.new()
	water_mat.shader = WATER_SHADER

	var water := MeshInstance3D.new()
	water.name = "Ocean"
	water.mesh = water_mesh
	water.material_override = water_mat
	water.position = Vector3(0.0, -0.1, 200.0)
	add_child(water)

	# Primitive floor collider under the harbor water surface
	var col_body := StaticBody3D.new()
	col_body.name = "OceanCollider"
	col_body.position = Vector3(0.0, -1.1, 200.0)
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
	buildings_node.add_to_group(&"nav_source")
	add_child(buildings_node)

	for b: Array in BUILDINGS:
		_build_single_building(b[0], b[1], b[2], b[3], b[4], b[5], b[6], buildings_node)

	_build_safehouse(buildings_node, Vector3(-25, 10, 20))
	_populate_harbor_props(buildings_node)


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
		_add_cel_box("NeonTrim", Vector3(sx + 0.12, 0.4, sz + 0.12), Vector3(0, height - 1.0, 0), trim_color, bnode, 1.8, false)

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
			_add_cel_box("WinN_%d" % row, Vector3(strip_wx, strip_h, strip_d), Vector3(0, wy, -(sz * 0.5 + strip_d * 0.5)), window_color, bnode, 0.6, false)
			_add_cel_box("WinS_%d" % row, Vector3(strip_wx, strip_h, strip_d), Vector3(0, wy, sz * 0.5 + strip_d * 0.5), window_color, bnode, 0.6, false)
			_add_cel_box("WinE_%d" % row, Vector3(strip_d, strip_h, strip_wz), Vector3(sx * 0.5 + strip_d * 0.5, wy, 0), window_color, bnode, 0.6, false)
			_add_cel_box("WinW_%d" % row, Vector3(strip_d, strip_h, strip_wz), Vector3(-(sx * 0.5 + strip_d * 0.5), wy, 0), window_color, bnode, 0.6, false)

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
	var p: MeshInstance3D = _add_cel_box("SolarPanel", Vector3(3, 0.1, 2), pos + Vector3(0, 0.5, 0), SOLAR_PANEL_COLOR, parent, 0.0, true)
	p.rotation_degrees.x = 30.0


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

	# Wall run alleys (Electric Red-Orange designated WallRunSurface Layer 2 + group)
	_add_cel_box("WallRunAlley1", Vector3(0.5, 8, 12), Vector3(-16, 12, 30), Color(1.0, 0.16, 0.22), pk_node, 1.5, true, true)
	_add_cel_box("WallRunAlley2", Vector3(0.5, 8, 12), Vector3(-11, 12, 30), Color(1.0, 0.16, 0.22), pk_node, 1.5, true, true)

	# Ramps
	var ramp1: MeshInstance3D = _add_cel_box("Ramp1", Vector3(4, 0.5, 10), Vector3(-15, 5, 20), RAMP_COLOR, pk_node, 0.0, true)
	ramp1.rotation_degrees.x = -25.0

	var ramp2: MeshInstance3D = _add_cel_box("Ramp2", Vector3(4, 0.5, 10), Vector3(-35, 15, 20), RAMP_COLOR, pk_node, 0.0, true)
	ramp2.rotation_degrees.z = 25.0

	# Rooftop stepping stones + vault boxes
	_add_cel_box("GapStep1", Vector3(3, 0.5, 3), Vector3(-35, 12, 20), CLEAN_ROOF, pk_node, 0.0, true)
	_add_cel_box("GapStep2", Vector3(3, 0.5, 3), Vector3(-35, 14, 15), CLEAN_ROOF, pk_node, 0.0, true)
	_add_cel_box("VaultBlock1", Vector3(2.4, 1.1, 1.1), Vector3(-20, 10.55, 20), CLEAN_ACCENT, pk_node, 0.35, true)

	# Slide barriers (0.95m clearance underneath for Slide/Crouch; 1.95m top height for Vaulting over!)
	_add_cel_box("SlideBarrier1", Vector3(6, 1.0, 0.5), Vector3(-25, 11.45, 28), BARRIER_COLOR, pk_node, 0.0, true)
	_add_cel_box("SlideBarrier2", Vector3(6, 1.0, 0.5), Vector3(-25, 11.45, 12), BARRIER_COLOR, pk_node, 0.0, true)

	# Pipes for vertical wall-runs / climbs
	_add_cel_box("ClimbPipe1", Vector3(0.4, 20, 0.4), Vector3(-15.2, 10, 20), Color(1.0, 0.16, 0.22), pk_node, 1.5, true)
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
	var sh_node := Node3D.new()
	sh_node.name = "Safehouse"
	sh_node.position = base_pos
	parent.add_child(sh_node)

	_add_cel_box("DenWall1", Vector3(8, 4, 0.5), Vector3(0, 2, -4), CLEAN_WALL, sh_node, 0.0, true)
	_add_cel_box("DenWall2", Vector3(8, 4, 0.5), Vector3(0, 2, 4), CLEAN_WALL, sh_node, 0.0, true)
	_add_cel_box("DenWall3", Vector3(0.5, 4, 8), Vector3(-4, 2, 0), CLEAN_WALL, sh_node, 0.0, true)
	_add_cel_box("DenRoof", Vector3(8.5, 0.5, 8.5), Vector3(0, 4.25, 0), CLEAN_ROOF, sh_node, 0.0, true)

	_add_cel_box("HackerDesk", Vector3(3, 1, 1.5), Vector3(-2, 0.5, -3), Color(0.12, 0.13, 0.18), sh_node, 0.0, true)
	_add_cel_box("Monitor1", Vector3(1, 0.6, 0.1), Vector3(-2.5, 1.4, -3.2), CLEAN_ACCENT, sh_node, 1.6, false)
	_add_cel_box("Monitor2", Vector3(1, 0.6, 0.1), Vector3(-1.5, 1.4, -3.2), CLEAN_ACCENT, sh_node, 1.6, false)

	_add_cel_box("BedFrame", Vector3(2, 0.4, 4), Vector3(2.5, 0.2, 1), Color(0.2, 0.2, 0.24), sh_node, 0.0, true)
	_add_cel_box("Mattress", Vector3(1.8, 0.2, 3.8), Vector3(2.5, 0.5, 1), Color(0.55, 0.14, 0.16), sh_node, 0.0, false)

	_add_cel_box("ServerRack", Vector3(1.5, 3.5, 1.5), Vector3(-2.5, 1.75, 2.5), Color(0.08, 0.09, 0.12), sh_node, 0.0, true)
	for i in range(5):
		_add_cel_box("ServerLight%d" % i, Vector3(1.2, 0.1, 0.1), Vector3(-2.4, 0.5 + float(i) * 0.6, 3.2), Color(0.0, 1.0, 0.55), sh_node, 2.0, false)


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
