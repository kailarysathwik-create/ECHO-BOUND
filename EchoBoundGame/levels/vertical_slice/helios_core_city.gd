extends Node3D
# HELIOS: Central Core vertical slice. Built at runtime from the modular kit (kit2.glb).
const Interact := preload("res://levels/vertical_slice/helios_interact.gd")
const DeliveryScript := preload("res://levels/vertical_slice/central_core_delivery.gd")
const DayNightScript := preload("res://levels/vertical_slice/day_night_cycle.gd")
const CityStyleScript := preload("res://levels/vertical_slice/helios_core_style.gd")
const CityFurnitureScript := preload("res://levels/vertical_slice/city_furniture.gd")
const KaiDenScript := preload("res://levels/vertical_slice/kai_den.gd")
const PhaseCScript := preload("res://levels/vertical_slice/rooftop_course.gd")
# [name, x, z, w, d, height, family, open sides (0:+z 1:-z 2:+x 3:-x)]
const BUILDINGS := [
	["A", -20, -20, 16, 16, 7.0, 0, [0, 2]],
	["B", -20, 0, 16, 16, 7.5, 1, [1, 0]],
	["C", -20, 20, 16, 16, 8.5, 0, [1, 2]],
	["D", 2, 20, 16, 16, 10.0, 2, [3, 2, 1]],
	["E", 24, 20, 16, 16, 11.5, 1, [3, 1]],
	["F", 24, -2, 16, 16, 13.0, 2, [0, 1]],
	["G", 24, -22, 16, 16, 9.0, 0, [0]],
	["T", 4, -4, 12, 12, 21.0, 3, [0, 2]]
]
# ---------- materials (14 shared + ambient) ----------
const TOON := (
	"shader_type spatial; render_mode diffuse_toon, specular_disabled;"
	+ " uniform vec4 c:source_color; void fragment(){ALBEDO=c.rgb; EMISSION=c.rgb*0.1;}"
)
const GLASS := (
	"shader_type spatial; render_mode specular_disabled; varying vec3 wp;"
	+ " void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}"
	+ " void fragment(){float f=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),2.0);"
	+ " vec3 deep=vec3(0.10,0.24,0.38); vec3 sky=vec3(0.55,0.78,0.95);"
	+ " float band=step(0.5,fract(wp.y*0.12+wp.x*0.05+wp.z*0.05));"
	+ " ALBEDO=mix(deep,sky,clamp(f*1.3+band*0.16,0.0,1.0)); EMISSION=ALBEDO*0.25;}"
	+ " void light(){DIFFUSE_LIGHT+=LIGHT_COLOR*0.35*ATTENUATION/PI;}"
)
const WINDOW := (
	"shader_type spatial; render_mode specular_disabled; varying vec3 wp;"
	+ " void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}"
	+ " void fragment(){vec2 id=floor(vec2(wp.x+wp.z,wp.y/3.5));"
	+ " float r=fract(sin(dot(id,vec2(12.9898,78.233)))*43758.5);"
	+ " float lit=step(0.8,r)*(0.6+0.4*sin(TIME*0.15+r*40.0));"
	+ " ALBEDO=mix(vec3(0.17,0.25,0.34),vec3(0.55,0.42,0.22),lit);"
	+ " EMISSION=vec3(0.5,0.35,0.12)*lit*0.8;}"
	+ " void light(){DIFFUSE_LIGHT+=LIGHT_COLOR*0.4*ATTENUATION/PI;}"
)
const GLOW := (
	"shader_type spatial; render_mode unshaded; uniform vec4 c:source_color;"
	+ " uniform float p=1.0; void fragment(){ALBEDO=c.rgb*p;}"
)
const PAVE := (
	"shader_type spatial; render_mode diffuse_toon, specular_disabled;"
	+ " uniform vec4 c:source_color; varying vec3 wp;"
	+ " void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}"
	+ " void fragment(){float s=min(abs(fract(wp.x/4.0)-0.5),abs(fract(wp.z/4.0)-0.5));"
	+ " vec3 col=c.rgb*(s>0.485?0.82:1.0); ALBEDO=col; EMISSION=col*0.1;}"
)
const DIST := (
	"shader_type spatial; render_mode unshaded; varying vec3 wp;"
	+ " void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}"
	+ " void fragment(){float g=step(0.45,fract(wp.y/3.5))*step(0.2,fract((wp.x+wp.z)/2.5));"
	+ " ALBEDO=mix(vec3(0.47,0.55,0.66),vec3(0.36,0.45,0.58),g*0.7);}"
)
const HOLO := (
	"shader_type spatial; render_mode unshaded;"
	+ " void fragment(){float s=step(0.5,fract(UV.y*18.0-TIME*0.8));"
	+ " ALBEDO=mix(vec3(0.05,0.2,0.3),vec3(0.3,0.9,1.0),s*0.6+0.25);}"
)
const ECHO := (
	"shader_type spatial; render_mode unshaded, cull_disabled;"
	+ " void fragment(){float f=pow(1.0-clamp(abs(dot(NORMAL,VIEW)),0.0,1.0),1.5);"
	+ " ALBEDO=mix(vec3(0.1,0.3,0.9),vec3(0.6,0.9,1.0),f)*(1.2+0.5*sin(TIME*3.0));}"
)
const COLORS := {
	"concrete_white": "8f9fb7",
	"concrete_dark": "262b3a",
	"metal_brushed": "aebed0",
	"steel": "64778c",
	"ceramic": "8893a4",
	"asphalt": "171a27",
	"ped_concrete": "637084",
	"paint_metal": "46566e",
	"paint_orange": "e8781e",
	"vegetation": "46734f",
	"coat0": "2f8f8a",
	"coat1": "a23b6b",
	"coat2": "d8c9a8",
	"coat3": "5a4fb0",
	"skin": "c98d66",
	"dark": "2f3340",
	"body_a": "c9d2e6",
	"body_b": "d9702e",
	"body_c": "3f7fd0",
	"glass": "264866",
	"prop": "8a93b8",
	"yellow": "e2b23a"
}
const EMIT := {
	"em_amber": ["ffb347", 1.1],
	"em_cyan": ["6fd0e8", 0.75],
	"em_red": ["ff3b30", 1.3],
	"glow_cyan": ["52d8ff", 1.2],
	"glow_pink": ["ff7ab8", 1.1],
	"glow_orange": ["ffb347", 1.1],
	"glow_win": ["a8d8ff", 0.8]
}

