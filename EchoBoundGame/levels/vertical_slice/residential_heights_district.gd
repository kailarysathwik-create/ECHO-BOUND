class_name ResidentialHeightsDistrict
extends RefCounted
## District 01: Residential Heights — lived-in human-centred urban environment.
## Built from the locked Helios Design Bible palette with strict cel-shading material
## separation (concrete, graphite, steel blue, warm neutral, muted green, rust red;
## cyan & amber emission strictly reserved for screens, signs, and selected lit windows).

const CelLib := preload("res://materials/cel_material_library.gd")
const DISPLAY_FONT := preload("res://assets/fonts/Chillax-Bold.otf")

const TURBINE_SCENE := preload("res://assets/city/rooftop_turbine.glb")
const LAMP_SCENE := preload("res://assets/city/street_lamp.glb")
const KIOSK_SCENE := preload("res://assets/city/cyber_kiosk.glb")
const SEDAN_SCENE := preload("res://assets/vehicles/cyber_sedan.glb")
const SCIFI_CRATE_SCENE := preload("res://assets/props/scifi_crate/SciFiCrate.tscn")

const LOCKER_SCENE := preload(
	"res://assets/environments/residential_heights/res_delivery_locker.glb"
)
const AC_SCENE := preload("res://assets/environments/residential_heights/res_ac_cluster.glb")
const TANK_SCENE := preload("res://assets/environments/residential_heights/res_water_tank.glb")
const SOLAR_SCENE := preload("res://assets/environments/residential_heights/res_solar_array.glb")
const CAB_SCENE := preload("res://assets/environments/residential_heights/res_utility_cabinet.glb")
const BENCH_SCENE := preload("res://assets/environments/residential_heights/res_planter_bench.glb")

# Locked Design Bible Palette
const COL_GRAPHITE := Color(0.125, 0.169, 0.208)      # #202B35 structural metal / frames
const COL_STEEL := Color(0.325, 0.388, 0.416)         # #53636A ducts / Family D facade
const COL_CYAN := Color(0.157, 0.725, 0.910)          # #28B9E8 tech accents ONLY
const COL_AMBER := Color(0.914, 0.643, 0.373)         # #E9A45F lit windows / warm lights ONLY
const COL_CONCRETE := Color(0.467, 0.482, 0.482)      # #777B7B slabs / pavement / bases
const COL_MIST := Color(0.663, 0.718, 0.722)          # #A9B7B8 light concrete / vents / paint
const COL_GREEN := Color(0.224, 0.290, 0.271)         # #394A45 Family B panels / hedges
const COL_NEUTRAL := Color(0.780, 0.769, 0.725)       # #C7C4B9 Family A facade / laundry
const COL_RUST := Color(0.545, 0.275, 0.231)          # #8B463B Family C accent panels / awnings
const COL_GLASS_DARK := Color(0.165, 0.231, 0.278)    # Unlit reflective window panes


static func build(parent: Node3D, box_fn: Callable, mat: ShaderMaterial) -> void:
	var grp := Node3D.new()
	grp.name = "ResidentialHeights"
	parent.add_child(grp)

	_build_ground_and_drainage(grp, box_fn, mat)
	_build_front_apartments(grp, box_fn, mat)
	_build_courtyard_apartments(grp, box_fn, mat)
	_build_street_details(grp, box_fn, mat)
	_build_parkour_network(grp, box_fn, mat)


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


