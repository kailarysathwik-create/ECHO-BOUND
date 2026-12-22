class_name IndustrialBeltDistrict
extends RefCounted
## District 02: Industrial Belt — heavy mechanical factories, processing towers,
## collared pipelines, catwalks, loading bays, bollards, cranes, and moored cargo barge.
## Preserves node name "IndustrialHarbor" and all gameplay/test node paths.

const CelLib := preload("res://materials/cel_material_library.gd")
const DISPLAY_FONT := preload("res://assets/fonts/Chillax-Bold.otf")
const LAMP_SCENE := preload("res://assets/city/street_lamp.glb")

const PIPE_SCENE := preload("res://assets/environments/industrial_belt/ind_pipeline_segment.glb")
const PALLET_SCENE := preload("res://assets/environments/industrial_belt/ind_cargo_pallet.glb")
const BOLLARD_SCENE := preload("res://assets/environments/industrial_belt/ind_bollard_cluster.glb")
const STACK_SCENE := preload("res://assets/environments/industrial_belt/ind_exhaust_stack.glb")
const CATWALK_SCENE := preload("res://assets/environments/industrial_belt/ind_catwalk_section.glb")
const CTRL_SCENE := preload("res://assets/environments/industrial_belt/ind_control_box.glb")

# Locked Helios Design Bible palette — heavy mechanical separation
const COL_GRAPHITE := Color(0.125, 0.169, 0.208)      # #202B35 trusses / frames / cranes
const COL_STEEL := Color(0.325, 0.388, 0.416)         # #53636A warehouses / heavy piping
const COL_CONCRETE := Color(0.467, 0.482, 0.482)      # #777B7B quay / pads / walls
const COL_MIST := Color(0.663, 0.718, 0.722)          # #A9B7B8 galvanized vents / collars
const COL_RUST := Color(0.545, 0.275, 0.231)          # #8B463B oxidized containers / bands
const COL_GREEN := Color(0.224, 0.290, 0.271)         # #394A45 industrial crates / doors
const COL_NEUTRAL := Color(0.780, 0.769, 0.725)       # #C7C4B9 faded stencil / deck trim
const COL_AMBER := Color(0.914, 0.643, 0.373)         # #E9A45F warning beacons / paint
const COL_CYAN := Color(0.157, 0.725, 0.910)          # #28B9E8 Echo fluctuation clue ONLY
const COL_GLASS_DARK := Color(0.15, 0.22, 0.28)


static func build(parent: Node3D, box_fn: Callable, mat: ShaderMaterial) -> void:
	var grp := Node3D.new()
	grp.name = "IndustrialHarbor"
	parent.add_child(grp)

	_build_quay_and_markings(grp, box_fn, mat)
	_build_warehouses_and_towers(grp, box_fn, mat)
	_build_street_details(grp, box_fn, mat)
	_build_pipelines_and_cranes(grp, box_fn, mat)
	_build_barge(grp, box_fn, mat)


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


