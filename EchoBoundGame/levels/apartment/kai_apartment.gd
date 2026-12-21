extends Node3D
## KAI'S DEN — Stage 2-3 Blockout & Interior Scale/Camera Validation Scene.
## Locked spec: Single continuous open-plan industrial rooftop maintenance loft
## measuring 8.0m wide (X: -4..+4) x 6.0m deep (Z: -3..+3) x 3.2m ceiling (Y: 0..3.2).

const CelLib := preload("res://materials/cel_material_library.gd")
const COURIER_PACK_SCENE := preload("res://assets/characters/courier_pack.glb")
const DIALOGUE_BOX_SCENE := preload("res://ui/DialogueBox.tscn")
const VERTICAL_SLICE_SCENE := "res://levels/vertical_slice/VerticalSliceLevel.tscn"

const SPAWN_POS := Vector3(0.4, 0.05, 2.0)

var _dialogue_ui: CanvasLayer
var _interactables: Array[Dictionary] = []
var _exiting: bool = false

@onready var player: Player = $Player
@onready var loft_root: Node3D = $LoftGeometry


func _ready() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.current_state = gm.GameState.PLAYING
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	_build_loft_shell_blockout()
	_build_zone_blockouts()
	_build_panoramic_skyline_vista()
	_dialogue_ui = DIALOGUE_BOX_SCENE.instantiate() as CanvasLayer
	add_child(_dialogue_ui)

	if player:
		player.set_respawn_position(SPAWN_POS)
		player.global_position = SPAWN_POS
		if player.has_method("set_interior_mode"):
			player.call("set_interior_mode", true)
		player.reset_physics_interpolation()
		var hud := player.get_node_or_null("PlayerHUD")
		if hud and hud.has_method("show_lore_card"):
			hud.call(
				"show_lore_card",
				"KAI'S DEN // STAGE 2-3 BLOCKOUT (8m x 6m x 3.2m)",
				"Residential Heights Loft. Open-plan 6-zone blockout validated for 1.78m scale.",
				6.0,
			)


func _physics_process(_delta: float) -> void:
	if not player or not is_instance_valid(player) or _exiting:
		return
	if _dialogue_ui and _dialogue_ui.has_method("is_active") and _dialogue_ui.call("is_active"):
		return
	if player.global_position.y < -4.0:
		player.respawn()

	var hud := player.get_node_or_null("PlayerHUD")
	var best_idx: int = -1
	var best_d: float = 2.0
	for i in _interactables.size():
		var d: float = player.global_position.distance_to(_interactables[i]["pos"] as Vector3)
		if d < best_d:
			best_d = d
			best_idx = i

	if best_idx >= 0:
		if hud and hud.has_method("show_interact_prompt"):
			hud.call("show_interact_prompt", str(_interactables[best_idx]["prompt"]))
		if Input.is_action_just_pressed("pk_interact"):
			_activate_station(_interactables[best_idx]["id"] as String)
	elif hud and hud.has_method("hide_interact_prompt"):
		hud.call("hide_interact_prompt")


func _activate_station(sid: String) -> void:
	var hud := player.get_node_or_null("PlayerHUD")
	match sid:
		"window":
			if hud and hud.has_method("show_lore_card"):
				hud.call(
					"show_lore_card",
					"PANORAMIC WINDOW // HELIOS SKYLINE",
					"Looking out over Residential Heights rooftops toward Midtown and Helios Spire.",
					4.0,
				)
		"workstation":
			player.trigger_echo_pulse()
			if hud and hud.has_method("show_lore_card"):
				hud.call(
					"show_lore_card",
					"WORKSTATION BLOCKOUT [CURVED + VERTICAL MONITORS]",
					"Courier Dashboard / Helios Map / Comms terminal placeholder ready.",
					4.0,
				)
		"courier":
			if hud and hud.has_method("show_lore_card"):
				hud.call(
					"show_lore_card",
					"COURIER CORNER // APPROVED BACKPACK",
					"Courier pack, gear rack, repair kit, and parcel shelf clearance verified.",
					4.0,
				)
		"bed":
			if player._health:
				player._health.heal(100.0)
			if hud and hud.has_method("show_lore_card"):
				hud.call("show_lore_card", "SLEEPING AREA", "Blockout bed clearance validated.", 3.0)
		"kitchen":
			if hud and hud.has_method("show_lore_card"):
				hud.call("show_lore_card", "KITCHENETTE", "Counter, fridge, sink & coffee maker.", 3.0)
		"exit":
			_exiting = true
			get_tree().call_deferred("change_scene_to_file", VERTICAL_SLICE_SCENE)


