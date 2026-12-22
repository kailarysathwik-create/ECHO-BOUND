class_name HeliosDistricts
extends Node
## Builds all four Helios Design Bible districts around Central Core:
## 01 Residential Heights, 02 Industrial Belt, 03 Skyline District, 04 Echo Fringe,
## plus cross-district traversal links and Echo bridges.

const ResidentialHeightsScript := preload(
	"res://levels/vertical_slice/residential_heights_district.gd"
)
const IndustrialBeltScript := preload(
	"res://levels/vertical_slice/industrial_belt_district.gd"
)
const SkylineDistrictScript := preload(
	"res://levels/vertical_slice/skyline_district.gd"
)
const EchoFringeScript := preload(
	"res://levels/vertical_slice/echo_fringe_district.gd"
)


static func build_all(city: Node3D, box_fn: Callable, mat: ShaderMaterial) -> void:
	var root := Node3D.new()
	root.name = "HeliosOuterDistricts"
	city.add_child(root)

	ResidentialHeightsScript.build(root, box_fn, mat)
	SkylineDistrictScript.build(root, box_fn, mat)
	IndustrialBeltScript.build(root, box_fn, mat)
	EchoFringeScript.build(root, box_fn, mat)
	_build_district_connections(root, box_fn, mat)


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
	rot_deg: Vector3 = Vector3.ZERO,
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = box_fn.call(sz)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	if solid:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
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


static func _tag_group(mi: MeshInstance3D, grp: StringName) -> void:
	if grp == &"echo":
		mi.add_to_group(&"echo")
	for ch: Node in mi.get_children():
		if ch is StaticBody3D:
			var sb := ch as StaticBody3D
			sb.add_to_group(grp)
			if grp == &"echo":
				sb.collision_layer = 2
				sb.collision_mask = 0


static func _add_antigrav_zone(
	parent: Node3D, n: String, pos: Vector3, sz: Vector3, grav_scale: float = 0.25
) -> void:
	var area := Area3D.new()
	area.name = n
	area.position = pos
	area.add_to_group(&"antigrav")
	area.set_meta("g", grav_scale)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	area.add_child(cs)
	var vis := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	var vm := StandardMaterial3D.new()
	vm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vm.albedo_color = Color(0.16, 0.72, 0.91, 0.08)
	bm.material = vm
	vis.mesh = bm
	vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	area.add_child(vis)
	parent.add_child(area)


static func _build_district_connections(
	parent: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	var grp := Node3D.new()
	grp.name = "DistrictConnections"
	parent.add_child(grp)
	var west_echo := _box(
		grp, "WestEchoBridge", Vector3(37.0, 0.4, 3.2),
		Vector3(-46.0, 10.75, 0.0), Color(0.157, 0.725, 0.910),
		box_fn, mat, 0.85, true, Vector3(0.0, 0.0, -10.2)
	)
	_tag_group(west_echo, &"echo")
	# Connector boulevard linking north avenue (-76..-134) straight into Echo Fringe checkpoint
	_box(
		grp, "NorthFringeConnector", Vector3(114.0, 0.24, 58.0),
		Vector3(-18.0, -0.10, -105.0), Color(0.32, 0.35, 0.38), box_fn, mat
	)
	for cz: float in [-86.0, -100.0, -114.0, -126.0]:
		_box(
			grp, "NorthDash_%.0f" % cz, Vector3(0.38, 0.04, 6.0),
			Vector3(-18.0, 0.04, cz), Color(0.663, 0.718, 0.722), box_fn, mat, 0.0, false
		)
	for side_x in [-27.5, -8.5]:
		_box(
			grp, "NorthCurb_%.1f" % side_x, Vector3(0.48, 0.16, 56.0),
			Vector3(side_x, 0.08, -105.0), Color(0.467, 0.482, 0.482), box_fn, mat, 0.0, false
		)
	# Pedestrian boulevard linking Skyline District podium east-west toward Central Core
	_box(
		grp, "EastDistrictWalk", Vector3(26.0, 0.24, 8.0),
		Vector3(52.0, -0.06, -48.0), Color(0.467, 0.482, 0.482), box_fn, mat
	)
	for side_z in [-52.0, -44.0]:
		_box(
			grp, "EastWalkCurb_%.0f" % side_z, Vector3(26.0, 0.18, 0.42),
			Vector3(52.0, 0.09, side_z), Color(0.125, 0.169, 0.208), box_fn, mat, 0.0, false
		)
	_add_antigrav_zone(
		grp, "PlazaEchoUplift", Vector3(18.0, 6.5, 38.0), Vector3(8.5, 12.0, 8.5), 0.25
	)
