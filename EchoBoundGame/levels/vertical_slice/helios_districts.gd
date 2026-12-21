class_name HeliosDistricts
extends Node
## Builds the full outer Helios districts around Central Core so the entire map is playable,
## detailed, and linked by ramps, skybridges, balance beams, Echo bridges, and Low-G zones.

const CelLib := preload("res://materials/cel_material_library.gd")
const TURBINE_SCENE := preload("res://assets/city/rooftop_turbine.glb")
const LAMP_SCENE := preload("res://assets/city/street_lamp.glb")
const KIOSK_SCENE := preload("res://assets/city/cyber_kiosk.glb")
const SCIFI_CRATE_SCENE := preload("res://assets/props/scifi_crate/SciFiCrate.tscn")
const DISPLAY_FONT := preload("res://assets/fonts/Chillax-Bold.otf")


static func build_all(city: Node3D, box_fn: Callable, mat: ShaderMaterial) -> void:
	var root := Node3D.new()
	root.name = "HeliosOuterDistricts"
	city.add_child(root)

	_build_residential_heights(root, box_fn, mat)
	_build_corporate_towers(root, box_fn, mat)
	_build_industrial_harbor(root, box_fn, mat)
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


static func _sign(parent: Node3D, text: String, pos: Vector3, rot_y: float, col: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.rotation_degrees.y = rot_y
	lbl.font = DISPLAY_FONT
	lbl.font_size = 56
	lbl.pixel_size = 0.015
	lbl.modulate = col
	lbl.outline_modulate = Color(0.03, 0.04, 0.08)
	lbl.outline_size = 12
	parent.add_child(lbl)


static func _spawn_prop(
	parent: Node3D, scene: PackedScene, n: String, pos: Vector3, rot_y: float = 0.0
) -> void:
	if not scene:
		return
	var inst := scene.instantiate() as Node3D
	if not inst:
		return
	inst.name = n
	inst.position = pos
	inst.rotation_degrees.y = rot_y
	parent.add_child(inst)
	CelLib.apply_sculta_cel(inst, Color.WHITE, 1.5)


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
	vm.albedo_color = Color(0.26, 0.72, 1.0, 0.08)
	bm.material = vm
	vis.mesh = bm
	vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	area.add_child(vis)
	parent.add_child(area)


static func _build_residential_heights(
	parent: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	var grp := Node3D.new()
	grp.name = "ResidentialHeights"
	parent.add_child(grp)
	var wall_a := Color(0.56, 0.58, 0.66)
	var wall_b := Color(0.44, 0.48, 0.58)
	var trim := Color(0.95, 0.68, 0.28)
	var glass := Color(0.20, 0.34, 0.48)
	var slate := Color(0.26, 0.30, 0.38)
	var awning_cols: Array[Color] = [
		Color(0.92, 0.54, 0.16), Color(0.16, 0.72, 0.78), Color(0.84, 0.28, 0.40)
	]
	var blocks: Array = [
		[Vector3(-60.0, 0.0, 12.0), Vector3(14.0, 14.0, 16.0), wall_a],
		[Vector3(-60.0, 0.0, -18.0), Vector3(16.0, 18.0, 14.0), wall_b],
		[Vector3(-56.0, 0.0, -44.0), Vector3(14.0, 12.0, 14.0), wall_a],
		[Vector3(-62.0, 0.0, 38.0), Vector3(12.0, 16.0, 16.0), wall_b],
		[Vector3(-62.0, 0.0, -72.0), Vector3(14.0, 15.0, 16.0), wall_a],
	]
	for i in blocks.size():
		var bp: Vector3 = blocks[i][0]
		var sz: Vector3 = blocks[i][1]
		var base_c: Color = blocks[i][2]
		_box(grp, "ResBlock_%d" % i, sz, bp + Vector3(0, sz.y * 0.5, 0), base_c, box_fn, mat)
		# Stepped penthouse box for richer skyline silhouette
		_box(
			grp, "ResPenthouse_%d" % i, Vector3(sz.x * 0.48, 2.2, sz.z * 0.42),
			bp + Vector3(-1.5, sz.y + 1.1, -1.5), base_c.darkened(0.12), box_fn, mat
		)
		_box(
			grp, "ResTrim_%d" % i, Vector3(sz.x + 0.35, 0.45, sz.z + 0.35),
			bp + Vector3(0, sz.y + 0.22, 0), trim, box_fn, mat, 1.3, false
		)
		# Ground storefront awning + balcony ledges + rooftop antenna spire
		_box(
			grp, "ResAwning_%d" % i, Vector3(2.4, 0.24, sz.z * 0.65),
			bp + Vector3(sz.x * 0.5 + 1.1, 3.6, 0.0),
			awning_cols[i % awning_cols.size()], box_fn, mat, 0.45, false
		)
		var floors: int = maxi(2, int(sz.y / 3.8))
		for fl in range(1, floors):
			_box(
				grp, "ResWin_%d_%d" % [i, fl], Vector3(0.18, 1.2, sz.z * 0.72),
				bp + Vector3(sz.x * 0.5 + 0.08, float(fl) * 3.4, 0.0),
				glass, box_fn, mat, 0.45, false
			)
			if fl % 2 == 1:
				_box(
					grp, "ResBalcony_%d_%d" % [i, fl], Vector3(1.1, 0.22, sz.z * 0.58),
					bp + Vector3(sz.x * 0.5 + 0.5, float(fl) * 3.4 - 0.65, 0.0),
					slate, box_fn, mat
				)
		if i % 2 == 0 and TURBINE_SCENE:
			_spawn_prop(grp, TURBINE_SCENE, "ResTurbine_%d" % i, bp + Vector3(-1.5, sz.y + 2.2, -1.5))
		else:
			_box(
				grp, "WaterTank_%d" % i, Vector3(3.2, 2.8, 3.2),
				bp + Vector3(2.2, sz.y + 1.4, -2.0), Color(0.58, 0.38, 0.24), box_fn, mat
			)
			_box(
				grp, "ResMast_%d" % i, Vector3(0.24, 5.5, 0.24),
				bp + Vector3(-3.0, sz.y + 2.75, 2.5), slate, box_fn, mat, 0.0, false
			)
		if SCIFI_CRATE_SCENE and i < 3:
			var crate := SCIFI_CRATE_SCENE.instantiate() as Node3D
			if crate:
				crate.position = bp + Vector3(2.8, sz.y, 3.2)
				grp.add_child(crate)

	# Streetlamps & cyber kiosk along West Residential avenue
	for lz: float in [-32.0, -6.0, 22.0]:
		_spawn_prop(grp, LAMP_SCENE, "ResLamp_%.0f" % lz, Vector3(-47.0, 0.0, lz), 90.0)
	_spawn_prop(grp, KIOSK_SCENE, "ResKiosk", Vector3(-49.0, 0.0, 2.0), 90.0)

	# Ground-to-rooftop maintenance ramp onto ResBlock_2 (-56, 12, -44)
	_box(
		grp, "ResAccessRamp", Vector3(4.2, 0.45, 22.8),
		Vector3(-52.0, 6.0, -27.5), slate, box_fn, mat, 0.0, true, Vector3(31.5, 0.0, 0.0)
	)
	_box(
		grp, "ResLandingDeck", Vector3(8.5, 0.5, 6.5),
		Vector3(-50.5, 11.8, -38.5), slate, box_fn, mat
	)
	_box(
		grp, "ResSkywalk", Vector3(4.5, 0.45, 16.0),
		Vector3(-58.0, 14.2, -3.0), slate, box_fn, mat
	)
	var res_beam := _box(
		grp, "ResBalanceBeam", Vector3(0.4, 0.26, 12.0),
		Vector3(-60.0, 14.25, 25.0), trim, box_fn, mat, 0.35
	)
	_tag_group(res_beam, &"beam")
	var res_bar := _box(
		grp, "ResSwingBar", Vector3(4.0, 0.16, 0.16),
		Vector3(-58.0, 16.6, -4.0), Color(0.18, 0.90, 1.0), box_fn, mat, 1.5
	)
	_tag_group(res_bar, &"flow_bar")
	_sign(grp, "RESIDENTIAL HEIGHTS", Vector3(-52.5, 9.2, -34.0), 90.0, trim)


static func _build_corporate_towers(
	parent: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	var grp := Node3D.new()
	grp.name = "CorporateTowers"
	parent.add_child(grp)
	var glass_dark := Color(0.16, 0.24, 0.38)
	var slate := Color(0.28, 0.34, 0.46)
	var cyan := Color(0.16, 0.90, 1.0)
	var towers: Array = [
		[Vector3(98.0, 0.0, -28.0), Vector3(18.0, 52.0, 18.0)],
		[Vector3(122.0, 0.0, -56.0), Vector3(20.0, 68.0, 20.0)],
		[Vector3(94.0, 0.0, -78.0), Vector3(22.0, 58.0, 18.0)],
		[Vector3(54.0, 0.0, -96.0), Vector3(20.0, 48.0, 18.0)],
		[Vector3(18.0, 0.0, -102.0), Vector3(24.0, 62.0, 20.0)],
		[Vector3(124.0, 0.0, -98.0), Vector3(18.0, 44.0, 18.0)],
		[Vector3(62.0, 0.0, -48.0), Vector3(14.0, 28.0, 14.0)],
	]
	for i in towers.size():
		var tp: Vector3 = towers[i][0]
		var sz: Vector3 = towers[i][1]
		var c: Color = glass_dark if i % 2 == 0 else slate
		_box(grp, "CorpTower_%d" % i, sz, tp + Vector3(0, sz.y * 0.5, 0), c, box_fn, mat)
		# Stepped skyscraper setback tier + spire tip for dramatic skyline silhouette
		var top_sz := Vector3(sz.x * 0.72, 9.0, sz.z * 0.72)
		_box(
			grp, "CorpSetback_%d" % i, top_sz, tp + Vector3(0, sz.y + 4.5, 0),
			c.lightened(0.08), box_fn, mat
		)
		_box(
			grp, "CorpCrown_%d" % i, Vector3(top_sz.x * 0.88, 0.85, top_sz.z * 0.88),
			tp + Vector3(0, sz.y + 9.45, 0), cyan, box_fn, mat, 1.8, false
		)
		_box(
			grp, "CorpBand_%d" % i, Vector3(sz.x + 0.35, 0.55, sz.z + 0.35),
			tp + Vector3(0, sz.y * 0.65, 0), cyan, box_fn, mat, 1.4, false
		)
		_box(
			grp, "CorpFin_%d" % i, Vector3(0.42, sz.y * 0.86, 0.42),
			tp + Vector3(-sz.x * 0.5 - 0.12, sz.y * 0.46, sz.z * 0.5 - 1.2),
			cyan, box_fn, mat, 1.25, false
		)
		if i % 2 == 0:
			_box(
				grp, "CorpSpire_%d" % i, Vector3(0.75, 11.0, 0.75),
				tp + Vector3(0, sz.y + 15.0, 0), slate, box_fn, mat, 0.4, false
			)

	# Elevated podium, plaza fountain ring, streetlamps & skybridges
	_box(
		grp, "CorpPodiumPlaza", Vector3(26.0, 2.0, 24.0),
		Vector3(78.0, 1.0, -48.0), slate, box_fn, mat
	)
	_box(
		grp, "CorpPlazaBasin", Vector3(7.0, 0.55, 7.0),
		Vector3(78.0, 2.25, -48.0), Color(0.14, 0.56, 0.78), box_fn, mat, 0.75
	)
	_box(
		grp, "CorpPodiumLamp", Vector3(0.5, 6.0, 0.5),
		Vector3(78.0, 5.2, -48.0), cyan, box_fn, mat, 1.8, false
	)
	_spawn_prop(grp, LAMP_SCENE, "CorpLampA", Vector3(68.0, 2.0, -40.0))
	_spawn_prop(grp, LAMP_SCENE, "CorpLampB", Vector3(88.0, 2.0, -56.0))
	_box(
		grp, "CorpBridge", Vector3(24.0, 0.6, 3.8),
		Vector3(109.0, 26.0, -42.0), slate, box_fn, mat
	)
	_box(
		grp, "CorpBridgeRailN", Vector3(24.0, 0.9, 0.25),
		Vector3(109.0, 26.75, -43.8), cyan, box_fn, mat, 0.7, false
	)
	_box(
		grp, "CorpSkyBridgeLower", Vector3(28.0, 0.6, 3.8),
		Vector3(80.0, 18.0, -48.0), slate, box_fn, mat
	)
	_add_antigrav_zone(
		grp, "CorpAntigravAtrium", Vector3(78.0, 18.0, -38.0), Vector3(14.0, 32.0, 14.0), 0.25
	)
	var corp_echo := _box(
		grp, "CorpEchoSkyway", Vector3(28.0, 0.4, 3.2),
		Vector3(79.0, 28.0, -34.0), Color(0.22, 0.96, 0.90), box_fn, mat, 0.9
	)
	_tag_group(corp_echo, &"echo")
	_sign(grp, "CORPORATE TOWERS", Vector3(68.0, 11.5, -36.0), -35.0, cyan)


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

	_box(
		grp, "HarborPierDeck", Vector3(186.0, 1.0, 84.0),
		Vector3(24.0, -0.5, 118.0), quay_col, box_fn, mat
	)
	var whses: Array = [
		[Vector3(-34.0, 0.0, 108.0), Vector3(26.0, 11.0, 22.0)],
		[Vector3(18.0, 0.0, 118.0), Vector3(30.0, 12.0, 24.0)],
		[Vector3(76.0, 0.0, 112.0), Vector3(24.0, 10.0, 26.0)],
		[Vector3(106.0, 0.0, 134.0), Vector3(18.0, 9.0, 18.0)],
	]
	for i in whses.size():
		var wp: Vector3 = whses[i][0]
		var sz: Vector3 = whses[i][1]
		_box(grp, "HarborWhse_%d" % i, sz, wp + Vector3(0, sz.y * 0.5, 0), steel, box_fn, mat)
		_box(
			grp, "HarborStripe_%d" % i, Vector3(sz.x + 0.25, 0.7, sz.z + 0.25),
			wp + Vector3(0, sz.y * 0.78, 0), orange, box_fn, mat, 0.6, false
		)
		_box(
			grp, "HarborBayDoor_%d" % i, Vector3(6.2, 4.8, 0.2),
			wp + Vector3(0.0, 2.4, -sz.z * 0.5 - 0.08), Color(0.14, 0.16, 0.22),
			box_fn, mat, 0.0, false
		)
		# Roof skylight ribs & vent ducts for crisp industrial silhouettes
		for rx in [-1.0, 1.0]:
			_box(
				grp, "HarborRib_%d_%.0f" % [i, rx], Vector3(sz.x * 0.78, 0.85, 1.8),
				wp + Vector3(0.0, sz.y + 0.42, rx * sz.z * 0.22), steel.darkened(0.18), box_fn, mat
			)

	_box(
		grp, "HarborRoofRamp", Vector3(24.0, 0.45, 4.4),
		Vector3(43.5, 6.0, 118.0), orange, box_fn, mat, 0.15, true, Vector3(0.0, 0.0, -30.0)
	)
	var stacks: Array = [
		[Vector3(-6.0, 0.0, 102.0), orange],
		[Vector3(-6.0, 2.7, 102.0), teal],
		[Vector3(-12.5, 0.0, 102.0), steel],
		[Vector3(44.0, 0.0, 106.0), teal],
		[Vector3(44.0, 2.7, 106.0), orange],
		[Vector3(52.0, 0.0, 124.0), steel],
		[Vector3(-24.0, 0.0, 134.0), teal],
		[Vector3(-24.0, 2.7, 134.0), orange],
	]
	for si in stacks.size():
		_box(
			grp, "Container_%d" % si, Vector3(6.8, 2.6, 2.8),
			stacks[si][0] + Vector3(0, 1.3, 0), stacks[si][1], box_fn, mat
		)
	# Overhead pier inspection catwalk & floodlight lamps
	_box(
		grp, "HarborCatwalk", Vector3(28.0, 0.36, 2.2),
		Vector3(-12.0, 6.2, 102.0), steel.darkened(0.1), box_fn, mat
	)
	for lx: float in [-38.0, 4.0, 36.0, 82.0]:
		_spawn_prop(grp, LAMP_SCENE, "HarborLamp_%.0f" % lx, Vector3(lx, 0.0, 152.0))

	for bx: float in [-50.0, -30.0, -10.0, 10.0, 30.0, 55.0, 80.0, 102.0]:
		_box(
			grp, "Bollard_%.0f" % bx, Vector3(0.75, 0.9, 0.75),
			Vector3(bx, 0.45, 156.5), orange, box_fn, mat
		)

	# Moored Cargo Barge right at the concrete waterfront quay
	var barge := Node3D.new()
	barge.name = "HarborBarge"
	barge.position = Vector3(14.0, -1.6, 166.5)
	grp.add_child(barge)
	_box(
		barge, "BargeHull", Vector3(32.0, 3.0, 9.0), Vector3.ZERO,
		Color(0.20, 0.24, 0.30), box_fn, mat
	)
	_box(barge, "BargeDeck", Vector3(30.0, 0.3, 8.0), Vector3(0, 1.65, 0), orange, box_fn, mat)
	_box(barge, "BargeCargoA", Vector3(7.0, 2.8, 3.0), Vector3(-6.0, 3.2, -1.4), teal, box_fn, mat)
	_box(barge, "BargeCargoB", Vector3(7.0, 2.8, 3.0), Vector3(2.0, 3.2, 1.4), orange, box_fn, mat)
	_box(
		barge, "BargeCabin", Vector3(5.0, 4.2, 5.2), Vector3(11.0, 3.9, 0),
		Color(0.86, 0.90, 0.95), box_fn, mat
	)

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
	var crane_beam := _box(
		grp, "HarborCraneBeam", Vector3(54.0, 0.35, 0.42),
		Vector3(15.0, 26.6, 144.0), orange, box_fn, mat, 0.4
	)
	_tag_group(crane_beam, &"beam")
	var harbor_bar := _box(
		grp, "HarborSwingBar", Vector3(4.0, 0.16, 0.16),
		Vector3(15.0, 14.5, 129.0), Color(0.18, 0.92, 1.0), box_fn, mat, 1.6
	)
	_tag_group(harbor_bar, &"flow_bar")
	var harbor_echo := _box(
		grp, "HarborEchoBridge", Vector3(18.0, 0.38, 3.0),
		Vector3(46.0, 12.1, 118.0), Color(0.22, 0.96, 0.90), box_fn, mat, 0.9
	)
	_tag_group(harbor_echo, &"echo")
	_sign(grp, "INDUSTRIAL HARBOR", Vector3(0.0, 12.2, 92.5), 180.0, orange)


static func _build_district_connections(
	parent: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	var grp := Node3D.new()
	grp.name = "DistrictConnections"
	parent.add_child(grp)
	var west_echo := _box(
		grp, "WestEchoBridge", Vector3(26.0, 0.4, 3.2),
		Vector3(-40.5, 10.7, 0.0), Color(0.22, 0.96, 0.90),
		box_fn, mat, 0.9, true, Vector3(0.0, 0.0, -14.5)
	)
	_tag_group(west_echo, &"echo")
	_add_antigrav_zone(
		grp, "PlazaEchoUplift", Vector3(18.0, 6.5, 38.0), Vector3(8.5, 12.0, 8.5), 0.25
	)
