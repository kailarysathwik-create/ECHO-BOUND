class_name EchoFringeDistrict
extends RefCounted
## District 04: Echo Fringe — restricted, weathered north research quarter featuring:
## Outer Fringe checkpoint & cracked barriers, Sector-07 Research Complex centerpiece,
## a nearly-pristine contrasting annex, and Deep Fringe Echo containment monoliths.

const CelLib := preload("res://materials/cel_material_library.gd")
const DISPLAY_FONT := preload("res://assets/fonts/Chillax-Bold.otf")
const SEDAN_SCENE := preload("res://assets/vehicles/cyber_sedan.glb")
const LAMP_SCENE := preload("res://assets/city/street_lamp.glb")

const BARRIER_SCENE := preload("res://assets/environments/echo_fringe/fringe_barrier.glb")
const MONOLITH_SCENE := preload("res://assets/environments/echo_fringe/fringe_echo_monolith.glb")
const TERMINAL_SCENE := preload("res://assets/environments/echo_fringe/fringe_dead_terminal.glb")
const PLANTER_SCENE := preload(
	"res://assets/environments/echo_fringe/fringe_overgrowth_planter.glb"
)

# Locked Helios palette — weathered concrete & sparse overgrowth; Echo cyan strictly rare
const COL_GRAPHITE := Color(0.125, 0.169, 0.208)      # #202B35 frames / dead gear
const COL_STEEL := Color(0.325, 0.388, 0.416)         # #53636A research cladding
const COL_CONCRETE := Color(0.467, 0.482, 0.482)      # #777B7B worn slabs & complex
const COL_MIST := Color(0.663, 0.718, 0.722)          # #A9B7B8 pristine annex contrast
const COL_RUST := Color(0.545, 0.275, 0.231)          # #8B463B rusted seams / fallen sign
const COL_GREEN := Color(0.224, 0.290, 0.271)         # #394A45 sparse joint overgrowth
const COL_CYAN := Color(0.157, 0.725, 0.910)          # #28B9E8 rare Echo anomalies
const COL_GLASS_DARK := Color(0.11, 0.15, 0.19)       # Darkened inactive windows


static func build(parent: Node3D, box_fn: Callable, mat: ShaderMaterial) -> void:
	var grp := Node3D.new()
	grp.name = "EchoFringe"
	parent.add_child(grp)

	_build_outer_checkpoint(grp, box_fn, mat)
	_build_research_complex(grp, box_fn, mat)
	_build_deep_fringe_monoliths(grp, box_fn, mat)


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