static func _mount_prop(
	parent: Node3D,
	scene: PackedScene,
	n: String,
	pos: Vector3,
	rot_y: float = 0.0,
	col_sz: Vector3 = Vector3.ZERO,
	emissive: float = 1.15,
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


static func _build_ground_and_drainage(
	grp: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	# Non-overlapping decks: top = +0.04 across [-104.5..-60.5, -134..+58]
	_box(
		grp, "ResDistrictDeck", Vector3(44.0, 0.24, 152.0),
		Vector3(-82.5, -0.08, -18.0), COL_CONCRETE.darkened(0.08), box_fn, mat
	)
	_box(
		grp, "ResNorthApron", Vector3(44.0, 0.24, 40.0),
		Vector3(-82.5, -0.08, -114.0), COL_CONCRETE.darkened(0.14), box_fn, mat
	)
	# Slightly lighter raised front promenade sidewalk slabs (top = +0.10, zero Z-fight)
	for si in range(9):
		var zc: float = -82.0 + float(si) * 16.0
		var slab_col: Color = COL_CONCRETE if si % 2 == 0 else COL_CONCRETE.lightened(0.08)
		_box(
			grp, "ResSidewalk_%d" % si, Vector3(4.2, 0.12, 15.6),
			Vector3(-62.2, 0.04, zc), slab_col, box_fn, mat
		)
	# Curb edge & recessed drainage channel along the west road border (x = -60.0)
	_box(
		grp, "ResCurb", Vector3(0.32, 0.16, 150.0),
		Vector3(-60.15, 0.06, -18.0), COL_MIST.darkened(0.18), box_fn, mat
	)
	_box(
		grp, "ResDrainChannel", Vector3(0.45, 0.06, 150.0),
		Vector3(-59.75, 0.01, -18.0), COL_GRAPHITE, box_fn, mat, 0.0, false
	)
	# Raised pedestrian crosswalks joining Central Core west avenue to Residential promenade
	for cz: float in [-34.0, -6.0, 22.0]:
		for s in range(-2, 3):
			_box(
				grp, "ResCW_%.0f_%d" % [cz, s], Vector3(13.0, 0.06, 0.65),
				Vector3(-51.5, 0.03, cz + float(s) * 1.4), COL_MIST, box_fn, mat, 0.0, false
			)


static func _build_front_apartments(
	grp: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	# 4 building families along the promenade (east facade strictly at x = -64.0..65.0)
	var specs: Array = [
		[0, Vector3(-71.0, 0.0, 12.0), Vector3(14.0, 14.0, 16.0), COL_NEUTRAL, COL_RUST],
		[1, Vector3(-71.0, 0.0, -18.0), Vector3(14.0, 18.0, 14.0), COL_GREEN, COL_STEEL],
		[2, Vector3(-70.0, 0.0, -44.0), Vector3(14.0, 12.0, 14.0), COL_CONCRETE, COL_RUST],
		[3, Vector3(-72.0, 0.0, 38.0), Vector3(14.0, 20.0, 16.0), COL_STEEL, COL_GREEN],
		[0, Vector3(-71.0, 0.0, -72.0), Vector3(14.0, 15.0, 16.0), COL_NEUTRAL, COL_RUST],
	]
	for i in specs.size():
		var fam: int = specs[i][0]
		var bp: Vector3 = specs[i][1]
		var sz: Vector3 = specs[i][2]
		_build_apartment(grp, "Res", i, specs[i], box_fn, mat)
		_furnish_rooftop(grp, i, fam, bp, sz, box_fn, mat)


static func _build_courtyard_apartments(
	grp: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	# Taller rear skyline row creating depth & alley corridor at x = -80..-85
	var rear: Array = [
		[3, Vector3(-93.0, 0.0, -6.0), Vector3(14.0, 28.0, 18.0), COL_STEEL, COL_RUST],
		[2, Vector3(-93.0, 0.0, -40.0), Vector3(14.0, 21.0, 18.0), COL_CONCRETE, COL_RUST],
		[1, Vector3(-93.0, 0.0, 26.0), Vector3(14.0, 24.0, 18.0), COL_GREEN, COL_NEUTRAL],
		[0, Vector3(-93.0, 0.0, -74.0), Vector3(14.0, 19.0, 16.0), COL_NEUTRAL, COL_GREEN],
	]
	for i in rear.size():
		var fam: int = rear[i][0]
		var bp: Vector3 = rear[i][1]
		var sz: Vector3 = rear[i][2]
		_build_apartment(grp, "ResRear", i, rear[i], box_fn, mat)
		_furnish_rooftop(grp, 10 + i, fam, bp, sz, box_fn, mat)


static func _build_apartment(
	grp: Node3D,
	pfx: String,
	idx: int,
	spec: Array,
	box_fn: Callable,
	mat: ShaderMaterial,
) -> void:
	var fam: int = spec[0]
	var bp: Vector3 = spec[1]
	var sz: Vector3 = spec[2]
	var wall_c: Color = spec[3]
	var accent_c: Color = spec[4]
	var face_dir: float = 1.0
	_box(grp, "%sBlock_%d" % [pfx, idx], sz, bp + Vector3(0, sz.y * 0.5, 0), wall_c, box_fn, mat)
	# Exposed dark-graphite structural corner columns
	for sx in [-1.0, 1.0]:
		for sz_s in [-1.0, 1.0]:
			_box(
				grp, "%sCol_%d_%.0f_%.0f" % [pfx, idx, sx, sz_s],
				Vector3(0.75, sz.y, 0.75),
				bp + Vector3(sx * (sz.x * 0.5 - 0.15), sz.y * 0.5, sz_s * (sz.z * 0.5 - 0.15)),
				COL_GRAPHITE, box_fn, mat, 0.0, false
			)
	# Perimeter low concrete parapet walls framing the rooftop slab (no glowing roof trims!)
	for side_z in [-1.0, 1.0]:
		_box(
			grp, "%sParapetZ_%d_%.0f" % [pfx, idx, side_z],
			Vector3(sz.x + 0.4, 0.85, 0.45),
			bp + Vector3(0.0, sz.y + 0.42, side_z * (sz.z * 0.5)),
			COL_GRAPHITE, box_fn, mat, 0.0, true
		)
	# Stepped rooftop penthouse & mechanical access hatch
	_box(
		grp, "%sPenthouse_%d" % [pfx, idx],
		Vector3(sz.x * 0.46, 2.4, sz.z * 0.40),
		bp + Vector3(-1.4 * face_dir, sz.y + 1.2, -1.6),
		COL_CONCRETE.darkened(0.14), box_fn, mat
	)
	# Distinct silhouette attachment per family
	if fam == 1:
		# Offset cantilever upper box (Family B) with support struts & horizontal window band
		var cant_pos := bp + Vector3(face_dir * (sz.x * 0.5 + 0.55), sz.y * 0.72, sz.z * 0.16)
		_box(
			grp, "%sCantilever_%d" % [pfx, idx],
			Vector3(1.4, sz.y * 0.36, sz.z * 0.54), cant_pos, accent_c, box_fn, mat
		)
		_box(
			grp, "%sCantWin_%d" % [pfx, idx],
			Vector3(0.16, 1.15, sz.z * 0.44),
			cant_pos + Vector3(face_dir * 0.68, 0.3, 0.0),
			COL_GLASS_DARK, box_fn, mat, 0.0, false
		)
		for sz_s in [-1.0, 1.0]:
			_box(
				grp, "%sCantStrut_%d_%.0f" % [pfx, idx, sz_s],
				Vector3(1.0, 0.28, 0.28),
				cant_pos + Vector3(-face_dir * 0.15, -sz.y * 0.18 - 0.14, sz_s * sz.z * 0.18),
				COL_GRAPHITE, box_fn, mat, 0.0, false
			)
	elif fam == 2:
		# Rust ceramic mid-band panels (Family C)
		_box(
			grp, "%sPanelBand_%d" % [pfx, idx],
			Vector3(sz.x + 0.28, 2.2, sz.z + 0.28),
			bp + Vector3(0.0, sz.y * 0.45, 0.0),
			accent_c, box_fn, mat, 0.0, false
		)
	elif fam == 3:
		# Steel vertical external staircore fin (Family D)
		_box(
			grp, "%sStairFin_%d" % [pfx, idx],
			Vector3(0.9, sz.y * 0.92, 2.4),
			bp + Vector3(face_dir * (sz.x * 0.5 + 0.35), sz.y * 0.46, -sz.z * 0.34),
			COL_GRAPHITE, box_fn, mat, 0.0, false
		)
	# Ground storefront awning (kept un-lit fabric color; crisp dark edge trim)
	_box(
		grp, "%sAwning_%d" % [pfx, idx],
		Vector3(2.3, 0.24, sz.z * 0.62),
		bp + Vector3(face_dir * (sz.x * 0.5 + 1.05), 3.6, 0.0),
		accent_c, box_fn, mat, 0.0, false, Vector3(0.0, 0.0, -8.0 * face_dir)
	)
	_box(
		grp, "%sShopSign_%d" % [pfx, idx],
		Vector3(0.18, 0.52, sz.z * 0.36),
		bp + Vector3(face_dir * (sz.x * 0.5 + 0.22), 4.35, 0.0),
		COL_AMBER if idx % 2 == 0 else COL_CYAN, box_fn, mat, 0.34, false
	)
	# Varied lit amber vs unlit cool-glass windows + projecting concrete balconies with railings
	var floors: int = maxi(2, int(sz.y / 3.5))
	for fl in range(1, floors):
		var wy: float = float(fl) * 3.35
		for slot in [-1, 0, 1]:
			var wz: float = float(slot) * (sz.z * 0.27)
			var lit: bool = ((idx * 7 + fl * 3 + slot) % 3) == 0
			var w_col: Color = COL_AMBER if lit else COL_GLASS_DARK
			var w_emit: float = 0.32 if lit else 0.0
			_box(
				grp, "%sWin_%d_%d_%d" % [pfx, idx, fl, slot],
				Vector3(0.16, 1.35, sz.z * 0.19),
				bp + Vector3(face_dir * (sz.x * 0.5 + 0.08), wy, wz),
				w_col, box_fn, mat, w_emit, false
			)
		# Dark graphite window sill/frame bar anchoring the floor rhythm
		_box(
			grp, "%sSill_%d_%d" % [pfx, idx, fl],
			Vector3(0.24, 0.14, sz.z * 0.78),
			bp + Vector3(face_dir * (sz.x * 0.5 + 0.06), wy - 0.74, 0.0),
			COL_GRAPHITE, box_fn, mat, 0.0, false
		)
		# Back alley & end-wall glass strips so courtyard/side angles never look blank
		var back_lit: bool = ((idx * 5 + fl) % 4) == 0
		_box(
			grp, "%sBackWin_%d_%d" % [pfx, idx, fl],
			Vector3(0.14, 1.05, sz.z * 0.44),
			bp + Vector3(-face_dir * (sz.x * 0.5 + 0.07), wy, 0.0),
			COL_AMBER if back_lit else COL_GLASS_DARK,
			box_fn, mat, 0.26 if back_lit else 0.0, false
		)
		for side_z in [-1.0, 1.0]:
			_box(
				grp, "%sSideWin_%d_%d_%.0f" % [pfx, idx, fl, side_z],
				Vector3(sz.x * 0.48, 0.95, 0.14),
				bp + Vector3(0.0, wy, side_z * (sz.z * 0.5 + 0.07)),
				COL_GLASS_DARK, box_fn, mat, 0.0, false
			)
		if fl % 2 == 1:
			var bal_x: float = bp.x + face_dir * (sz.x * 0.5 + 0.55)
			_box(
				grp, "%sBalcony_%d_%d" % [pfx, idx, fl],
				Vector3(1.15, 0.22, sz.z * 0.56),
				Vector3(bal_x, wy - 0.85, bp.z), COL_MIST.darkened(0.15), box_fn, mat
			)
			_box(
				grp, "%sRail_%d_%d" % [pfx, idx, fl],
				Vector3(0.10, 0.82, sz.z * 0.56),
				Vector3(bal_x + face_dir * 0.52, wy - 0.35, bp.z),
				COL_GRAPHITE, box_fn, mat, 0.0, false
			)
	# External maintenance ladder visual running along the north/south corner
	var lad_z: float = bp.z + sz.z * 0.5 + 0.12
	for rx in [-0.30, 0.30]:
		_box(
			grp, "%sLadderSide_%d_%.1f" % [pfx, idx, rx],
			Vector3(0.08, sz.y + 0.5, 0.08),
			Vector3(bp.x + 2.6 + rx, sz.y * 0.5 + 0.25, lad_z),
			COL_GRAPHITE, box_fn, mat, 0.0, false
		)


static func _furnish_rooftop(
	grp: Node3D, idx: int, fam: int, bp: Vector3, sz: Vector3, box_fn: Callable, mat: ShaderMaterial
) -> void:
	var ry: float = bp.y + sz.y
	if fam == 0 or fam == 2:
		_mount_prop(
			grp, TANK_SCENE, "ResWaterTank_%d" % idx,
			bp + Vector3(2.8, ry, -3.2), 90.0 * float(idx % 2), Vector3(2.2, 3.8, 2.2), 0.0
		)
	if fam == 1 or fam == 3:
		_mount_prop(
			grp, SOLAR_SCENE, "ResSolar_%d" % idx,
			bp + Vector3(2.6, ry, 2.8), 180.0, Vector3(2.8, 1.2, 1.3), 0.0
		)
	_mount_prop(
		grp, AC_SCENE, "ResAC_%d" % idx,
		bp + Vector3(2.8, ry, -0.2), 90.0, Vector3(1.4, 1.4, 2.5), 0.0
	)
	if fam == 2:
		# Lived-in rooftop laundry lines strung between graphite posts
		for px in [-2.6, 2.6]:
			_box(
				grp, "LaundryPost_%d_%.1f" % [idx, px], Vector3(0.10, 2.1, 0.10),
				bp + Vector3(px, ry + 1.05, 4.2), COL_GRAPHITE, box_fn, mat, 0.0, false
			)
		_box(
			grp, "LaundryWire_%d" % idx, Vector3(5.2, 0.05, 0.05),
			bp + Vector3(0.0, ry + 1.95, 4.2), COL_GRAPHITE, box_fn, mat, 0.0, false
		)
		for lx in [-1.5, -0.1, 1.2]:
			var cloth_c: Color = COL_NEUTRAL if lx < 0.0 else COL_MIST
			_box(
				grp, "LaundrySheet_%d_%.1f" % [idx, lx], Vector3(0.95, 0.85, 0.06),
				bp + Vector3(lx, ry + 1.48, 4.2), cloth_c, box_fn, mat, 0.0, false
			)
	elif fam == 3:
		_mount_prop(grp, TURBINE_SCENE, "ResTurbine_%d" % idx, bp + Vector3(-1.4, ry + 2.4, -1.6))
		_box(
			grp, "ResDishMast_%d" % idx, Vector3(0.22, 5.2, 0.22),
			bp + Vector3(-3.8, ry + 2.6, 3.6), COL_GRAPHITE, box_fn, mat, 0.0, false
		)
	if SCIFI_CRATE_SCENE and idx < 3:
		var crate := SCIFI_CRATE_SCENE.instantiate() as Node3D
		if crate:
			crate.position = bp + Vector3(-3.2, ry, 3.6)
			grp.add_child(crate)


static func _build_street_details(
	grp: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	# Streetlamps aligned along outer curb edge (clear of ResAccessRamp z = -38..-17)
	for lz: float in [-58.0, -48.0, -14.0, -2.0, 20.0, 44.0]:
		_mount_prop(
			grp, LAMP_SCENE, "ResLamp_%.0f" % lz,
			Vector3(-60.6, 0.08, lz), 90.0, Vector3.ZERO, 1.2
		)
	# Delivery lockers, utility cabinets, planter benches, and info kiosk
	_mount_prop(
		grp, LOCKER_SCENE, "ResLocker_North", Vector3(-63.2, 0.10, -4.0), -90.0,
		Vector3(0.8, 2.1, 2.3), 1.35
	)
	_mount_prop(
		grp, LOCKER_SCENE, "ResLocker_South", Vector3(-63.2, 0.10, 24.0), -90.0,
		Vector3(0.8, 2.1, 2.3), 1.35
	)
	_mount_prop(
		grp, CAB_SCENE, "ResUtilityCab_0", Vector3(-63.3, 0.10, -8.5), -90.0,
		Vector3(0.7, 1.7, 1.4), 1.1
	)
	_mount_prop(
		grp, CAB_SCENE, "ResUtilityCab_1", Vector3(-63.3, 0.10, 30.0), -90.0,
		Vector3(0.7, 1.7, 1.4), 1.1
	)
	for bz: float in [-42.0, 4.0, 36.0]:
		_mount_prop(
			grp, BENCH_SCENE, "ResPlanterBench_%.0f" % bz, Vector3(-62.9, 0.10, bz), -90.0,
			Vector3(1.1, 1.1, 3.3), 0.0
		)
	_mount_prop(
		grp, KIOSK_SCENE, "ResKiosk", Vector3(-63.0, 0.10, 0.0), -90.0,
		Vector3(0.9, 2.6, 2.0), 1.25
	)
	# Parked courier delivery sedan nestled in courtyard bay (clear of traffic lanes!)
	var parked := _mount_prop(
		grp, SEDAN_SCENE, "ResParkedDeliveryCar", Vector3(-82.5, 0.04, 14.0), 90.0,
		Vector3(2.0, 1.4, 4.2), 1.1
	)
	if parked:
		CelLib.apply_sculta_cel(parked, COL_STEEL, 1.1)
	# Packages stacked outside apartment entry doors
	for pz: float in [-16.0, 11.2, 37.5]:
		_box(
			grp, "ResDoorPkg_%.0f" % pz, Vector3(0.62, 0.44, 0.56),
			Vector3(-63.4, 0.32, pz), COL_RUST, box_fn, mat, 0.0, false
		)
	# Fill empty north Residential plaza with a courier canopy stall, cargo crates & conduit arch
	_box(
		grp, "ResNorthStallBase", Vector3(12.0, 0.3, 8.0),
		Vector3(-76.0, 0.18, -104.0), COL_STEEL, box_fn, mat
	)
	_box(
		grp, "ResNorthStallRoof", Vector3(12.4, 0.32, 8.4),
		Vector3(-76.0, 3.8, -104.0), COL_GRAPHITE, box_fn, mat, 0.0, false
	)
	_box(
		grp, "ResNorthStallGlow", Vector3(10.0, 0.22, 0.22),
		Vector3(-76.0, 3.55, -99.8), COL_AMBER, box_fn, mat, 0.85, false
	)
	for cz: float in [-56.0, -18.0, 12.0]:
		_box(
			grp, "ResBladeSign_%.0f" % cz, Vector3(0.24, 4.2, 1.35),
			Vector3(-63.0, 7.6, cz), COL_CYAN if cz < -30.0 else COL_AMBER,
			box_fn, mat, 0.72, false
		)
	# Overhead futuristic conduit arches linking front & courtyard apartment rows
	for az: float in [-60.0, -28.0, 6.0]:
		_box(
			grp, "ResConduitArch_%.0f" % az, Vector3(10.0, 0.42, 0.48),
			Vector3(-82.0, 9.5, az), COL_GRAPHITE, box_fn, mat, 0.0, false
		)
		_box(
			grp, "ResConduitGlow_%.0f" % az, Vector3(9.6, 0.14, 0.56),
			Vector3(-82.0, 9.4, az), COL_CYAN, box_fn, mat, 0.65, false
		)
	_sign(grp, "RESIDENTIAL HEIGHTS", Vector3(-61.5, 14.2, -38.5), 90.0, COL_AMBER)


static func _build_parkour_network(
	grp: Node3D, box_fn: Callable, mat: ShaderMaterial
) -> void:
	# Grounded maintenance ramp with entry pad, support bents & side rails onto ResBlock_2
	_box(
		grp, "ResRampEntryPad", Vector3(4.6, 0.16, 4.2),
		Vector3(-61.8, 0.12, -16.8), COL_CONCRETE, box_fn, mat
	)
	_box(
		grp, "ResAccessRamp", Vector3(3.4, 0.45, 22.8),
		Vector3(-61.8, 6.0, -27.5), COL_STEEL, box_fn, mat, 0.0, true, Vector3(31.5, 0.0, 0.0)
	)
	for side_x in [-1.62, 1.62]:
		_box(
			grp, "ResRampRail_%.2f" % side_x, Vector3(0.14, 0.95, 22.8),
			Vector3(-61.8 + side_x, 6.55, -27.5), COL_GRAPHITE,
			box_fn, mat, 0.0, false, Vector3(31.5, 0.0, 0.0)
		)
	for bp: Array in [[-23.0, 3.0], [-28.0, 6.0], [-33.0, 9.2]]:
		_box(
			grp, "ResRampPier_%.0f" % bp[0], Vector3(3.2, float(bp[1]), 0.55),
			Vector3(-61.8, float(bp[1]) * 0.5, float(bp[0])), COL_GRAPHITE, box_fn, mat
		)
	_box(
		grp, "ResLandingDeck", Vector3(9.5, 0.5, 6.5),
		Vector3(-63.5, 11.8, -38.5), COL_GRAPHITE, box_fn, mat
	)
	_box(
		grp, "ResDeckLeg", Vector3(0.85, 11.6, 0.85),
		Vector3(-59.5, 5.8, -36.0), COL_GRAPHITE, box_fn, mat
	)
	# Elevated rooftop skywalk linking ResBlock_0 (-71, 14, 12) and ResBlock_1 (-71, 18, -18)
	_box(
		grp, "ResSkywalk", Vector3(4.6, 0.45, 18.0),
		Vector3(-66.5, 14.2, -3.0), COL_STEEL, box_fn, mat
	)
	# Alley catwalk linking front row ResBlock_1 to rear tall tower ResRear_0
	_box(
		grp, "ResAlleyBridge", Vector3(11.0, 0.42, 3.2),
		Vector3(-82.0, 18.0, -14.0), COL_GRAPHITE, box_fn, mat
	)
	# Narrow courier balance beam linking ResBlock_0 (z=20) to ResBlock_3 (z=30)
	var res_beam := _box(
		grp, "ResBalanceBeam", Vector3(0.42, 0.26, 12.0),
		Vector3(-71.0, 14.25, 25.0), COL_AMBER, box_fn, mat, 0.28
	)
	_tag_group(res_beam, &"beam")
	# Courtyard horizontal pipe beam connecting ResBlock_2 to ResRear_1
	var alley_beam := _box(
		grp, "ResAlleyPipeBeam", Vector3(10.0, 0.34, 0.42),
		Vector3(-81.5, 12.2, -44.0), COL_MIST, box_fn, mat, 0.0
	)
	_tag_group(alley_beam, &"beam")
	# Swing bar over the skywalk gap
	var res_bar := _box(
		grp, "ResSwingBar", Vector3(4.2, 0.16, 0.16),
		Vector3(-66.5, 16.6, -3.0), COL_CYAN, box_fn, mat, 1.35
	)
	_tag_group(res_bar, &"flow_bar")