var kit: Node
var people_kit: Node
var mats := {}
var mm := {}
var meshes := {}
var player: CharacterBody3D
var hud_msg := Label.new()
var hud_top := Label.new()
var flash := ColorRect.new()
var msg_t := 0.0
var echoes := 0
var elapsed := 0.0
var rng := RandomNumberGenerator.new()
var spawn := Vector3(10.0, 0.1, -26.0)
var day_night: Node
var prompt: Label3D
var _box_mesh_cache: Dictionary = {}
var _night_lamps: Array[MeshInstance3D] = []
var _plaza_lights: Array[OmniLight3D] = []
var _flying_cars: Array[Dictionary] = []


func _get_box_mesh(size: Vector3) -> BoxMesh:
	var key := "%0.3f_%0.3f_%0.3f" % [size.x, size.y, size.z]
	if not _box_mesh_cache.has(key):
		var mesh := BoxMesh.new()
		mesh.size = size
		_box_mesh_cache[key] = mesh
	return _box_mesh_cache[key] as BoxMesh


func _shader_mat(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var s := Shader.new()
	s.code = code
	m.shader = s
	return m


func mat(n: String) -> Material:
	if mats.has(n):
		return mats[n]
	var m: ShaderMaterial
	if n == "glass_blue":
		m = _shader_mat(GLASS)
	elif n == "glass_opaque":
		m = _shader_mat(WINDOW)
	elif n == "ped_concrete":
		m = _shader_mat(PAVE)
		m.set_shader_parameter("c", Color("8d887e"))
	elif n == "distant":
		m = _shader_mat(DIST)
	elif n == "holo":
		m = _shader_mat(HOLO)
	elif n == "echo":
		m = _shader_mat(ECHO)
	elif EMIT.has(n):
		m = _shader_mat(GLOW)
		m.set_shader_parameter("c", Color(EMIT[n][0]))
		m.set_shader_parameter("p", EMIT[n][1])
	else:
		m = _shader_mat(TOON)
		m.set_shader_parameter("c", Color(COLORS.get(n, "888888")))
	mats[n] = m
	return m


func _dress(n: Node) -> void:
	if n is MeshInstance3D and n.mesh:
		for i in n.mesh.get_surface_count():
			var sm: Material = n.mesh.surface_get_material(i)
			n.mesh.surface_set_material(i, mat(sm.resource_name if sm else "steel"))
	for c in n.get_children():
		_dress(c)


func _mesh_of(name: String) -> Mesh:
	if not meshes.has(name):
		var node := kit.get_node(name)
		meshes[name] = (
			node.get_child(0).mesh
			if node.get_child_count() > 0 and node.get_child(0) is MeshInstance3D
			else null
		)
	return meshes[name]


# ---------- placement ----------
func _put(name: String, pos: Vector3, rot := 0.0, sc := Vector3.ONE) -> void:
	if not mm.has(name):
		mm[name] = [] as Array[Transform3D]
	mm[name].append(Transform3D(Basis(Vector3.UP, rot).scaled(sc), pos))


func _flush() -> void:
	for name in mm:
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = _mesh_of(name)
		m.instance_count = mm[name].size()
		for i in mm[name].size():
			m.set_instance_transform(i, mm[name][i])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = m
		inst.name = "mm_" + name
		add_child(inst)


func _asset(
	name: String, pos: Vector3, rot := 0.0, parent: Node = null, from: Node = null
) -> Node3D:
	var a: Node3D = (from if from else kit).get_node(name).duplicate()
	a.position = pos
	a.rotation.y = rot
	(parent if parent else self).add_child(a)
	return a


func _solid(pos: Vector3, size: Vector3, m := "", rot := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	if m != "":
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat(m)
		b.add_child(mi)
	b.position = pos
	b.rotation = rot
	add_child(b)
	return b


func _build_ocean() -> void:
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(500.0, 200.0)
	water_mesh.subdivide_width = 32
	water_mesh.subdivide_depth = 16
	var water := MeshInstance3D.new()
	water.name = "Ocean"
	water.mesh = water_mesh
	water.material_override = mat("glass_blue")
	water.position = Vector3(0.0, -10.1, 200.0)
	add_child(water)
	var collider := StaticBody3D.new()
	collider.name = "OceanCollider"
	collider.position = Vector3(0.0, -11.1, 200.0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(500.0, 2.0, 200.0)
	shape.shape = box
	collider.add_child(shape)
	add_child(collider)


func _build_rooftop_climb_tower() -> void:
	var course := Node3D.new()
	course.name = "ParkourElements"
	add_child(course)
	var tower := StaticBody3D.new()
	tower.name = "RooftopClimbTower"
	tower.position = Vector3(10.25, 11.0, -4.0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 10.0, 6.0)
	shape.shape = box
	tower.add_child(shape)
	var wall := MeshInstance3D.new()
	wall.name = "ClimbableWall"
	wall.mesh = _get_box_mesh(box.size)
	wall.material_override = mat("concrete_white")
	tower.add_child(wall)
	tower.add_to_group(&"climbable_surface")
	course.add_child(tower)
	for rung_index in 14:
		var rung := MeshInstance3D.new()
		rung.name = "Rung_%02d" % rung_index
		rung.mesh = _get_box_mesh(Vector3(0.12, 0.08, 5.8))
		rung.material_override = mat("glow_cyan")
		rung.position = Vector3(-0.29, -4.6 + rung_index * 0.68, 0.0)
		tower.add_child(rung)


func _build_preserved_city_systems() -> void:
	_build_ocean()
	CityFurnitureScript.populate(
		self, _get_box_mesh, mat("concrete_white"), _night_lamps, _plaza_lights, _flying_cars
	)
	CityFurnitureScript.build_boundaries_and_transit(
		self, _get_box_mesh, mat("concrete_white"), _night_lamps, _flying_cars
	)
	_build_rooftop_climb_tower()
	var buildings := Node3D.new()
	buildings.name = "Buildings"
	add_child(buildings)
	var safehouse := KaiDenScript.new()
	safehouse.position = Vector3(-18.0, 10.0, 20.0)
	buildings.add_child(safehouse)
	safehouse.build(_get_box_mesh, mat("concrete_white"), _night_lamps)
	var phase_c := PhaseCScript.new()
	add_child(phase_c)
	phase_c.build(_get_box_mesh, mat("yellow"), mat("concrete_white"))
	_ensure_city_surface_collision_layers()


func _ensure_city_surface_collision_layers() -> void:
	_tag_solid_descendants(self)


func _tag_solid_descendants(node: Node) -> void:
	if node is StaticBody3D:
		var body := node as StaticBody3D
		body.collision_layer |= 1
		body.add_to_group(&"climbable_surface")
		var active_shape := false
		for shape_node: Node in body.find_children("*", "CollisionShape3D", true, false):
			var collision := shape_node as CollisionShape3D
			if collision.shape == null:
				var fallback := BoxShape3D.new()
				fallback.size = Vector3(4.5, 1.5, 2.2)
				collision.shape = fallback
			collision.disabled = false
			active_shape = true
		if not active_shape:
			var collision := CollisionShape3D.new()
			var fallback := BoxShape3D.new()
			fallback.size = Vector3(4.5, 1.5, 2.2)
			collision.shape = fallback
			body.add_child(collision)
	for child: Node in node.get_children():
		_tag_solid_descendants(child)


func handle_traffic_collision(body: Node3D, vehicle: Node3D) -> void:
	if not body.is_in_group(&"player") or bool(vehicle.get_meta("traffic_stopped", false)):
		return
	vehicle.set_meta("traffic_stopped", true)
	var impact_area := vehicle.get_node_or_null("TrafficImpactArea") as Area3D
	if impact_area:
		impact_area.set_deferred("monitoring", false)
	if body.has_method("take_vehicle_impact"):
		body.call("take_vehicle_impact", vehicle.global_position)


# ---------- buildings ----------
func _building(b: Array) -> void:
	var x: float = b[1]
	var z: float = b[2]
	var w: float = b[3]
	var d: float = b[4]
	var h: float = b[5]
	var fam: int = b[6]
	var open: Array = b[7]
	var rows := roundi(h / 3.5)
	var sy := h / (rows * 3.5)
	_solid(Vector3(x, h / 2, z), Vector3(w - 0.5, h, d - 0.5), "concrete_dark")
	var faces := [[0, 0.0, w], [1, PI, w], [2, PI / 2, d], [3, -PI / 2, d]]
	for f in faces:
		var n: int = int(f[2] / 4)
		var dirv := Vector3(sin(f[1]), 0, cos(f[1]))
		var tang := Vector3(cos(f[1]), 0, -sin(f[1]))
		var half: float = (w if f[0] < 2 else d) / 2.0
		var plane := dirv * (((d if f[0] < 2 else w) / 2.0) - 0.3)
		for r in rows:
			for i in n:
				var off := (-(n - 1) / 2.0 + i) * 4.0
				var kind := "wall_window"
				if r == 0 and (fam in [0, 2, 3] or f[0] == 0):
					kind = "storefront"
				elif fam == 2 or (fam == 3 and r > 1) or (fam == 1 and (i + r) % 3 == 0):
					kind = "glass_facade"
				elif fam == 0 and (i + r) % 4 == 3:
					kind = "wall_straight"
				_put(
					kind, Vector3(x, r * 3.5 * sy, z) + plane + tang * off, f[1], Vector3(1, sy, 1)
				)
		for r in rows:
			_put(
				"pillar",
				Vector3(x, r * 3.5 * sy, z) + plane + tang * (-half + 0.3),
				f[1],
				Vector3(1, sy, 1)
			)
			_put(
				"pillar",
				Vector3(x, r * 3.5 * sy, z) + plane + tang * (half - 0.3),
				f[1],
				Vector3(1, sy, 1)
			)
		if fam == 1 and f[0] == 0:
			for r in range(1, rows):
				if r % 2 == 0:
					for i in n:
						_put(
							"balcony",
							(
								Vector3(x, r * 3.5 * sy, z)
								+ plane
								+ tang * ((-(n - 1) / 2.0 + i) * 4.0)
								+ dirv * 0.1
							),
							f[1]
						)
		# roof edge: cornice everywhere, parapet (with collision) except where a route leaves
		for i in n:
			var off2 := (-(n - 1) / 2.0 + i) * 4.0
			_put("cornice", Vector3(x, h, z) + plane + tang * off2 - dirv * 0.1, f[1])
			if not (f[0] in open):
				_put(
					"parapet",
					Vector3(x, h, z) + dirv * (((d if f[0] < 2 else w) / 2.0) - 0.45) + tang * off2,
					f[1]
				)
		if not (f[0] in open):
			var len2: float = w if f[0] < 2 else d
			_solid(
				Vector3(x, h + 0.45, z) + dirv * (((d if f[0] < 2 else w) / 2.0) - 0.45),
				Vector3(len2, 0.9, 0.3) if f[0] < 2 else Vector3(0.3, 0.9, len2)
			)
	_rooftop(b)


func _rooftop(b: Array) -> void:
	var x: float = b[1]
	var z: float = b[2]
	var w: float = b[3]
	var d: float = b[4]
	var h: float = b[5]
	var c := [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
	var kinds := [
		"hvac_large",
		"water_tank",
		"vent",
		"solar_panel",
		"antenna",
		"planter",
		"dish",
		"utility_box"
	]
	var sizes := {
		"hvac_large": Vector3(2.6, 1.7, 1.6),
		"water_tank": Vector3(2.5, 3.4, 2.5),
		"vent": Vector3(1.6, 1.2, 1.1),
		"solar_panel": Vector3(2, 1.2, 1.2),
		"antenna": Vector3(0.8, 5.0, 0.8),
		"planter": Vector3(2, 0.6, 0.9),
		"dish": Vector3(1.4, 1.6, 1.4),
		"utility_box": Vector3(0.9, 0.9, 0.5)
	}
	for k in 4:
		var kind: String = kinds[(hash(b[0]) + k * 3 + int(h)) % kinds.size()]
		var cx: float = c[k].x * (w / 2 - 2.3)
		var cz: float = c[k].y * (d / 2 - 2.0)
		var p := Vector3(x + cx, h, z + cz)
		_put(kind, p, [0.0, PI / 2, PI, -PI / 2][k])
		_solid(p + Vector3(0, sizes[kind].y / 2, 0), sizes[kind])
		if kind == "planter":
			_put("shrub", p + Vector3(0.9, 0.55, 0), 0.0)
	_put("cable_tray", Vector3(x, h, z - d / 2 + 2.6), 0.0)
	_put("ladder", Vector3(x + w / 2 - 0.5, h - 3.0, z - d / 2 + 0.8), PI / 2)


# ---------- ground, streets, props ----------
func _ground() -> void:
	_solid(Vector3(0, -0.5, 0), Vector3(78, 1, 78), "ped_concrete")
	for s in [-1.0, 1.0]:
		_solid(Vector3(0, -0.5, s * 60), Vector3(220, 1, 38), "asphalt")
		_solid(Vector3(s * 60, -0.5, 0), Vector3(38, 1, 220), "asphalt")
	for p in [
		Vector3(0, 0.02, 50), Vector3(0, 0.02, -50), Vector3(50, 0.02, 0), Vector3(-50, 0.02, 0)
	]:
		var along_x: bool = absf(p.z) > 1.0
		var l := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(180, 0.02, 0.3) if along_x else Vector3(0.3, 0.02, 180)
		l.mesh = bm
		l.material_override = mat("concrete_white")
		l.position = p
		add_child(l)


func _plaza_props() -> void:
	for p in [
		Vector3(-7, 0, -12),
		Vector3(8, 0, -22),
		Vector3(14, 0, 8),
		Vector3(-9, 0, 9),
		Vector3(12, 0, -8)
	]:
		_put("streetlight", p, PI / 2 if p.x > 0 else -PI / 2)
		_solid(p + Vector3(0, 2.6, 0), Vector3(0.3, 5.2, 0.3))
	for p in [Vector3(-3, 0, 6), Vector3(9, 0, 6), Vector3(14, 0, -9)]:
		_put("bench", p, 0.0)
	for p in [Vector3(-8, 0, 2), Vector3(16, 0, 10), Vector3(-2, 0, -14)]:
		_put("tree_small", p, 0.0)
		_solid(p + Vector3(0, 0.7, 0), Vector3(0.5, 1.4, 0.5))
	for p in [Vector3(0, 0, -17), Vector3(6, 0, -17)]:
		_put("road_barrier", p, 0.0)
		_solid(p + Vector3(0, 0.4, 0), Vector3(2.4, 0.8, 0.6))
	_put("planter", Vector3(0, 0, 10), 0.0)
	_solid(Vector3(0, 0.3, 10), Vector3(2, 0.6, 0.9))
	_put("utility_cabinet", Vector3(-9.5, 0, 14), PI)
	_solid(Vector3(-9.5, 0.8, 14), Vector3(1.1, 1.6, 0.6))
	_put("traffic_signal", Vector3(30, 0, 40), 0.0)
	_put("traffic_signal", Vector3(-30, 0, -40), PI)
	_put("signpost", Vector3(-3, 0, -22), 0.0)
	_put("drain", Vector3(2, 0, 10), 0.0)
	_asset("info_display", Vector3(-4, 0, -10), PI / 4)
	_solid(Vector3(-4, 1.3, -10), Vector3(1.5, 2.6, 0.4), "", Vector3(0, PI / 4, 0))
	_asset("kiosk", Vector3(-9, 0, -7), PI / 2)
	_solid(Vector3(-9, 1.4, -7), Vector3(2.4, 2.8, 3.2))
	# a wall-run billboard along the long tower-to-D gap, with a clear structural frame
	_solid(Vector3(6.8, 14.5, 6.5), Vector3(0.5, 13, 10.6), "concrete_white")
	for y in [8.0, 21.0]:
		_solid(Vector3(6.8, y, 6.5), Vector3(0.9, 0.5, 10.8), "paint_orange")
	var panel := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.1, 8, 8)
	panel.mesh = pm
	panel.material_override = mat("holo")
	panel.position = Vector3(6.5, 14.5, 6.5)
	add_child(panel)


func _ramp() -> void:
	var rise := 7.0
	var run := 16.0
	var ang := atan2(rise, run)
	var len := sqrt(rise * rise + run * run)
	_solid(
		Vector3(-4, rise / 2 - 0.15, -20),
		Vector3(len, 0.3, 4.4),
		"concrete_white",
		Vector3(0, 0, -ang)
	)
	for s in [-1.0, 1.0]:
		for i in 4:
			var t := (i + 0.5) / 4.0
			var tr := Transform3D(
				Basis(Vector3.BACK, -ang).scaled(Vector3(len / 16.0, 1, 1)),
				Vector3(4 - t * run, t * rise, -20 + s * 2.2)
			)
			if not mm.has("railing"):
				mm["railing"] = [] as Array[Transform3D]
			mm["railing"].append(tr)
	for i in 8:
		var t := (i + 0.5) / 8.0
		var s2 := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5, 0.03, 4.0)
		s2.mesh = bm
		s2.material_override = mat("paint_orange")
		s2.position = Vector3(4 - t * run * 1.0, t * rise + 0.17, -20)
		s2.rotation.z = -ang
		add_child(s2)


# ---------- interactables ----------
func _interactables() -> void:
	var t := Interact.Terminal.new()
	t.lines = [
		"HELIOS CITY INFO: Central Core transit hub is operating normally.",
		"NOTICE: Rooftop courier lanes remain open. Wind advisory above level 20.",
		"CIVIC: Echo Research Programme tours are suspended until further notice."
	]
	t.position = Vector3(-5, 0, -12)
	add_child(t)
	_asset("terminal", Vector3.ZERO, PI, t)
	_solid(Vector3(-5, 0.8, -12), Vector3(0.8, 1.6, 0.6))
	var k := Interact.Terminal.new()
	k.lines = [
		"TRANSIT: Line 4 departs Central Platform in 3 minutes.",
		"TRANSIT: Industrial Belt service delayed 12 minutes."
	]
	k.position = Vector3(-9, 0, -4.8)
	add_child(k)
	var v := Interact.Vending.new()
	v.position = Vector3(-8, 0, 6)
	add_child(v)
	_asset("vending", Vector3.ZERO, 0.0, v)
	_solid(Vector3(-8, 1.0, 6), Vector3(1, 2, 0.8))
	# service shed with an access door and an Echo trace inside
	var sx := 12.0
	var sz := -18.0
	for wall in [
		[Vector3(sx, 1.6, sz - 2.4), Vector3(5, 3.2, 0.3)],
		[Vector3(sx - 2.4, 1.6, sz), Vector3(0.3, 3.2, 4.5)],
		[Vector3(sx + 2.4, 1.6, sz), Vector3(0.3, 3.2, 4.5)],
		[Vector3(sx - 1.75, 1.6, sz + 2.4), Vector3(1.5, 3.2, 0.3)],
		[Vector3(sx + 1.75, 1.6, sz + 2.4), Vector3(1.5, 3.2, 0.3)],
		[Vector3(sx, 2.85, sz + 2.4), Vector3(2.0, 0.7, 0.3)],
		[Vector3(sx, 3.4, sz), Vector3(5.2, 0.3, 5.2)]
	]:
		_solid(wall[0], wall[1], "concrete_white")
	_asset("door_frame", Vector3(sx, 0, sz + 2.45))
	var door := Interact.Door.new()
	door.position = Vector3(sx, 0, sz + 2.45)
	add_child(door)
	door.leaf = AnimatableBody3D.new()
	var lcs := CollisionShape3D.new()
	var lb := BoxShape3D.new()
	lb.size = Vector3(1.8, 2.3, 0.2)
	lcs.shape = lb
	lcs.position = Vector3(0, 1.15, 0)
	door.leaf.add_child(lcs)
	door.add_child(door.leaf)
	_asset("door_leaf", Vector3.ZERO, 0.0, door.leaf)
	var lock := Interact.Door.new()
	lock.locked = true
	lock.position = Vector3(26, 0, 0.5)
	add_child(lock)
	lock.leaf = AnimatableBody3D.new()
	lock.add_child(lock.leaf)
	var e := Interact.EchoTrace.new()
	e.fragment = (
		"A courier's laughter, years ago. "
		+ "Someone was running to deliver something that mattered."
	)
	e.position = Vector3(sx, 0, sz)
	add_child(e)
	_asset("echo_trace", Vector3.ZERO, 0.0, e)
	var e2 := Interact.EchoTrace.new()
	e2.fragment = (
		"The plaza hums with a sound that is not there. "
		+ "A bright stairwell, a door that no longer exists."
	)
	e2.position = Vector3(-6, 20.0 if false else 0.0, 25.0)
	e2.position = Vector3(24, 11.5, 20)
	add_child(e2)
	_asset("echo_trace", Vector3.ZERO, 0.0, e2)
	# service lift to the tower roof
	var lift := Interact.Lift.new()
	lift.position = Vector3(11.6, 0, -4)
	add_child(lift)
	lift.platform = AnimatableBody3D.new()
	lift.platform.position = Vector3(0, -0.24, 0)
	var pcs := CollisionShape3D.new()
	var pb := BoxShape3D.new()
	pb.size = Vector3(3, 0.24, 3)
	pcs.shape = pb
	pcs.position = Vector3(0, 0.12, 0)
	lift.platform.add_child(pcs)
	lift.add_child(lift.platform)
	_asset("lift_platform", Vector3.ZERO, 0.0, lift.platform)
	lift.low = -0.24
	lift.high = 20.76
	lift.prompt_y = 1.6
	for s in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.12, 21.5, 0.12)
		rail.mesh = rm
		rail.material_override = mat("steel")
		rail.position = Vector3(11.6 + 1.7, 10.75, -4 + s * 1.3)
		add_child(rail)


# ---------- ambient life ----------
func _person_node(i: int) -> Node3D:
	return people_kit.get_node("person%d" % (i % 4)).duplicate()


func _walkers() -> void:
	var loops: Array[Array] = [
		[Vector3(-33.0, 0.0, 34.0), Vector3(33.0, 0.0, 34.0)],
		[Vector3(-33.0, 0.0, -34.0), Vector3(33.0, 0.0, -34.0)],
		[Vector3(-34.0, 0.0, -33.0), Vector3(-34.0, 0.0, 33.0)],
		[Vector3(34.0, 0.0, -33.0), Vector3(34.0, 0.0, 33.0)],
		[Vector3(-10.0, 0.0, -33.0), Vector3(-10.0, 0.0, 33.0)],
		[Vector3(12.0, 0.0, -33.0), Vector3(12.0, 0.0, 33.0)],
		[Vector3(-31.0, 0.0, 10.0), Vector3(31.0, 0.0, 10.0)],
		[Vector3(-31.0, 0.0, -10.0), Vector3(31.0, 0.0, -10.0)],
	]
	var i := 0
	for l in loops:
		for k in 3:
			var p := _person_node(i)
			var offset: float = (float(k) - 1.0) * 0.6
			var route_a: Vector3 = l[0]
			var route_b: Vector3 = l[1]
			if absf(route_a.x - route_b.x) < 0.01:
				route_a.x += offset
				route_b.x += offset
			else:
				route_a.z += offset
				route_b.z += offset
			p.set_meta("a", route_a)
			p.set_meta("b", route_b)
			p.set_meta("ph", rng.randf() * 20.0)
			p.set_meta("spd", rng.randf_range(0.85, 1.3))
			p.add_to_group("walkers", true)
			add_child(p)
			i += 1
	for q in [
		Vector3(-3.0, 0.05, 6.0),
		Vector3(9.0, 0.05, 6.0),
		Vector3(14.0, 0.05, -9.0),
		Vector3(-13.0, 0.05, 9.0),
		Vector3(4.0, 0.05, -11.0),
		Vector3(28.0, 0.05, 13.0)
	]:
		var s := _person_node(i)
		s.position = q + Vector3(0.0, 0.0, 0.0)
		s.rotation.y = 0.0
		s.set_meta("sit", true)
		add_child(s)
		i += 1
		s.find_child("leg_l*", false, false).rotation.x = -1.4
		s.find_child("leg_r*", false, false).rotation.x = -1.4
	for worker_index: int in 2:
		var worker := _person_node(worker_index + 1)
		worker.position = Vector3(14.0 + worker_index * 2.2, 0.0, -2.0)
		worker.rotation.y = -PI / 2.0
		worker.set_meta("work", true)
		add_child(worker)


func _vehicles() -> void:
	for i in 8:
		var v := people_kit.get_node("car%d" % (i % 3)).duplicate()
		v.set_meta("t", float(i) / 8.0)
		v.set_meta("sp", 0.012 + 0.002 * (i % 3))
		v.add_to_group("cars", true)
		add_child(v)
		var impact_area := Area3D.new()
		impact_area.name = "TrafficImpactArea"
		impact_area.collision_layer = 0
		impact_area.collision_mask = 1
		var impact_shape := CollisionShape3D.new()
		var impact_box := BoxShape3D.new()
		impact_box.size = Vector3(4.5, 1.5, 2.2)
		impact_shape.shape = impact_box
		impact_area.add_child(impact_shape)
		v.add_child(impact_area)
		impact_area.body_entered.connect(_on_traffic_body_entered.bind(v))
	for i in 3:
		var d := people_kit.get_node("flyer2").duplicate()
		d.set_meta("ph", i * 2.1)
		d.add_to_group("drones", true)
		add_child(d)


func _on_traffic_body_entered(body: Node3D, vehicle: Node3D) -> void:
	if not body.is_in_group(&"player") or bool(vehicle.get_meta("traffic_stopped", false)):
		return
	vehicle.set_meta("traffic_stopped", true)
	var impact_area: Area3D = vehicle.get_node_or_null("TrafficImpactArea") as Area3D
	if impact_area:
		impact_area.set_deferred("monitoring", false)
	if body.has_method("take_vehicle_impact"):
		body.call("take_vehicle_impact", vehicle.global_position)


func _road_point(t: float, lane: float) -> Vector3:
	# rectangular loop around the plaza, lane offset outward
	var r := 52.0 + lane
	var u := fposmod(t, 1.0) * 4.0
	var side := int(u)
	var f := u - side
	match side:
		0:
			return Vector3(-r + 2 * r * f, 1.0, -r)
		1:
			return Vector3(r, 1.0, -r + 2 * r * f)
		2:
			return Vector3(r - 2 * r * f, 1.0, r)
	return Vector3(-r, 1.0, r - 2 * r * f)


func _distant_skyline() -> void:
	var inst := MultiMeshInstance3D.new()
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	var b := BoxMesh.new()
	b.size = Vector3.ONE
	m.mesh = b
	var n := 110
	m.instance_count = n
	for i in n:
		var a := rng.randf() * TAU
		var r := rng.randf_range(150, 270)
		var s := Vector3(rng.randf_range(12, 26), rng.randf_range(30, 100), rng.randf_range(12, 26))
		m.set_instance_transform(
			i, Transform3D(Basis.from_scale(s), Vector3(cos(a) * r, s.y / 2, sin(a) * r))
		)
	inst.multimesh = m
	inst.material_override = mat("distant")
	add_child(inst)


# ---------- HUD ----------
func say(t: String, s := 3.0) -> void:
	hud_msg.text = t
	msg_t = s


func pulse_screen(c: Color) -> void:
	flash.color = c
	create_tween().tween_property(flash, "color:a", 0.0, 1.2)


func get_clock_text() -> String:
	if day_night and day_night.has_method("get_clock_text"):
		return str(day_night.call("get_clock_text"))
	return "BLUE HOUR 20:00"


func _ready() -> void:
	rng.seed = 11
	kit = load("res://assets/environments/helios_core_v1/kit2.glb").instantiate()
	_dress(kit)
	people_kit = load("res://assets/environments/helios_core_v1/kit.glb").instantiate()
	_dress(people_kit)
	_ground()
	for b in BUILDINGS:
		_building(b)
	_plaza_props()
	_ramp()
	_interactables()
	_build_preserved_city_systems()
	_distant_skyline()
	var city_style := CityStyleScript.new()
	city_style.name = "CentralCoreStyle"
	add_child(city_style)
	city_style.call("setup", self)
	day_night = DayNightScript.new()
	day_night.name = "DayNightCycle"
	day_night.set("start_hour", 20.0)
	day_night.set("cycle_seconds", 3600.0)
	add_child(day_night)
	var root := get_parent()
	(
		day_night
		. call(
			"configure",
			root.get_node_or_null("Sun") as DirectionalLight3D,
			root.get_node_or_null("FillLight") as DirectionalLight3D,
			root.get_node_or_null("WorldEnvironment") as WorldEnvironment,
			null,
		)
	)
	var city_lights: Array[OmniLight3D] = city_style.call("get_screen_lights")
	day_night.call("register_visuals", _night_lamps, _night_lamps, _plaza_lights + city_lights)
	_flush()
	_walkers()
	_vehicles()
	_ensure_city_surface_collision_layers()
	player = get_parent().get_node_or_null("Player") as CharacterBody3D
	if player == null:
		push_error("HELIOS Core requires the existing ECHOBOUND Player node.")
		return
	var layer := CanvasLayer.new()
	add_child(layer)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(0, 0, 0, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(flash)
	hud_top.position = Vector2(24, 16)
	hud_top.add_theme_font_size_override("font_size", 20)
	layer.add_child(hud_top)
	hud_msg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hud_msg.position = Vector2(-340, -90)
	hud_msg.size = Vector2(680, 60)
	hud_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_msg.add_theme_font_size_override("font_size", 20)
	hud_msg.add_theme_constant_override("outline_size", 8)
	hud_msg.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(hud_msg)
	say("CENTRAL CORE // Blue hour delivery run. G interacts; middle mouse grapples.", 7.0)
	var delivery := DeliveryScript.new()
	delivery.name = "CentralCoreDelivery"
	add_child(delivery)
	delivery.setup(player, self)
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.pending_restore_save:
		gm.pending_restore_save = false
		day_night.set("time_hours", gm.saved_time_hours)
		day_night.call("_apply_cycle", true)
		if gm.saved_player_pos.y > -10.0:
			player.call_deferred("set_respawn_position", gm.saved_player_pos)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	elapsed += delta
	msg_t -= delta
	if msg_t <= 0:
		hud_msg.text = ""
	hud_top.text = "CENTRAL CORE  •  %d/2 ECHO TRACES" % echoes
	for w in get_tree().get_nodes_in_group("walkers"):
		var a: Vector3 = w.get_meta("a")
		var b: Vector3 = w.get_meta("b")
		var route_length: float = a.distance_to(b)
		var t := fposmod(elapsed * w.get_meta("spd") + w.get_meta("ph"), route_length * 2.0)
		var fwd := t < route_length
		var p := a.lerp(b, (t if fwd else route_length * 2.0 - t) / route_length)
		var dir := (b - a).normalized() * (1.0 if fwd else -1.0)
		w.position = p
		w.rotation.y = atan2(dir.x, dir.z)
		var sw := sin(elapsed * 5.0 * w.get_meta("spd") + w.get_meta("ph")) * 0.5
		w.find_child("leg_l*", false, false).rotation.x = sw
		w.find_child("leg_r*", false, false).rotation.x = -sw
		w.find_child("arm_l*", false, false).rotation.x = -sw * 0.8
		w.find_child("arm_r*", false, false).rotation.x = sw * 0.8
	for c in get_tree().get_nodes_in_group("cars"):
		if bool(c.get_meta("traffic_stopped", false)):
			continue
		var t: float = fposmod(c.get_meta("t") + elapsed * c.get_meta("sp"), 1.0)
		var p := _road_point(t, 4.0 if int(c.get_meta("t") * 8) % 2 == 0 else -4.0)
		var q := _road_point(t + 0.002, 4.0 if int(c.get_meta("t") * 8) % 2 == 0 else -4.0)
		c.position = p + Vector3(0, 0.15 * sin(elapsed * 2 + t * 30), 0)
		c.rotation.y = atan2(-(q - p).z, (q - p).x)
	for car_entry: Dictionary in _flying_cars:
		var vehicle := car_entry["node"] as Node3D
		if bool(vehicle.get_meta("traffic_stopped", false)):
			continue
		var axis: String = car_entry["axis"]
		var speed: float = car_entry["speed"]
		if axis == "x":
			vehicle.position.x += speed * delta
			if vehicle.position.x > 200.0:
				vehicle.position.x = -120.0
			elif vehicle.position.x < -120.0:
				vehicle.position.x = 200.0
		else:
			vehicle.position.z += speed * delta
			if vehicle.position.z > 200.0:
				vehicle.position.z = -120.0
			elif vehicle.position.z < -120.0:
				vehicle.position.z = 200.0
	for d in get_tree().get_nodes_in_group("drones"):
		var ph: float = d.get_meta("ph") + elapsed * 0.25
		d.position = Vector3(cos(ph) * 38, 26 + sin(ph * 3) * 2, sin(ph) * 38)
		d.rotation.y = elapsed
	# interaction manager
	var best: Interact.Base = null
	var bd := 99.0
	for i in get_tree().get_nodes_in_group("interactable"):
		var dd: float = player.global_position.distance_to(i.global_position)
		if dd < i.reach and dd < bd and i.can_use(self):
			best = i
			bd = dd
	if best == null:
		if prompt:
			prompt.visible = false
	else:
		if prompt == null:
			prompt = Label3D.new()
			prompt.text = "G"
			prompt.font_size = 64
			prompt.pixel_size = 0.006
			prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			prompt.no_depth_test = true
			prompt.modulate = Color("52d8ff")
			prompt.outline_size = 16
			add_child(prompt)
		prompt.visible = true
		prompt.global_position = best.global_position + Vector3(0, best.prompt_y, 0)
		if Input.is_action_just_pressed("pk_interact"):
			best.use(self)
		return


func _physics_process(_d: float) -> void:
	if player and player.global_position.y < -15.0:
		player.global_position = spawn
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