static func _build_quay_and_markings(
	grp: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	# Non-overlapping concrete industrial pier deck (z = +79..+163, top = +0.04)
	_box(
		grp, "HarborPierDeck", Vector3(248.0, 1.0, 84.0),
		Vector3(54.0, -0.46, 121.0), COL_CONCRETE.darkened(0.16), box_fn, mat
	)
	# Painted loading bay aprons and drainage grate strip (top = +0.08, zero Z-fight)
	for lx: float in [-34.0, 18.0, 76.0]:
		_box(
			grp, "LoadingPad_%.0f" % lx, Vector3(12.0, 0.05, 8.0),
			Vector3(lx, 0.06, 98.5), COL_CONCRETE.lightened(0.08), box_fn, mat, 0.0, false
		)
		for sx in [-5.8, 5.8]:
			_box(
				grp, "BayLine_%.0f_%.1f" % [lx, sx], Vector3(0.35, 0.06, 7.6),
				Vector3(lx + sx, 0.07, 98.5), COL_AMBER, box_fn, mat, 0.0, false
			)
	_box(
		grp, "QuayDrainStrip", Vector3(198.0, 0.06, 0.65),
		Vector3(32.0, 0.02, 154.0), COL_GRAPHITE, box_fn, mat, 0.0, false
	)
	for bx: float in [-50.0, -30.0, -10.0, 10.0, 30.0, 55.0, 80.0, 102.0, 124.0]:
		_box(
			grp, "Bollard_%.0f" % bx, Vector3(0.75, 0.9, 0.75),
			Vector3(bx, 0.45, 156.5), COL_AMBER, box_fn, mat
		)
	_sign(grp, "INDUSTRIAL BELT", Vector3(0.0, 12.6, 91.5), 180.0, COL_AMBER)


static func _build_warehouses_and_towers(
	grp: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	var whses: Array = [
		[Vector3(-34.0, 0.0, 108.0), Vector3(26.0, 11.0, 22.0), COL_STEEL],
		[Vector3(18.0, 0.0, 118.0), Vector3(30.0, 12.0, 24.0), COL_CONCRETE.darkened(0.06)],
		[Vector3(76.0, 0.0, 112.0), Vector3(24.0, 10.0, 26.0), COL_STEEL.darkened(0.08)],
		[Vector3(106.0, 0.0, 134.0), Vector3(18.0, 9.0, 18.0), COL_CONCRETE.darkened(0.12)],
	]
	for i in whses.size():
		var wp: Vector3 = whses[i][0]
		var sz: Vector3 = whses[i][1]
		var wc: Color = whses[i][2]
		_box(grp, "HarborWhse_%d" % i, sz, wp + Vector3(0, sz.y * 0.5, 0), wc, box_fn, mat)
		_box(
			grp, "HarborStripe_%d" % i, Vector3(sz.x + 0.25, 0.65, sz.z + 0.25),
			wp + Vector3(0, sz.y * 0.78, 0), COL_RUST, box_fn, mat, 0.0, false
		)
		# Heavy framed roller doors + louver grille vents + clerestory dark glass
		_box(
			grp, "HarborDoorFrame_%d" % i, Vector3(6.8, 5.2, 0.28),
			wp + Vector3(0.0, 2.6, -sz.z * 0.5 - 0.08), COL_GRAPHITE, box_fn, mat, 0.0, false
		)
		_box(
			grp, "HarborBayDoor_%d" % i, Vector3(5.9, 4.7, 0.22),
			wp + Vector3(0.0, 2.35, -sz.z * 0.5 - 0.14), COL_MIST.darkened(0.28),
			box_fn, mat, 0.0, false
		)
		_box(
			grp, "HarborBayCanopy_%d" % i, Vector3(7.4, 0.35, 2.0),
			wp + Vector3(0.0, 5.45, -sz.z * 0.5 - 0.95), COL_GRAPHITE,
			box_fn, mat, 0.0, false
		)
		_box(
			grp, "HarborClerestory_%d" % i, Vector3(sz.x * 0.72, 1.15, 0.18),
			wp + Vector3(0.0, sz.y * 0.62, -sz.z * 0.5 - 0.08),
			COL_GLASS_DARK, box_fn, mat, 0.0, false
		)
		for rx in [-1.0, 0.0, 1.0]:
			_box(
				grp, "HarborWallRib_%d_%.0f" % [i, rx], Vector3(0.75, sz.y, 0.55),
				wp + Vector3(rx * sz.x * 0.36, sz.y * 0.5, -sz.z * 0.5 - 0.12),
				COL_GRAPHITE, box_fn, mat, 0.0, false
			)
		for rz in [-1.0, 1.0]:
			_box(
				grp, "HarborRib_%d_%.0f" % [i, rz], Vector3(sz.x * 0.78, 0.85, 1.8),
				wp + Vector3(0.0, sz.y + 0.42, rz * sz.z * 0.22),
				COL_GRAPHITE, box_fn, mat
			)
		_mount(
			grp, STACK_SCENE, "HarborExhaust_%d" % i,
			wp + Vector3(-sz.x * 0.28, sz.y, sz.z * 0.18), 0.0, Vector3(2.4, 5.4, 2.4), 0.9
		)
	# Heavy processing cooling towers flanking the east & west industrial yards
	var towers: Array = [
		[Vector3(-58.0, 0.0, 128.0), Vector3(14.0, 22.0, 16.0)],
		[Vector3(124.0, 0.0, 106.0), Vector3(14.0, 24.0, 14.0)],
	]
	for ti in towers.size():
		var tp: Vector3 = towers[ti][0]
		var tsz: Vector3 = towers[ti][1]
		_box(
			grp, "ProcessTower_%d" % ti, tsz, tp + Vector3(0, tsz.y * 0.5, 0),
			COL_STEEL, box_fn, mat
		)
		_box(
			grp, "ProcessBand_%d" % ti, Vector3(tsz.x + 0.3, 1.4, tsz.z + 0.3),
			tp + Vector3(0, tsz.y * 0.72, 0), COL_RUST, box_fn, mat, 0.0, false
		)
		_mount(
			grp, STACK_SCENE, "ProcessStack_%d" % ti,
			tp + Vector3(2.2, tsz.y, 0.0), 90.0 * float(ti), Vector3(2.4, 5.4, 2.4), 1.0
		)
		_mount(
			grp, STACK_SCENE, "ProcessStackB_%d" % ti,
			tp + Vector3(-2.4, tsz.y, 0.0), 0.0, Vector3(2.4, 5.4, 2.4), 1.0
		)


static func _build_street_details(
	grp: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	# Restrained muted rust / steel / green cargo container stacks
	var stacks: Array = [
		[Vector3(-6.0, 0.0, 102.0), COL_RUST],
		[Vector3(-6.0, 2.7, 102.0), COL_STEEL],
		[Vector3(-12.5, 0.0, 102.0), COL_GREEN],
		[Vector3(44.0, 0.0, 106.0), COL_GREEN],
		[Vector3(44.0, 2.7, 106.0), COL_RUST],
		[Vector3(52.0, 0.0, 124.0), COL_STEEL],
		[Vector3(-24.0, 0.0, 134.0), COL_GREEN],
		[Vector3(-24.0, 2.7, 134.0), COL_RUST],
		[Vector3(88.0, 0.0, 132.0), COL_STEEL],
	]
	for si in stacks.size():
		_box(
			grp, "Container_%d" % si, Vector3(6.8, 2.6, 2.8),
			stacks[si][0] + Vector3(0, 1.3, 0), stacks[si][1], box_fn, mat
		)
	# Pallets, bollards, control boxes & subtle Echo fluctuation cabinet near east yard
	for pi in [
		Vector3(-26.0, 0.0, 94.0), Vector3(11.0, 0.0, 102.0),
		Vector3(69.0, 0.0, 95.0), Vector3(96.0, 0.0, 124.0),
	]:
		_mount(grp, PALLET_SCENE, "IndPallet_%.0f" % pi.x, pi, 15.0, Vector3(1.8, 1.0, 1.3), 0.0)
	for bi in [
		Vector3(-42.0, 0.0, 94.0), Vector3(26.0, 0.0, 94.0), Vector3(84.0, 0.0, 94.0),
	]:
		_mount(grp, BOLLARD_SCENE, "IndBollards_%.0f" % bi.x, bi, 0.0, Vector3(2.5, 1.0, 0.6), 0.8)
	_mount(
		grp, CTRL_SCENE, "IndControl_West", Vector3(-48.0, 0.0, 108.0), 90.0,
		Vector3(0.8, 1.9, 1.6), 0.9
	)
	_mount(
		grp, CTRL_SCENE, "IndControl_EchoClue", Vector3(63.0, 0.0, 112.0), -90.0,
		Vector3(0.8, 1.9, 1.6), 1.4
	)
	# Quiet cyan seam on floor beside the malfunctioning industrial control cabinet (Echo hint)
	_box(
		grp, "IndEchoSeam", Vector3(2.8, 0.04, 0.35),
		Vector3(61.5, 0.025, 112.0), COL_CYAN, box_fn, mat, 0.55, false
	)
	# Fill open east/west yards with fuel silos, floodlight towers & container lanes
	for sx: float in [-54.0, 96.0, 142.0]:
		_box(
			grp, "IndSilo_%.0f" % sx, Vector3(6.2, 13.5, 6.2),
			Vector3(sx, 6.75, 96.0), COL_MIST.darkened(0.14), box_fn, mat
		)
		_box(
			grp, "IndSiloBand_%.0f" % sx, Vector3(6.5, 1.2, 6.5),
			Vector3(sx, 10.2, 96.0), COL_RUST, box_fn, mat, 0.0, false
		)
		_box(
			grp, "IndSiloBeacon_%.0f" % sx, Vector3(0.8, 0.5, 0.8),
			Vector3(sx, 13.75, 96.0), COL_AMBER, box_fn, mat, 0.95, false
		)
	for fx: float in [-36.0, 62.0, 128.0]:
		_box(
			grp, "IndFloodPole_%.0f" % fx, Vector3(0.55, 14.0, 0.55),
			Vector3(fx, 7.0, 140.0), COL_GRAPHITE, box_fn, mat
		)
		_box(
			grp, "IndFloodHead_%.0f" % fx, Vector3(2.8, 0.7, 0.8),
			Vector3(fx, 14.1, 140.0), COL_AMBER, box_fn, mat, 0.95, false
		)
	for cx: float in [132.0, 152.0]:
		_box(
			grp, "IndYardContA_%.0f" % cx, Vector3(7.0, 2.8, 3.0),
			Vector3(cx, 1.4, 122.0), COL_RUST if cx < 140.0 else COL_STEEL, box_fn, mat
		)
		_box(
			grp, "IndYardContB_%.0f" % cx, Vector3(7.0, 2.8, 3.0),
			Vector3(cx, 4.2, 122.0), COL_GREEN, box_fn, mat
		)
	for lx: float in [-38.0, 4.0, 36.0, 82.0, 116.0]:
		_mount(grp, LAMP_SCENE, "HarborLamp_%.0f" % lx, Vector3(lx, 0.0, 152.0), 0.0, Vector3.ZERO, 1.1)


static func _build_pipelines_and_cranes(
	grp: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	# Grounded warehouse ramp with entry pad, support piers & side safety rails
	_box(
		grp, "HarborRampEntry", Vector3(4.6, 0.16, 4.8),
		Vector3(54.8, 0.12, 118.0), COL_CONCRETE, box_fn, mat
	)
	_box(
		grp, "HarborRoofRamp", Vector3(24.0, 0.45, 4.4),
		Vector3(43.5, 6.0, 118.0), COL_RUST, box_fn, mat, 0.0, true, Vector3(0.0, 0.0, -30.0)
	)
	for side_z in [-2.12, 2.12]:
		_box(
			grp, "HarborRampRail_%.2f" % side_z, Vector3(24.0, 0.9, 0.14),
			Vector3(43.5, 6.55, 118.0 + side_z), COL_GRAPHITE,
			box_fn, mat, 0.0, false, Vector3(0.0, 0.0, -30.0)
		)
	for hp: Array in [[48.5, 2.85], [43.5, 5.75], [38.0, 8.95]]:
		_box(
			grp, "HarborRampPier_%.1f" % hp[0], Vector3(0.65, float(hp[1]), 4.2),
			Vector3(float(hp[0]), float(hp[1]) * 0.5, 118.0), COL_GRAPHITE, box_fn, mat
		)
	# Large collared horizontal pipelines running between processing zones (distinctive silhouette)
	for px: float in [-49.0, -43.0, 56.0, 62.0]:
		_mount(
			grp, PIPE_SCENE, "IndPipeRun_%.0f" % px,
			Vector3(px, 0.0, 122.0), 0.0, Vector3(6.2, 1.9, 1.4), 0.0
		)
	# Overhead pipeline linking HarborWhse_0 and HarborWhse_1 at height y = 6.2
	for px: float in [-18.0, -12.0, -6.0]:
		_mount(
			grp, PIPE_SCENE, "IndHighPipe_%.0f" % px,
			Vector3(px, 5.2, 114.0), 0.0, Vector3(6.2, 1.8, 1.4), 0.0
		)
	# Elevated steel inspection catwalk modules (preserves HarborCatwalk name)
	var cw_root := Node3D.new()
	cw_root.name = "HarborCatwalk"
	cw_root.position = Vector3(-12.0, 6.2, 102.0)
	grp.add_child(cw_root)
	for cx: float in [-9.6, -4.8, 0.0, 4.8, 9.6]:
		_mount(
			cw_root, CATWALK_SCENE, "CatMod_%.1f" % cx,
			Vector3(cx, 0.0, 0.0), 0.0, Vector3(4.8, 0.25, 1.95), 0.0
		)
	# Grounded dark-graphite support legs under HarborCatwalk so it never floats
	for lx: float in [-20.0, -14.0, -6.0, -0.5]:
		_box(
			grp, "CatwalkLeg_%.1f" % lx, Vector3(0.55, 6.2, 0.55),
			Vector3(lx, 3.1, 102.0), COL_GRAPHITE, box_fn, mat
		)
	# Heavy harbor gantry cranes (muted steel-blue/graphite legs + cross-braces + amber booms)
	for cx: float in [-18.0, 48.0]:
		_box(
			grp, "CraneLegL_%.0f" % cx, Vector3(1.6, 26.0, 1.6),
			Vector3(cx - 5.0, 13.0, 144.0), COL_GRAPHITE, box_fn, mat
		)
		_box(
			grp, "CraneLegR_%.0f" % cx, Vector3(1.6, 26.0, 1.6),
			Vector3(cx + 5.0, 13.0, 144.0), COL_GRAPHITE, box_fn, mat
		)
		for cy: float in [8.5, 16.5]:
			_box(
				grp, "CraneBrace_%.0f_%.1f" % [cx, cy], Vector3(10.0, 0.75, 0.75),
				Vector3(cx, cy, 144.0), COL_STEEL, box_fn, mat, 0.0, false
			)
		_box(
			grp, "CraneBoom_%.0f" % cx, Vector3(14.0, 2.0, 22.0),
			Vector3(cx, 25.5, 148.0), COL_AMBER.darkened(0.18), box_fn, mat
		)
		_box(
			grp, "CraneCab_%.0f" % cx, Vector3(2.8, 2.4, 3.0),
			Vector3(cx + 2.2, 23.4, 144.0), COL_RUST, box_fn, mat
		)
	var crane_beam := _box(
		grp, "HarborCraneBeam", Vector3(54.0, 0.35, 0.42),
		Vector3(15.0, 26.6, 144.0), COL_AMBER, box_fn, mat, 0.22
	)
	_tag_group(crane_beam, &"beam")
	var harbor_bar := _box(
		grp, "HarborSwingBar", Vector3(4.0, 0.16, 0.16),
		Vector3(15.0, 14.5, 129.0), COL_CYAN, box_fn, mat, 1.35
	)
	_tag_group(harbor_bar, &"flow_bar")
	var harbor_echo := _box(
		grp, "HarborEchoBridge", Vector3(18.0, 0.38, 3.0),
		Vector3(46.0, 12.1, 118.0), COL_CYAN, box_fn, mat, 0.85
	)
	_tag_group(harbor_echo, &"echo")


static func _build_barge(grp: Node3D, box_fn: Callable, mat: ShaderMaterial) -> void:
	var barge := Node3D.new()
	barge.name = "HarborBarge"
	barge.position = Vector3(14.0, -1.6, 166.5)
	grp.add_child(barge)
	_box(barge, "BargeHull", Vector3(32.0, 3.0, 9.0), Vector3.ZERO, COL_GRAPHITE, box_fn, mat)
	_box(barge, "BargeDeck", Vector3(30.0, 0.3, 8.0), Vector3(0, 1.65, 0), COL_RUST, box_fn, mat)
	_box(
		barge, "BargeCargoA", Vector3(7.0, 2.8, 3.0), Vector3(-6.0, 3.2, -1.4),
		COL_STEEL, box_fn, mat
	)
	_box(barge, "BargeCargoB", Vector3(7.0, 2.8, 3.0), Vector3(2.0, 3.2, 1.4), COL_GREEN, box_fn, mat)
	_box(barge, "BargeCabin", Vector3(5.0, 4.2, 5.2), Vector3(11.0, 3.9, 0), COL_NEUTRAL, box_fn, mat)
	_box(
		barge, "BargeBridgeWin", Vector3(0.18, 1.1, 3.8),
		Vector3(8.48, 4.6, 0.0), COL_GLASS_DARK, box_fn, mat, 0.0, false
	)