func _start_mira_dialogue() -> void:
	if not _dialogue_ui:
		return
	var tree := {
		"root": {
			"speaker": "Workstation Comms [Mira Chen]",
			"color": Color(0.24, 0.92, 1.0),
			"text": "Kai, your Residential Heights loft telemetry is synced. Ready for your next run?",
			"next": "",
		},
	}
	_dialogue_ui.call("start_dialogue", tree, "root")


func _box(
	bname: String, size: Vector3, pos: Vector3, color: Color, emit: float = 0.0, col: bool = true
) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = bname
	sb.position = pos
	sb.collision_layer = 1 if col else 0
	if col:
		sb.add_to_group(&"climbable_surface")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	sb.add_child(mi)
	loft_root.add_child(sb)
	CelLib.apply_sculta_cel(mi, color, emit)
	return sb


func _build_loft_shell_blockout() -> void:
	var concrete_floor := Color(0.36, 0.37, 0.40)
	var concrete_wall := Color(0.56, 0.56, 0.58)
	var metal_panel := Color(0.24, 0.26, 0.30)
	var frame_dark := Color(0.14, 0.15, 0.18)

	# Stage 2 Exact Shell: 8.0m W (-4..+4) x 6.0m D (-3..+3) x 3.2m H (0..3.2)
	_box("LoftFloor", Vector3(8.4, 0.4, 6.4), Vector3(0.0, -0.2, 0.0), concrete_floor)
	var pad := _box("FloorMetalPad", Vector3(2.8, 0.008, 2.2), Vector3(0.0, 0.001, 0.2),
			metal_panel, 0.0, false)
	for ch: Node in pad.get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).material_override = CelLib.architecture()
	var ceil_sb := _box("LoftCeiling", Vector3(8.4, 0.3, 6.4), Vector3(0.0, 3.35, 0.0), frame_dark)
	for ch: Node in ceil_sb.get_children():
		if ch is MeshInstance3D:
			var cmi := ch as MeshInstance3D
			cmi.layers = 2
			cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Industrial ceiling I-beams & overhead ventilation duct (Y = 2.95..3.18)
	for bx: float in [-2.6, 0.0, 2.6]:
		_box("CeilingBeam_%d" % int(bx * 10), Vector3(0.22, 0.24, 6.0),
				Vector3(bx, 3.08, 0.0), frame_dark)
	_box("CeilingVentDuct", Vector3(7.6, 0.28, 0.42), Vector3(0.0, 2.96, 1.9), metal_panel)

	# Solid concrete walls: West (-4), East (+4), South (+3)
	_box("WestWall", Vector3(0.24, 3.2, 6.2), Vector3(-4.12, 1.6, 0.0), concrete_wall)
	_box("EastWall", Vector3(0.24, 3.2, 6.2), Vector3(4.12, 1.6, 0.0), concrete_wall)
	_box("SouthWall", Vector3(8.4, 3.2, 0.24), Vector3(0.0, 1.6, 3.12), concrete_wall)

	# North Panoramic City-Facing Wall (Z = -3.0) with 5.4m x 2.05m window opening
	_box("NorthWallKnee", Vector3(8.4, 0.78, 0.24), Vector3(0.0, 0.39, -3.12), concrete_wall)
	_box("NorthWallHeader", Vector3(8.4, 0.38, 0.24), Vector3(0.0, 3.01, -3.12), concrete_wall)
	_box("NorthPillarL", Vector3(1.3, 2.1, 0.26), Vector3(-3.45, 1.82, -3.12), concrete_wall)
	_box("NorthPillarR", Vector3(1.3, 2.1, 0.26), Vector3(3.45, 1.82, -3.12), concrete_wall)

	# Graphite panoramic window frame + mullions + reinforced glass collider (X: -2.8..+2.8)
	_box("WindowFrameTop", Vector3(5.6, 0.08, 0.16), Vector3(0.0, 2.80, -3.04), frame_dark)
	_box("WindowFrameBot", Vector3(5.6, 0.08, 0.18), Vector3(0.0, 0.80, -3.04), frame_dark)
	for mx: float in [-2.76, -0.92, 0.92, 2.76]:
		_box("WindowMullion_%d" % int(mx * 10), Vector3(0.08, 2.02, 0.14),
				Vector3(mx, 1.80, -3.04), frame_dark)
	var glass_sb := StaticBody3D.new()
	glass_sb.name = "WindowGlassCollider"
	glass_sb.position = Vector3(0.0, 1.80, -3.04)
	glass_sb.collision_layer = 1
	var gcs := CollisionShape3D.new()
	var gbs := BoxShape3D.new()
	gbs.size = Vector3(5.5, 2.0, 0.06)
	gcs.shape = gbs
	glass_sb.add_child(gcs)
	var gmi := MeshInstance3D.new()
	var gbm := BoxMesh.new()
	gbm.size = Vector3(5.5, 2.0, 0.03)
	gmi.mesh = gbm
	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.55, 0.82, 0.95, 0.14)
	glass_mat.roughness = 0.12
	gmi.material_override = glass_mat
	glass_sb.add_child(gmi)
	loft_root.add_child(glass_sb)

	if DisplayServer.get_name() != "headless":
		var sun_fill := OmniLight3D.new()
		sun_fill.position = Vector3(0.0, 2.7, -0.5)
		sun_fill.light_color = Color(0.84, 0.92, 1.0)
		sun_fill.light_energy = 1.65
		sun_fill.omni_range = 10.5
		loft_root.add_child(sun_fill)

		var warm_lamp := OmniLight3D.new()
		warm_lamp.position = Vector3(-3.1, 1.5, -1.6)
		warm_lamp.light_color = Color(1.0, 0.78, 0.45)
		warm_lamp.light_energy = 1.25
		warm_lamp.omni_range = 5.5
		loft_root.add_child(warm_lamp)


