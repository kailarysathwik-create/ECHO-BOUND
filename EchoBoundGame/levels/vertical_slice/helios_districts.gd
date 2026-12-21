class_name HeliosDistricts
extends Node
## Builds the full outer Helios districts around Central Core so the entire map feels connected:
## West Residential Heights, North-East Corporate Towers, and South Industrial Harbor Waterfront.

const CelLib := preload("res://materials/cel_material_library.gd")
const TURBINE_SCENE := preload("res://assets/city/rooftop_turbine.glb")


static func build_all(city: Node3D, box_fn: Callable, mat: ShaderMaterial) -> void:
	var root := Node3D.new()
	root.name = "HeliosOuterDistricts"
	city.add_child(root)

	_build_residential_heights(root, box_fn, mat)
	_build_corporate_towers(root, box_fn, mat)
	_build_industrial_harbor(root, box_fn, mat)


static func _box(
	parent: Node3D,
	n: String,
	sz: Vector3,
	pos: Vector3,
	col: Color,
	box_fn: Callable,
	mat: ShaderMaterial,
	emit: float = 0.0,
	solid: bool = true,
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = box_fn.call(sz)
	mi.position = pos
	mi.material_override = mat
	if solid:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	parent.add_child(mi)
	if DisplayServer.get_name() != "headless":
		mi.set_instance_shader_parameter("instance_tint", col)
		mi.set_instance_shader_parameter("instance_emission", emit)
	return mi


static func _build_residential_heights(
	parent: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	var grp := Node3D.new()
	grp.name = "ResidentialHeights"
	parent.add_child(grp)
	var wall_a := Color(0.54, 0.56, 0.64)
	var wall_b := Color(0.42, 0.46, 0.56)
	var trim := Color(0.95, 0.68, 0.28)
	var blocks: Array = [
		[Vector3(-60.0, 0.0, 12.0), Vector3(14.0, 14.0, 16.0), wall_a],
		[Vector3(-60.0, 0.0, -18.0), Vector3(16.0, 18.0, 14.0), wall_b],
		[Vector3(-56.0, 0.0, -44.0), Vector3(14.0, 12.0, 14.0), wall_a],
		[Vector3(-62.0, 0.0, 38.0), Vector3(12.0, 16.0, 16.0), wall_b],
	]
	for i in blocks.size():
		var bp: Vector3 = blocks[i][0]
		var sz: Vector3 = blocks[i][1]
		var base_c: Color = blocks[i][2]
		_box(grp, "ResBlock_%d" % i, sz, bp + Vector3(0, sz.y * 0.5, 0), base_c, box_fn, mat)
		_box(
			grp, "ResTrim_%d" % i, Vector3(sz.x + 0.3, 0.45, sz.z + 0.3),
			bp + Vector3(0, sz.y + 0.2, 0), trim, box_fn, mat, 1.3, false
		)
		# Water tank or rooftop turbine on each residential terrace
		if i % 2 == 0 and TURBINE_SCENE:
			var t := TURBINE_SCENE.instantiate() as Node3D
			if t:
				t.position = bp + Vector3(0, sz.y, 0)
				grp.add_child(t)
				CelLib.apply_sculta_cel(t, Color.WHITE, 1.4)
		else:
			_box(
				grp, "WaterTank_%d" % i, Vector3(3.2, 2.8, 3.2),
				bp + Vector3(2.2, sz.y + 1.4, -2.0), Color(0.58, 0.38, 0.24), box_fn, mat
			)
	# Connecting pedestrian rooftop skywalk across West block gap
	_box(
		grp, "ResSkywalk", Vector3(4.5, 0.45, 16.0),
		Vector3(-58.0, 14.2, -3.0), Color(0.28, 0.34, 0.44), box_fn, mat
	)


static func _build_corporate_towers(
	parent: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	var grp := Node3D.new()
	grp.name = "CorporateTowers"
	parent.add_child(grp)
	var glass_dark := Color(0.18, 0.26, 0.38)
	var slate := Color(0.28, 0.34, 0.46)
	var cyan := Color(0.16, 0.88, 1.0)
	var towers: Array = [
		[Vector3(98.0, 0.0, -28.0), Vector3(18.0, 52.0, 18.0)],
		[Vector3(122.0, 0.0, -56.0), Vector3(20.0, 68.0, 20.0)],
		[Vector3(94.0, 0.0, -78.0), Vector3(22.0, 58.0, 18.0)],
		[Vector3(54.0, 0.0, -96.0), Vector3(20.0, 48.0, 18.0)],
		[Vector3(18.0, 0.0, -102.0), Vector3(24.0, 62.0, 20.0)],
	]
	for i in towers.size():
		var tp: Vector3 = towers[i][0]
		var sz: Vector3 = towers[i][1]
		var c: Color = glass_dark if i % 2 == 0 else slate
		_box(grp, "CorpTower_%d" % i, sz, tp + Vector3(0, sz.y * 0.5, 0), c, box_fn, mat)
		_box(
			grp, "CorpCrown_%d" % i, Vector3(sz.x * 0.72, 0.85, sz.z * 0.72),
			tp + Vector3(0, sz.y + 0.45, 0), cyan, box_fn, mat, 1.8, false
		)
		_box(
			grp, "CorpBand_%d" % i, Vector3(sz.x + 0.35, 0.55, sz.z + 0.35),
			tp + Vector3(0, sz.y * 0.65, 0), cyan, box_fn, mat, 1.4, false
		)
	# Elevated corporate skybridge
	_box(
		grp, "CorpBridge", Vector3(24.0, 0.6, 3.8),
		Vector3(109.0, 26.0, -42.0), slate, box_fn, mat
	)


static func _build_industrial_harbor(
	parent: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	var grp := Node3D.new()
	grp.name = "IndustrialHarbor"
	parent.add_child(grp)
	var steel := Color(0.32, 0.36, 0.42)
	var orange := Color(0.88, 0.48, 0.14)
	var teal := Color(0.16, 0.58, 0.66)
	var quay_col := Color(0.28, 0.31, 0.36)

	# Solid concrete waterfront pier linking South Ring Road down to Ocean
	_box(
		grp, "HarborPierDeck", Vector3(170.0, 1.0, 74.0),
		Vector3(24.0, -0.5, 114.0), quay_col, box_fn, mat
	)
	var whses: Array = [
		[Vector3(-34.0, 0.0, 108.0), Vector3(26.0, 11.0, 22.0)],
		[Vector3(18.0, 0.0, 118.0), Vector3(30.0, 12.0, 24.0)],
		[Vector3(76.0, 0.0, 112.0), Vector3(24.0, 10.0, 26.0)],
	]
	for i in whses.size():
		var wp: Vector3 = whses[i][0]
		var sz: Vector3 = whses[i][1]
		_box(grp, "HarborWhse_%d" % i, sz, wp + Vector3(0, sz.y * 0.5, 0), steel, box_fn, mat)
		_box(
			grp, "HarborStripe_%d" % i, Vector3(sz.x + 0.25, 0.7, sz.z + 0.25),
			wp + Vector3(0, sz.y * 0.78, 0), orange, box_fn, mat, 0.6, false
		)

	# Cargo shipping container stacks along pier
	var stacks: Array = [
		[Vector3(-6.0, 0.0, 102.0), orange],
		[Vector3(-6.0, 2.7, 102.0), teal],
		[Vector3(44.0, 0.0, 106.0), teal],
		[Vector3(44.0, 2.7, 106.0), orange],
		[Vector3(52.0, 0.0, 124.0), steel],
	]
	for si in stacks.size():
		_box(
			grp, "Container_%d" % si, Vector3(6.8, 2.6, 2.8),
			stacks[si][0] + Vector3(0, 1.3, 0), stacks[si][1], box_fn, mat
		)

	# Twin Harbor Gantry Cranes overlooking the Ocean
	for cx: float in [-18.0, 48.0]:
		_box(
			grp, "CraneLegL_%.0f" % cx, Vector3(1.6, 26.0, 1.6),
			Vector3(cx - 5.0, 13.0, 144.0), orange, box_fn, mat
		)
		_box(
			grp, "CraneLegR_%.0f" % cx, Vector3(1.6, 26.0, 1.6),
			Vector3(cx + 5.0, 13.0, 144.0), orange, box_fn, mat
		)
		_box(
			grp, "CraneBoom_%.0f" % cx, Vector3(14.0, 2.0, 22.0),
			Vector3(cx, 25.5, 148.0), orange, box_fn, mat
		)
