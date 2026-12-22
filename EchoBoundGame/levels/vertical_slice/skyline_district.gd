class_name SkylineDistrict
extends RefCounted
## District 03: Skyline District — five reusable tower families (A-E), structurally braced
## skybridges, elevated transit station, helipad deck, and corporate plaza gardens.
## Preserves node name "CorporateTowers" and all existing test/delivery node paths.

const CelLib := preload("res://materials/cel_material_library.gd")
const DISPLAY_FONT := preload("res://assets/fonts/Chillax-Bold.otf")
const LAMP_SCENE := preload("res://assets/city/street_lamp.glb")

const TOTEM_SCENE := preload("res://assets/environments/skyline_district/sky_info_totem.glb")
const DISH_SCENE := preload("res://assets/environments/skyline_district/sky_comm_dish.glb")
const GARDEN_SCENE := preload("res://assets/environments/skyline_district/sky_plaza_garden.glb")
const SHELTER_SCENE := preload("res://assets/environments/skyline_district/sky_transit_shelter.glb")

# Locked Helios palette — crisp corporate metal/glass separation
const COL_GRAPHITE := Color(0.125, 0.169, 0.208)      # #202B35 external ribs & frames
const COL_STEEL := Color(0.325, 0.388, 0.416)         # #53636A tower shells & decks
const COL_CONCRETE := Color(0.467, 0.482, 0.482)      # #777B7B plaza & podium slabs
const COL_MIST := Color(0.663, 0.718, 0.722)          # #A9B7B8 light architectural trim
const COL_GLASS := Color(0.149, 0.275, 0.361)         # #26465C cool unlit curtain wall
const COL_CYAN := Color(0.157, 0.725, 0.910)          # #28B9E8 transit / crown accents ONLY
const COL_AMBER := Color(0.914, 0.643, 0.373)         # #E9A45F commercial window strip ONLY


static func build(parent: Node3D, box_fn: Callable, mat: ShaderMaterial) -> void:
	var grp := Node3D.new()
	grp.name = "CorporateTowers"
	parent.add_child(grp)

	_build_ground_and_podium(grp, box_fn, mat)
	_build_towers(grp, box_fn, mat)
	_build_skybridges_and_transit(grp, box_fn, mat)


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


static func _mount(
	parent: Node3D,
	scene: PackedScene,
	n: String,
	pos: Vector3,
	rot_y: float = 0.0,
	col_sz: Vector3 = Vector3.ZERO,
	emissive: float = 1.0,
) -> Node3D:
	if not scene:
		return null
	var inst := scene.instantiate() as Node3D
	if not inst:
		return null
	inst.name = n
	inst.position = pos
	inst.rotation_degrees.y = rot_y
	parent.add_child(inst)
	CelLib.apply_sculta_cel(inst, Color.WHITE, emissive)
	if col_sz != Vector3.ZERO:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = col_sz
		cs.shape = bs
		cs.position = Vector3(0.0, col_sz.y * 0.5, 0.0)
		sb.add_child(cs)
		inst.add_child(sb)
	return inst