func _build_zone_blockouts() -> void:
	var wood := Color(0.36, 0.24, 0.16)
	var graphite := Color(0.18, 0.20, 0.24)
	var charcoal := Color(0.22, 0.23, 0.27)
	var cyan := Color(0.16, 0.88, 0.98)
	var amber := Color(0.95, 0.60, 0.14)

	# 1. WORKSTATION (North-West Corner: desk, curved monitor, vertical screen, chair)
	_box("WorkDeskTop", Vector3(0.82, 0.06, 1.85), Vector3(-3.45, 0.75, -1.55), wood)
	_box("WorkDeskLegs", Vector3(0.75, 0.72, 1.75), Vector3(-3.45, 0.36, -1.55), graphite, 0.0, false)
	_box("WorkMainScreen", Vector3(0.06, 0.44, 0.88), Vector3(-3.68, 1.12, -1.35), cyan, 1.4)
	_box("WorkVertScreen", Vector3(0.06, 0.56, 0.34), Vector3(-3.62, 1.16, -2.02), amber, 1.2)
	_box("WorkChairSeat", Vector3(0.54, 0.52, 0.54), Vector3(-2.65, 0.26, -1.55), graphite)

	# 2. SLEEPING AREA (South-West Corner: 1.05x2.05 bedframe, charcoal blanket, pillow, nightstand)
	_box("BedFrame", Vector3(1.08, 0.32, 2.08), Vector3(-3.36, 0.16, 1.82), graphite)
	_box("BedBlanket", Vector3(1.02, 0.18, 1.98), Vector3(-3.36, 0.40, 1.82), charcoal)
	_box("BedPillow", Vector3(0.64, 0.14, 0.40), Vector3(-3.36, 0.52, 2.55), Color(0.82, 0.82, 0.85))
	_box("Nightstand", Vector3(0.48, 0.50, 0.48), Vector3(-2.48, 0.25, 2.68), wood)
	_box("AlarmClock", Vector3(0.16, 0.08, 0.08), Vector3(-2.48, 0.54, 2.68), cyan, 1.8)

	# 3. COURIER CORNER (North-East Corner: wall shelf, parcel stack, repair kit, approved backpack)
	_box("CourierShelf", Vector3(0.48, 1.45, 1.25), Vector3(3.68, 0.72, -1.55), graphite)
	_box("CourierParcels", Vector3(0.42, 0.42, 0.52), Vector3(3.62, 1.66, -1.80), wood)
	_box("CourierRepairBox", Vector3(0.32, 0.22, 0.42), Vector3(3.62, 0.90, -1.22), amber)
	var pack := COURIER_PACK_SCENE.instantiate() as Node3D
	pack.name = "CourierPackDisplay"
	pack.position = Vector3(3.58, 1.25, -2.25)
	pack.rotation_degrees.y = -90.0
	loft_root.add_child(pack)
	CelLib.apply_sculta_cel(pack, Color.WHITE, 1.8)

	# 4. COMPACT KITCHENETTE (South-East Wall: counter, mini fridge, sink/cooktop, upper cabinets)
	_box("KitchenCounter", Vector3(0.66, 0.88, 1.85), Vector3(3.58, 0.44, 1.35), graphite)
	_box("MiniFridge", Vector3(0.66, 1.05, 0.66), Vector3(3.58, 0.525, 0.05),
			Color(0.76, 0.79, 0.84))
	_box("KitchenCooktop", Vector3(0.48, 0.04, 0.56), Vector3(3.56, 0.90, 1.68),
			Color(0.10, 0.11, 0.14))
	_box("CoffeeMaker", Vector3(0.24, 0.34, 0.24), Vector3(3.56, 1.05, 0.78), charcoal)
	_box("UpperCabinet1", Vector3(0.38, 0.62, 0.78), Vector3(3.75, 2.05, 1.05), wood)
	_box("UpperCabinet2", Vector3(0.38, 0.62, 0.78), Vector3(3.75, 2.05, 1.92), wood)

	# 5. ENTRANCE DOOR & ACCESS PANEL (South Center-East: X = +0.4, Z = +2.94)
	_box("EntranceDoor", Vector3(1.12, 2.25, 0.12), Vector3(0.40, 1.125, 2.94), graphite)
	_box("AccessKeypad", Vector3(0.18, 0.26, 0.06), Vector3(1.12, 1.35, 2.97), cyan, 1.8)
	_box("ShoeRack", Vector3(0.85, 0.24, 0.34), Vector3(-0.68, 0.12, 2.75), wood)

	_interactables = [
		{"id": "window", "pos": Vector3(0.0, 0.5, -2.3), "prompt": "[G / X] Observe Helios Skyline"},
		{"id": "workstation", "pos": Vector3(-2.7, 0.5, -1.55),
				"prompt": "[G / X] Use Workstation [Echo Dash]"},
		{"id": "courier", "pos": Vector3(2.9, 0.5, -1.75), "prompt": "[G / X] Inspect Courier Backpack"},
		{"id": "bed", "pos": Vector3(-2.5, 0.5, 1.65), "prompt": "[G / X] Rest in Bed"},
		{"id": "kitchen", "pos": Vector3(2.8, 0.5, 1.20), "prompt": "[G / X] Use Kitchenette / Coffee"},
		{"id": "exit", "pos": Vector3(0.40, 0.5, 2.55), "prompt": "[G / X] Step Outside to Helios City"},
	]