static func _mount(
	parent: Node3D,
	scene: PackedScene,
	n: String,
	pos: Vector3,
	rot_y: float = 0.0,
	col_sz: Vector3 = Vector3.ZERO,
	emissive: float = 0.0,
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
	lbl.outline_modulate = Color(0.05, 0.07, 0.10)
	lbl.outline_size = 12
	parent.add_child(lbl)


static func _build_outer_checkpoint(
	grp: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	# Non-overlapping cracked concrete deck (z = -227..-134, top = +0.04)
	_box(
		grp, "FringeGroundDeck", Vector3(286.0, 0.24, 93.0),
		Vector3(38.0, -0.08, -180.5), COL_CONCRETE.darkened(0.20), box_fn, mat
	)
	# Restricted access lane patches (top = +0.075, zero Z-fight!)
	for zi in [-144.0, -164.0, -184.0]:
		_box(
			grp, "FringeRoadPatch_%.0f" % zi, Vector3(16.0, 0.05, 14.0),
			Vector3(-18.0, 0.05, zi), COL_GRAPHITE.lightened(0.08), box_fn, mat, 0.0, false
		)
	# Deactivated security checkpoint archway guarding the entrance road (z = -134)
	_box(
		grp, "FringeGateL", Vector3(2.2, 8.6, 2.2),
		Vector3(-27.0, 4.3, -134.0), COL_GRAPHITE, box_fn, mat
	)
	_box(
		grp, "FringeGateR", Vector3(2.2, 8.6, 2.2),
		Vector3(-9.0, 4.3, -134.0), COL_GRAPHITE, box_fn, mat
	)
	_box(
		grp, "FringeGateBeam", Vector3(20.6, 1.8, 2.6),
		Vector3(-18.0, 8.8, -134.0), COL_RUST, box_fn, mat
	)
	_box(
		grp, "FringeGateCap", Vector3(21.4, 0.52, 3.0),
		Vector3(-18.0, 9.85, -134.0), COL_GRAPHITE, box_fn, mat, 0.0, false
	)
	for gx in [-23.0, -18.0, -13.0]:
		_box(
			grp, "FringeGateRib_%.0f" % gx, Vector3(0.55, 1.95, 2.85),
			Vector3(gx, 8.8, -134.0), COL_GRAPHITE, box_fn, mat, 0.0, false
		)
	# Sparse urban moss strips creeping along the cracked entrance lane
	for mz: float in [-139.0, -152.0, -166.0]:
		_box(
			grp, "FringeMoss_%.0f" % mz, Vector3(2.4, 0.06, 0.9),
			Vector3(-10.8, 0.04, mz), COL_GREEN, box_fn, mat, 0.0, false
		)
	_sign(grp, "ECHO FRINGE  —  RESTRICTED", Vector3(-18.0, 10.6, -132.4), 0.0, COL_MIST)
	# Tilted concrete barriers, overgrowth planters, dead streetlamps, abandoned service car
	for bp: Array in [
		[Vector3(-22.5, 0.0, -138.0), 14.0],
		[Vector3(-12.8, 0.0, -141.0), -22.0],
		[Vector3(-34.0, 0.0, -146.0), 8.0],
		[Vector3(2.0, 0.0, -148.0), -6.0],
	]:
		_mount(
			grp, BARRIER_SCENE, "FringeBarrier_%.0f" % bp[0].x,
			bp[0], float(bp[1]), Vector3(3.1, 1.0, 0.7), 0.0
		)
	for pp: Vector3 in [
		Vector3(-32.0, 0.0, -158.0), Vector3(-6.0, 0.0, -154.0),
		Vector3(-42.0, 0.0, -182.0), Vector3(14.0, 0.0, -172.0),
	]:
		_mount(
			grp, PLANTER_SCENE, "FringeOvergrowth_%.0f" % pp.x,
			pp, 20.0, Vector3(2.3, 0.9, 1.3), 0.0
		)
	# Inactive dark streetlamps (emissive = 0.0 — power is mostly cut in the Fringe)
	for lx: float in [-28.0, -8.0]:
		_mount(grp, LAMP_SCENE, "DeadLamp_%.0f" % lx, Vector3(lx, 0.0, -146.0), 0.0, Vector3.ZERO, 0.0)
	var abandoned := _mount(
		grp, SEDAN_SCENE, "FringeAbandonedCar", Vector3(-24.0, 0.02, -152.0),
		28.0, Vector3(2.0, 1.4, 4.2), 0.0
	)
	if abandoned:
		CelLib.apply_sculta_cel(abandoned, COL_STEEL.darkened(0.25), 0.0)
	# Fallen skewed rusted sign slab on the cracked plaza
	_box(
		grp, "FringeFallenSign", Vector3(4.2, 1.4, 0.28),
		Vector3(-8.5, 0.55, -150.0), COL_RUST, box_fn, mat, 0.0, true, Vector3(18.0, -28.0, 14.0)
	)


static func _build_research_complex(
	grp: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	# Primary Research Complex: twin reinforced brutalist wings + central glass atrium
	for side_s in [-1.0, 1.0]:
		var wx: float = -18.0 + side_s * 22.0
		_box(
			grp, "FringeLabWing_%.0f" % side_s, Vector3(20.0, 11.5, 22.0),
			Vector3(wx, 5.75, -176.0), COL_CONCRETE.darkened(0.10), box_fn, mat
		)
		# Darkened observation windows & vertical steel buttresses on front AND rear/side walls
		_box(
			grp, "FringeLabWin_%.0f" % side_s, Vector3(15.0, 2.8, 0.22),
			Vector3(wx, 7.6, -164.9), COL_GLASS_DARK, box_fn, mat, 0.0, false
		)
		_box(
			grp, "FringeLabBackWin_%.0f" % side_s, Vector3(14.0, 2.4, 0.22),
			Vector3(wx, 7.6, -187.1), COL_GLASS_DARK, box_fn, mat, 0.0, false
		)
		_box(
			grp, "FringeLabVent_%.0f" % side_s, Vector3(4.2, 1.6, 3.2),
			Vector3(wx - side_s * 3.0, 12.3, -176.0), COL_GRAPHITE, box_fn, mat
		)
		for rx in [-7.5, 0.0, 7.5]:
			_box(
				grp, "FringeLabRib_%.0f_%.1f" % [side_s, rx], Vector3(1.2, 11.8, 1.2),
				Vector3(wx + rx, 5.9, -164.6), COL_GRAPHITE, box_fn, mat, 0.0, false
			)
			_box(
				grp, "FringeLabBackRib_%.0f_%.1f" % [side_s, rx], Vector3(1.2, 11.8, 1.2),
				Vector3(wx + rx, 5.9, -187.4), COL_GRAPHITE, box_fn, mat, 0.0, false
			)
	# Elevated reinforced skybridge linking both research wings overhead
	_box(
		grp, "FringeComplexBridge", Vector3(24.0, 2.6, 5.8),
		Vector3(-18.0, 10.6, -176.0), COL_STEEL, box_fn, mat
	)
	_box(
		grp, "FringeBridgeBand", Vector3(22.0, 0.45, 6.0),
		Vector3(-18.0, 10.6, -176.0), COL_CYAN, box_fn, mat, 0.42, false
	)
	# Grounded ramp with entry pad, support piers & side rails onto West Research Wing
	_box(
		grp, "FringeRampEntry", Vector3(4.8, 0.16, 4.4),
		Vector3(-42.0, 0.12, -146.8), COL_CONCRETE.darkened(0.14), box_fn, mat
	)
	_box(
		grp, "FringeRoofRamp", Vector3(4.2, 0.45, 21.0),
		Vector3(-42.0, 5.75, -157.0), COL_STEEL, box_fn, mat, 0.0, true, Vector3(31.0, 0.0, 0.0)
	)
	for side_x in [-2.02, 2.02]:
		_box(
			grp, "FringeRampRail_%.2f" % side_x, Vector3(0.14, 0.9, 21.0),
			Vector3(-42.0 + side_x, 6.28, -157.0), COL_GRAPHITE,
			box_fn, mat, 0.0, false, Vector3(31.0, 0.0, 0.0)
		)
	for fp: Array in [[-152.5, 2.85], [-157.5, 5.75], [-162.5, 8.75]]:
		_box(
			grp, "FringeRampPier_%.1f" % fp[0], Vector3(3.8, float(fp[1]), 0.6),
			Vector3(-42.0, float(fp[1]) * 0.5, float(fp[0])), COL_GRAPHITE, box_fn, mat
		)
	# Nearly-pristine contrasting white/mist annex sitting eerily undamaged to the east
	_box(
		grp, "FringePristineAnnex", Vector3(22.0, 14.0, 18.0),
		Vector3(38.0, 7.0, -178.0), COL_MIST, box_fn, mat
	)
	_box(
		grp, "FringePristineTrim", Vector3(22.4, 0.45, 18.4),
		Vector3(38.0, 13.6, -178.0), COL_GRAPHITE, box_fn, mat, 0.0, false
	)
	_box(
		grp, "FringePristineGlass", Vector3(14.0, 8.2, 0.22),
		Vector3(38.0, 6.8, -168.9), COL_GLASS_DARK, box_fn, mat, 0.0, false
	)
	_box(
		grp, "FringePristineBackGlass", Vector3(14.0, 6.0, 0.22),
		Vector3(38.0, 7.2, -187.1), COL_GLASS_DARK, box_fn, mat, 0.0, false
	)
	_box(
		grp, "FringePristineSideGlass", Vector3(0.22, 6.0, 12.0),
		Vector3(26.9, 7.2, -178.0), COL_GLASS_DARK, box_fn, mat, 0.0, false
	)
	# Disconnected old research access terminals flanking the atrium courtyard
	_mount(
		grp, TERMINAL_SCENE, "FringeTermA", Vector3(-25.5, 0.0, -162.0), 12.0,
		Vector3(1.1, 1.5, 0.7), 0.75
	)
	_mount(
		grp, TERMINAL_SCENE, "FringeTermB", Vector3(-10.5, 0.0, -163.5), -18.0,
		Vector3(1.1, 1.5, 0.7), 0.65
	)
	# Quiet cyan reflection strips where no overhead fixture exists (Echo clue)
	_box(
		grp, "FringeEchoRefl_A", Vector3(6.5, 0.04, 0.28),
		Vector3(-18.0, 0.025, -170.0), COL_CYAN, box_fn, mat, 0.48, false
	)


static func _build_deep_fringe_monoliths(
	grp: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	# Deep Fringe containment triad surrounding a subtle harmonic Echo anomaly field
	var pts: Array[Vector3] = [
		Vector3(-18.0, 0.0, -210.0),
		Vector3(-34.0, 0.0, -200.0),
		Vector3(-2.0, 0.0, -200.0),
	]
	for i in pts.size():
		_mount(
			grp, MONOLITH_SCENE, "EchoMonolith_%d" % i,
			pts[i], float(i) * 35.0, Vector3(2.6, 5.8, 2.6), 1.05
		)
	# Fill empty east & west Fringe yards with abandoned bunkers, broken pylons & rubble slabs
	for bx: float in [-84.0, -56.0, 74.0, 108.0, 146.0]:
		var bz: float = -194.0 if bx < 0.0 else -168.0
		_box(
			grp, "FringeBunker_%.0f" % bx, Vector3(14.0, 6.2, 12.0),
			Vector3(bx, 3.1, bz), COL_CONCRETE.darkened(0.16), box_fn, mat
		)
		_box(
			grp, "FringeBunkerCap_%.0f" % bx, Vector3(14.6, 0.5, 12.6),
			Vector3(bx, 6.3, bz), COL_GRAPHITE, box_fn, mat, 0.0, false
		)
		_mount(
			grp, PLANTER_SCENE, "FringeBunkMoss_%.0f" % bx,
			Vector3(bx + 8.0, 0.04, bz + 4.0), 30.0, Vector3(2.3, 0.9, 1.3), 0.0
		)
	for px: float in [-58.0, 20.0, 88.0, 124.0]:
		_box(
			grp, "FringePylon_%.0f" % px, Vector3(0.9, 9.5, 0.9),
			Vector3(px, 4.75, -206.0), COL_GRAPHITE, box_fn, mat, 0.0, true,
			Vector3(6.0, 0.0, -10.0 if px < 0.0 else 8.0)
		)
		_box(
			grp, "FringePylonSeam_%.0f" % px, Vector3(0.32, 3.2, 1.0),
			Vector3(px, 6.8, -206.0), COL_CYAN, box_fn, mat, 0.55, false,
			Vector3(6.0, 0.0, -10.0 if px < 0.0 else 8.0)
		)
	_box(
		grp, "FringeCorePad", Vector3(14.0, 0.22, 14.0),
		Vector3(-18.0, 0.14, -202.0), COL_GRAPHITE, box_fn, mat
	)
	_box(
		grp, "FringeCoreSeam", Vector3(6.2, 0.06, 0.35),
		Vector3(-18.0, 0.28, -202.0), COL_CYAN, box_fn, mat, 0.72, false
	)
	var area := Area3D.new()
	area.name = "FringeAnomalyField"
	area.position = Vector3(-18.0, 5.5, -202.0)
	area.add_to_group(&"antigrav")
	area.set_meta("g", 0.32)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(12.0, 10.0, 12.0)
	cs.shape = bs
	area.add_child(cs)
	var vis := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(12.0, 10.0, 12.0)
	var vm := StandardMaterial3D.new()
	vm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vm.albedo_color = Color(0.16, 0.72, 0.91, 0.05)
	bm.material = vm
	vis.mesh = bm
	vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	area.add_child(vis)
	grp.add_child(area)