static func _sign(parent: Node3D, text: String, pos: Vector3, rot_y: float, col: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.rotation_degrees.y = rot_y
	lbl.font = DISPLAY_FONT
	lbl.font_size = 56
	lbl.pixel_size = 0.015
	lbl.modulate = col
	lbl.outline_modulate = Color(0.06, 0.08, 0.11)
	lbl.outline_size = 12
	parent.add_child(lbl)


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
	vm.albedo_color = Color(0.16, 0.72, 0.91, 0.07)
	bm.material = vm
	vis.mesh = bm
	vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	area.add_child(vis)
	parent.add_child(area)


static func _build_ground_and_podium(
	grp: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	# Non-overlapping corporate foundation apron (x = +39..+178, z = -134..-10, top = +0.04)
	_box(
		grp, "SkylineDeck", Vector3(139.0, 0.24, 124.0),
		Vector3(108.5, -0.08, -72.0), COL_CONCRETE.darkened(0.08), box_fn, mat
	)
	# Illuminated futuristic plaza floor strips & east boulevard light arches
	for gz: float in [-48.0, -66.0]:
		_box(
			grp, "SkyFloorStrip_%.0f" % gz, Vector3(110.0, 0.04, 0.45),
			Vector3(106.0, 0.065, gz), COL_CYAN, box_fn, mat, 0.72, false
		)
	for az: float in [-32.0, -62.0, -96.0]:
		for sx in [132.0, 146.0]:
			_box(
				grp, "SkyBlvdLeg_%.0f_%.0f" % [az, sx], Vector3(0.85, 8.2, 0.85),
				Vector3(sx, 4.1, az), COL_GRAPHITE, box_fn, mat
			)
		_box(
			grp, "SkyBlvdArch_%.0f" % az, Vector3(15.0, 0.7, 0.9),
			Vector3(139.0, 8.1, az), COL_CYAN, box_fn, mat, 0.75, false
		)
	for gp: Vector3 in [
		Vector3(108.0, 0.04, -56.0), Vector3(118.0, 0.04, -40.0), Vector3(104.0, 0.04, -108.0)
	]:
		_mount(
			grp, GARDEN_SCENE, "SkyFillGarden_%.0f_%.0f" % [gp.x, gp.z],
			gp, 0.0, Vector3(3.6, 1.1, 1.4), 0.7
		)
		_mount(
			grp, TOTEM_SCENE, "SkyFillTotem_%.0f_%.0f" % [gp.x, gp.z],
			gp + Vector3(3.2, 0.0, 0.0), -90.0, Vector3(0.8, 3.4, 1.1), 1.0
		)
	_box(
		grp, "CorpPodiumPlaza", Vector3(26.0, 2.0, 24.0),
		Vector3(78.0, 1.0, -48.0), COL_STEEL, box_fn, mat
	)
	for st: int in range(3):
		_box(
			grp, "CorpStep_%d" % st, Vector3(1.2, 0.65 * float(3 - st), 8.0),
			Vector3(64.4 - float(st) * 1.15, 0.32 * float(3 - st), -48.0),
			COL_CONCRETE, box_fn, mat
		)
	_box(
		grp, "CorpPlazaBasin", Vector3(7.0, 0.55, 7.0),
		Vector3(78.0, 2.25, -48.0), COL_GLASS.lightened(0.18), box_fn, mat, 0.28
	)
	_box(
		grp, "CorpPodiumLamp", Vector3(0.45, 5.8, 0.45),
		Vector3(78.0, 5.1, -48.0), COL_CYAN, box_fn, mat, 1.1, false
	)
	_mount(grp, LAMP_SCENE, "CorpLampA", Vector3(68.0, 2.0, -40.0), 0.0, Vector3.ZERO, 1.0)
	_mount(grp, LAMP_SCENE, "CorpLampB", Vector3(88.0, 2.0, -56.0), 0.0, Vector3.ZERO, 1.0)
	_mount(
		grp, GARDEN_SCENE, "CorpGardenA", Vector3(70.0, 2.0, -55.0), 0.0, Vector3(3.6, 1.1, 1.4), 0.8
	)
	_mount(
		grp, GARDEN_SCENE, "CorpGardenB", Vector3(86.0, 2.0, -41.0), 90.0, Vector3(1.4, 1.1, 3.6), 0.8
	)
	_mount(
		grp, TOTEM_SCENE, "CorpTotemA", Vector3(67.5, 2.0, -48.0), 90.0, Vector3(0.8, 3.4, 1.1), 1.0
	)
	_mount(
		grp, TOTEM_SCENE, "CorpTotemB", Vector3(88.5, 2.0, -48.0), -90.0, Vector3(0.8, 3.4, 1.1), 1.0
	)
	_sign(grp, "SKYLINE DISTRICT", Vector3(67.0, 12.2, -35.0), -35.0, COL_CYAN)


static func _build_towers(grp: Node3D, box_fn: Callable, mat: ShaderMaterial) -> void:
	# [family (0=A..4=E), pos, size, body_color]
	var towers: Array = [
		[0, Vector3(98.0, 0.0, -28.0), Vector3(18.0, 52.0, 18.0), COL_STEEL],
		[1, Vector3(122.0, 0.0, -56.0), Vector3(20.0, 68.0, 20.0), COL_GLASS],
		[2, Vector3(94.0, 0.0, -78.0), Vector3(22.0, 58.0, 18.0), COL_MIST.darkened(0.18)],
		[3, Vector3(54.0, 0.0, -96.0), Vector3(20.0, 48.0, 18.0), COL_STEEL.darkened(0.10)],
		[4, Vector3(18.0, 0.0, -102.0), Vector3(24.0, 62.0, 20.0), COL_GLASS],
		[0, Vector3(124.0, 0.0, -98.0), Vector3(18.0, 44.0, 18.0), COL_MIST.darkened(0.24)],
		[3, Vector3(62.0, 0.0, -48.0), Vector3(14.0, 28.0, 14.0), COL_STEEL],
		[1, Vector3(154.0, 0.0, -34.0), Vector3(20.0, 56.0, 22.0), COL_GLASS],
		[2, Vector3(154.0, 0.0, -82.0), Vector3(22.0, 74.0, 20.0), COL_STEEL.darkened(0.08)],
	]
	for i in towers.size():
		_build_tower(grp, i, towers[i], box_fn, mat)


static func _build_tower(
	grp: Node3D, i: int, spec: Array, box_fn: Callable, mat: ShaderMaterial
) -> void:
	var fam: int = spec[0]
	var tp: Vector3 = spec[1]
	var sz: Vector3 = spec[2]
	var body_c: Color = spec[3]
	_box(grp, "CorpTower_%d" % i, sz, tp + Vector3(0, sz.y * 0.5, 0), body_c, box_fn, mat)
	# Structural graphite lobby base grounding every skyscraper
	_box(
		grp, "CorpBase_%d" % i, Vector3(sz.x + 0.6, 5.2, sz.z + 0.6),
		tp + Vector3(0, 2.6, 0), COL_GRAPHITE, box_fn, mat, 0.0, false
	)
	# Sleek vertical curtain-wall mullions giving high-rise architectural scale
	for mx in [-sz.x * 0.25, sz.x * 0.25]:
		_box(
			grp, "CorpMullX_%d_%.1f" % [i, mx], Vector3(0.45, sz.y, sz.z + 0.34),
			tp + Vector3(mx, sz.y * 0.5, 0.0), COL_GRAPHITE, box_fn, mat, 0.0, false
		)
	# All-around glazed window bands so no tower side ever looks blank
	var bands: int = maxi(3, int(sz.y / 11.0))
	for bi in range(1, bands):
		var by: float = float(bi) * (sz.y / float(bands))
		var warm: bool = (i + bi) % 4 == 0
		_box(
			grp, "CorpWinBand_%d_%d" % [i, bi], Vector3(sz.x + 0.2, 2.2, sz.z + 0.2),
			tp + Vector3(0.0, by, 0.0),
			COL_AMBER if warm else COL_GLASS.darkened(0.18),
			box_fn, mat, 0.28 if warm else 0.0, false
		)
	# Distinct architectural silhouette per tower family A..E
	var top_sz := Vector3(sz.x * 0.72, 9.0, sz.z * 0.72)
	if fam == 2:
		# Family C: Offset stacked geometric volume
		_box(
			grp, "CorpSetback_%d" % i, top_sz,
			tp + Vector3(sz.x * 0.14, sz.y + 4.5, -sz.z * 0.10),
			COL_STEEL, box_fn, mat
		)
	else:
		_box(
			grp, "CorpSetback_%d" % i, top_sz,
			tp + Vector3(0, sz.y + 4.5, 0),
			COL_MIST.darkened(0.15) if fam == 1 else body_c.lightened(0.08),
			box_fn, mat
		)
	if fam == 3:
		# Family D: Exposed vertical graphite structural ribs on all four corners
		for sx in [-1.0, 1.0]:
			for sz_s in [-1.0, 1.0]:
				_box(
					grp, "CorpRib_%d_%.0f_%.0f" % [i, sx, sz_s],
					Vector3(1.1, sz.y + 1.0, 1.1),
					tp + Vector3(sx * (sz.x * 0.5 + 0.12), sz.y * 0.5, sz_s * (sz.z * 0.5 + 0.12)),
					COL_GRAPHITE, box_fn, mat, 0.0, false
				)
	if fam == 1 or fam == 4:
		_box(
			grp, "CorpSpire_%d" % i, Vector3(0.85, 13.0, 0.85),
			tp + Vector3(0, sz.y + 15.5, 0), COL_GRAPHITE, box_fn, mat, 0.0, false
		)
	# Restrained cyan architectural crown trim (no oversized blinding slabs)
	_box(
		grp, "CorpCrown_%d" % i, Vector3(top_sz.x + 0.25, 0.48, top_sz.z + 0.25),
		tp + Vector3(0, sz.y + 8.85, 0), COL_CYAN, box_fn, mat, 0.72, false
	)
	if i == 6:
		# Helipad-style landing marking on CorpTower_6 (delivery drop destination)
		_box(
			grp, "CorpHelipadPad", Vector3(8.5, 0.14, 8.5),
			tp + Vector3(0, sz.y + 9.08, 0), COL_GRAPHITE, box_fn, mat, 0.0, false
		)
		_box(
			grp, "CorpHelipadH_L", Vector3(0.65, 0.18, 4.4),
			tp + Vector3(-1.4, sz.y + 9.10, 0), COL_AMBER, box_fn, mat, 0.22, false
		)
		_box(
			grp, "CorpHelipadH_R", Vector3(0.65, 0.18, 4.4),
			tp + Vector3(1.4, sz.y + 9.10, 0), COL_AMBER, box_fn, mat, 0.22, false
		)
		_box(
			grp, "CorpHelipadH_M", Vector3(3.4, 0.18, 0.65),
			tp + Vector3(0, sz.y + 9.10, 0), COL_AMBER, box_fn, mat, 0.22, false
		)
	elif i % 2 == 1:
		_mount(
			grp, DISH_SCENE, "CorpDish_%d" % i,
			tp + Vector3(top_sz.x * 0.22, sz.y + 9.0, -top_sz.z * 0.22),
			45.0 * float(i), Vector3(1.6, 2.8, 1.6), 0.9
		)


static func _build_skybridges_and_transit(
	grp: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	# Structurally framed skybridge linking CorpTower_0 and CorpTower_1
	_box(
		grp, "CorpBridge", Vector3(24.0, 0.6, 3.8),
		Vector3(109.0, 26.0, -42.0), COL_STEEL, box_fn, mat
	)
	_box(
		grp, "CorpBridgeTop", Vector3(24.0, 0.35, 3.9),
		Vector3(109.0, 29.1, -42.0), COL_GRAPHITE, box_fn, mat, 0.0, false
	)
	for side_z in [-1.85, 1.85]:
		_box(
			grp, "CorpBridgeGlass_%.1f" % side_z, Vector3(24.0, 1.1, 0.16),
			Vector3(109.0, 26.85, -42.0 + side_z), COL_GLASS, box_fn, mat, 0.0, false
		)
		for mx in [-9.0, -3.0, 3.0, 9.0]:
			_box(
				grp, "CorpBridgeMullion_%.1f_%.0f" % [side_z, mx], Vector3(0.28, 3.0, 0.28),
				Vector3(109.0 + mx, 27.6, -42.0 + side_z), COL_GRAPHITE, box_fn, mat, 0.0, false
			)
	_box(
		grp, "CorpSkyBridgeLower", Vector3(28.0, 0.6, 3.8),
		Vector3(80.0, 18.0, -48.0), COL_STEEL, box_fn, mat
	)
	# Elevated Transit Station platform along MonorailDeck (x = 32, y = 26)
	_box(
		grp, "SkyTransitPlatform", Vector3(6.2, 0.9, 26.0),
		Vector3(38.0, 26.1, -68.0), COL_CONCRETE, box_fn, mat
	)
	for pz: float in [-59.0, -77.0]:
		_box(
			grp, "SkyTransitPillar_%.0f" % pz, Vector3(1.8, 26.0, 1.8),
			Vector3(38.0, 13.0, pz), COL_GRAPHITE, box_fn, mat
		)
	_box(
		grp, "SkyTransitRailE", Vector3(0.24, 1.05, 25.8),
		Vector3(40.95, 27.05, -68.0), COL_GRAPHITE, box_fn, mat, 0.0, false
	)
	_mount(
		grp, SHELTER_SCENE, "SkyTransitCanopyA",
		Vector3(39.4, 26.55, -62.0), -90.0, Vector3(2.1, 2.9, 5.8), 1.0
	)
	_mount(
		grp, SHELTER_SCENE, "SkyTransitCanopyB",
		Vector3(39.4, 26.55, -74.0), -90.0, Vector3(2.1, 2.9, 5.8), 1.0
	)
	_add_antigrav_zone(
		grp, "CorpAntigravAtrium", Vector3(78.0, 18.0, -38.0), Vector3(14.0, 32.0, 14.0), 0.25
	)
	var corp_echo := _box(
		grp, "CorpEchoSkyway", Vector3(28.0, 0.4, 3.2),
		Vector3(79.0, 28.0, -34.0), COL_CYAN, box_fn, mat, 0.85
	)
	_tag_group(corp_echo, &"echo")