func _build_panoramic_skyline_vista() -> void:
	# Non-colliding 3-layer city vista visible exclusively through North panoramic window (Z < -3)
	var vista := Node3D.new()
	vista.name = "HeliosPanoramicVista"
	loft_root.add_child(vista)

	var fg := Color(0.28, 0.30, 0.36)
	var mg := Color(0.20, 0.24, 0.34)
	var bg := Color(0.14, 0.18, 0.30)
	var neon_c := Color(0.16, 0.88, 0.98)

	# Foreground nearby rooftop & HVAC (Z = -9..-16)
	_box("VistaFgRoof", Vector3(16.0, 6.0, 8.0), Vector3(1.5, -3.6, -11.0), fg, 0.0, false)
	_box("VistaFgHVAC", Vector3(2.4, 1.4, 2.2), Vector3(-2.2, 0.1, -10.5),
			Color(0.46, 0.48, 0.52), 0.0, false)

	# Midground residential towers & elevated transit bridge (Z = -32..-55)
	_box("VistaMgTowerL", Vector3(11.0, 26.0, 10.0), Vector3(-12.0, 6.0, -34.0), mg, 0.0, false)
	_box("VistaMgTowerR", Vector3(12.0, 32.0, 11.0), Vector3(14.0, 8.0, -40.0), mg, 0.0, false)
	_box("VistaMgBridge", Vector3(36.0, 1.2, 2.4), Vector3(0.0, 4.5, -38.0), fg, 0.0, false)
	_box("VistaMgRail", Vector3(36.0, 0.35, 0.4), Vector3(0.0, 5.2, -37.2), neon_c, 2.0, false)

	# Background Helios Corporate Spire + Horizon Halo Ring (Z = -95)
	_box("VistaBgSpire", Vector3(14.0, 64.0, 14.0), Vector3(2.0, 18.0, -96.0), bg, 0.0, false)
	var halo := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 9.0
	torus.outer_radius = 11.2
	halo.mesh = torus
	halo.position = Vector3(2.0, 46.0, -96.0)
	halo.rotation_degrees = Vector3(14.0, 0.0, -10.0)
	loft_root.add_child(halo)
	CelLib.apply_sculta_cel(halo, neon_c, 2.4)
