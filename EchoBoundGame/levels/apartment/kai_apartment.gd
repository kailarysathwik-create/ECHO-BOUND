extends Node3D
## Kai's Den: Residential Heights Rooftop Maintenance Loft (8m x 6m x 3.2m).
## Single continuous open-plan loft featuring Workstation UI, Window Overlook,
## Courier Corner, Bedside rest/radio, Kitchenette, and dynamic lighting/story states.

const DialogueBoxScene := preload("res://ui/DialogueBox.tscn")
const WorkstationUIScene := preload("res://ui/WorkstationUI.tscn")
const CelLib := preload("res://materials/cel_material_library.gd")
const DenEnvScript := preload("res://levels/apartment/kai_den_environment.gd")

const SHELL_DETAILS_SCENE := preload("res://assets/environments/kais_den/loft_shell_details.glb")
const WORKSTATION_SCENE := preload("res://assets/environments/kais_den/loft_workstation_kit.glb")
const BED_SET_SCENE := preload("res://assets/environments/kais_den/loft_bed_set.glb")
const KITCHEN_SET_SCENE := preload("res://assets/environments/kais_den/loft_kitchen_set.glb")
const COURIER_CORNER_SCENE := preload("res://assets/environments/kais_den/loft_courier_corner.glb")
const ENTRANCE_SET_SCENE := preload("res://assets/environments/kais_den/loft_entrance_set.glb")
const COURIER_PACK_SCENE := preload("res://assets/characters/courier_pack.glb")

const HELIOS_CITY_SCENE := "res://levels/vertical_slice/VerticalSliceLevel.tscn"

var _interactables: Array[Dictionary] = []
var _active_interactable: Dictionary = {}
var _dialogue_ui: CanvasLayer
var _workstation_ui: CanvasLayer
var _env_controller: Node3D
var _window_cam: Camera3D
var _window_view_active: bool = false
var _player_cam_prev: Camera3D
var _leaving: bool = false
var _door_open: bool = false
var _door_pivot: Node3D
var _door_col: CollisionShape3D
var _door_led_mat: StandardMaterial3D
var _door_tween: Tween
var _last_prompt_id: String = ""

@onready var loft_geometry: Node3D = $LoftGeometry
@onready var player: CharacterBody3D = $Player
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $Sun


func _ready() -> void:
	_build_loft_shell()
	_mount_loft_assets()
	_setup_environment_controller()
	_setup_window_camera()
	_setup_interactables()
	_setup_ui_overlays()
	_configure_player_interior()


func _process(delta: float) -> void:
	if _env_controller:
		_env_controller.call("update_vista", delta)
	if _leaving or _is_modal_active():
		return
	if _window_view_active:
		return
	if not is_instance_valid(player):
		return
	if _door_open and player.global_position.z >= 3.35:
		_leave_to_city()
		return
	_update_active_interactable()


func _unhandled_input(event: InputEvent) -> void:
	if _leaving:
		return
	if _window_view_active:
		if event.is_action_pressed("ui_cancel") or (
			event is InputEventKey and event.is_pressed() and not event.is_echo()
			and (event as InputEventKey).physical_keycode == KEY_E
		):
			get_viewport().set_input_as_handled()
			_toggle_window_observation(false)
		return
	if _is_modal_active():
		return
	if event.is_action_pressed("pk_interact") and not _active_interactable.is_empty():
		get_viewport().set_input_as_handled()
		_trigger_interaction(_active_interactable)
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var kc: int = (event as InputEventKey).physical_keycode
		var is_interact_key: bool = kc == KEY_E or kc == KEY_G or kc == KEY_X
		if is_interact_key and not _active_interactable.is_empty():
			get_viewport().set_input_as_handled()
			_trigger_interaction(_active_interactable)
		elif kc == KEY_T:
			get_viewport().set_input_as_handled()
			_cycle_time_preset()


func _make_arch_mat(tint: Color) -> ShaderMaterial:
	var mat := CelLib.architecture().duplicate() as ShaderMaterial
	mat.set_shader_parameter("base_color", tint)
	return mat


func _build_loft_shell() -> void:
	var concrete_wall: Material = _make_arch_mat(Color(0.32, 0.34, 0.39))
	var concrete_floor: Material = _make_arch_mat(Color(0.24, 0.25, 0.29))
	var ceiling_mat: Material = _make_arch_mat(Color(0.2, 0.22, 0.26))
	var north_pillar: Material = _make_arch_mat(Color(0.27, 0.29, 0.34))

	_add_shell_box("Floor", Vector3(8.2, 0.2, 6.2), Vector3(0.0, -0.1, 0.0), concrete_floor, true)
	_add_shell_box("Ceiling", Vector3(8.2, 0.2, 6.2), Vector3(0.0, 3.3, 0.0), ceiling_mat, true)
	_add_shell_box("WestWall", Vector3(0.18, 3.2, 6.2), Vector3(-4.09, 1.6, 0.0), concrete_wall, true)
	_add_shell_box("EastWall", Vector3(0.18, 3.2, 6.2), Vector3(4.09, 1.6, 0.0), concrete_wall, true)
	# Framed South doorway opening aligned to loft_entrance_set.glb (x: -0.22..+0.86, y: 0..2.25)
	_add_shell_box(
		"SouthWallW", Vector3(3.96, 3.2, 0.18), Vector3(-2.2, 1.6, 3.09), concrete_wall, true
	)
	_add_shell_box(
		"SouthWallE", Vector3(3.32, 3.2, 0.18), Vector3(2.52, 1.6, 3.09), concrete_wall, true
	)
	_add_shell_box(
		"SouthWallHeader", Vector3(1.08, 0.95, 0.18), Vector3(0.32, 2.725, 3.09), concrete_wall, true
	)
	_build_exterior_balcony(concrete_floor, north_pillar)

	# North Panoramic Window Opening (5.5m W x 2.0m H, sill at 0.80m, lintel at 2.80m)
	_add_shell_box(
		"NorthKneeWall", Vector3(8.2, 0.8, 0.18), Vector3(0.0, 0.4, -3.09), north_pillar, true
	)
	_add_shell_box(
		"NorthHeader", Vector3(8.2, 0.4, 0.18), Vector3(0.0, 3.0, -3.09), north_pillar, true
	)
	_add_shell_box(
		"NorthPillarW", Vector3(1.35, 2.0, 0.18), Vector3(-3.42, 1.8, -3.09), north_pillar, true
	)
	_add_shell_box(
		"NorthPillarE", Vector3(1.35, 2.0, 0.18), Vector3(3.42, 1.8, -3.09), north_pillar, true
	)

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.56, 0.78, 0.92, 0.14)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.25
	var glass_body := _add_shell_box(
		"WindowGlassCollider",
		Vector3(5.5, 2.0, 0.06),
		Vector3(0.0, 1.8, -3.04),
		glass_mat,
		true
	)
	glass_body.set_meta("den_interact_id", "window")


func _mount_loft_assets() -> void:
	_spawn_glb_kit(SHELL_DETAILS_SCENE, "LoftShellDetails", Vector3.ZERO, 0.0, 1.25)
	_spawn_glb_kit(
		WORKSTATION_SCENE, "LoftWorkstation", Vector3(-3.2, 0.0, -1.55), 90.0, 1.35
	)
	_spawn_glb_kit(BED_SET_SCENE, "LoftBedSet", Vector3(-3.12, 0.0, 1.92), 0.0, 1.2)
	_spawn_glb_kit(KITCHEN_SET_SCENE, "LoftKitchenSet", Vector3(3.62, 0.0, 1.62), 0.0, 1.2)
	_spawn_glb_kit(
		COURIER_CORNER_SCENE, "LoftCourierCorner", Vector3(3.74, 0.0, -1.65), 0.0, 1.2
	)
	_spawn_glb_kit(ENTRANCE_SET_SCENE, "LoftEntranceSet", Vector3(0.4, 0.0, 2.86), 180.0, 1.2)

	# Preserved Courier Backpack hero asset hung cleanly on the wall pegboard hook
	if COURIER_PACK_SCENE:
		var pack := COURIER_PACK_SCENE.instantiate() as Node3D
		if pack:
			pack.name = "CourierPackDisplay"
			pack.position = Vector3(3.74, 1.62, -2.01)
			pack.rotation_degrees = Vector3(0.0, 90.0, 0.0)
			CelLib.apply_sculta_cel(pack, Color(0.92, 0.94, 0.98), 1.4)
			loft_geometry.add_child(pack)

	# Static collision bodies paired carefully to furniture footprints & raycast IDs
	var desk_c := _add_collider("WorkDeskTop", Vector3(0.86, 0.78, 1.88), Vector3(-3.55, 0.39, -1.55))
	desk_c.set_meta("den_interact_id", "workstation")
	_add_collider("WorkChairBlock", Vector3(0.56, 0.9, 0.56), Vector3(-2.76, 0.45, -1.55))

	var bed_c := _add_collider("BedFrame", Vector3(1.08, 0.58, 2.08), Vector3(-3.41, 0.29, 1.92))
	bed_c.set_meta("den_interact_id", "bed")
	var stand_c := _add_collider(
		"NightstandBlock", Vector3(0.52, 0.56, 0.52), Vector3(-2.54, 0.28, 2.7)
	)
	stand_c.set_meta("den_interact_id", "radio")

	var kit_c := _add_collider("KitchenCounter", Vector3(0.7, 1.04, 2.58), Vector3(3.62, 0.52, 1.62))
	kit_c.set_meta("den_interact_id", "coffee")

	var rack_c := _add_collider(
		"CourierRackBlock", Vector3(0.5, 1.55, 1.28), Vector3(3.74, 0.77, -1.65)
	)
	rack_c.set_meta("den_interact_id", "backpack")

	var door_c := _add_collider("EntranceDoor", Vector3(1.12, 2.26, 0.18), Vector3(0.32, 1.13, 2.98))
	door_c.set_meta("den_interact_id", "door")
	_door_col = door_c.get_child(0) as CollisionShape3D
	_build_hinged_door_leaf()


func _setup_environment_controller() -> void:
	_env_controller = DenEnvScript.new()
	_env_controller.name = "LoftAtmosphereController"
	loft_geometry.add_child(_env_controller)
	_env_controller.call("setup", loft_geometry, world_env, sun_light, CelLib)
	_env_controller.call("register_screen_materials", loft_geometry)


func _setup_window_camera() -> void:
	_window_cam = Camera3D.new()
	_window_cam.name = "WindowOverlookCamera"
	_window_cam.fov = 64.0
	_window_cam.position = Vector3(0.0, 1.68, -2.55)
	loft_geometry.add_child(_window_cam)
	_window_cam.look_at(Vector3(1.5, 5.2, -38.0), Vector3.UP)


func _setup_interactables() -> void:
	_interactables = [
		{
			"id": "workstation",
			"pos": Vector3(-3.45, 1.05, -1.55),
			"radius": 2.4,
			"prompt": "[E] Open Workstation",
		},
		{
			"id": "window",
			"pos": Vector3(0.0, 1.5, -2.85),
			"radius": 2.6,
			"prompt": "[E] Look Out Window",
		},
		{
			"id": "backpack",
			"pos": Vector3(3.55, 1.4, -2.0),
			"radius": 2.1,
			"prompt": "[E] Inspect Courier Pack",
		},
		{
			"id": "bed",
			"pos": Vector3(-3.18, 0.65, 1.8),
			"radius": 2.1,
			"prompt": "[E] Rest on Bed",
		},
		{
			"id": "notes",
			"pos": Vector3(-3.4, 0.86, -2.05),
			"radius": 1.8,
			"prompt": "[E] Read Personal Notes",
		},
		{
			"id": "fridge",
			"pos": Vector3(3.38, 0.8, 0.66),
			"radius": 1.8,
			"prompt": "[E] Check Refrigerator",
		},
		{
			"id": "coffee",
			"pos": Vector3(3.4, 1.0, 1.9),
			"radius": 1.8,
			"prompt": "[E] Brew Coffee",
		},
		{
			"id": "radio",
			"pos": Vector3(-2.5, 0.65, 2.55),
			"radius": 1.9,
			"prompt": "[E] Toggle Bedside Radio",
		},
		{
			"id": "door",
			"pos": Vector3(0.32, 1.15, 2.75),
			"radius": 2.05,
			"prompt": "[E / G / X] Open Door to Helios",
		},
	]


func _setup_ui_overlays() -> void:
	_dialogue_ui = DialogueBoxScene.instantiate()
	add_child(_dialogue_ui)
	_dialogue_ui.connect("dialogue_finished", _on_dialogue_finished)

	_workstation_ui = WorkstationUIScene.instantiate()
	add_child(_workstation_ui)
	_workstation_ui.connect("closed", _on_workstation_closed)
	_workstation_ui.connect("time_preset_requested", _on_time_requested)
	_workstation_ui.connect("story_state_requested", _on_story_requested)


func _configure_player_interior() -> void:
	if player and player.has_method("set_interior_mode"):
		player.call("set_interior_mode", true)
	var hud := get_node_or_null("Player/PlayerHUD")
	var gm := get_node_or_null("/root/GameManager")
	if hud and gm and gm.is_campaign_stage(gm.CampaignStage.DEN):
		if hud.has_method("show_lore_card"):
			hud.call(
				"show_lore_card", "PROLOGUE / KAI'S LOFT",
				"Explore the loft, then use the door to begin training.", 6.0
			)
	if hud and hud.has_method("set_objective"):
		hud.call("set_objective", "Take a breath at the loft — press E near gear or T for lighting")


func _update_active_interactable() -> void:
	var p_pos: Vector3 = player.global_position
	var cam := get_viewport().get_camera_3d()
	var ray_id: String = ""
	var cam_dir: Vector3 = Vector3.FORWARD
	var cam_origin: Vector3 = p_pos + Vector3(0.0, 1.4, 0.0)
	if cam:
		cam_origin = cam.global_position
		cam_dir = -cam.global_transform.basis.z.normalized()
		var space := get_world_3d().direct_space_state
		if space:
			var rq := PhysicsRayQueryParameters3D.create(
				cam_origin, cam_origin + cam_dir * 4.2, 1, [player.get_rid()]
			)
			var hit: Dictionary = space.intersect_ray(rq)
			if not hit.is_empty():
				var collider: Object = hit.get("collider")
				if collider and collider.has_meta("den_interact_id"):
					ray_id = str(collider.get_meta("den_interact_id"))

	var best: Dictionary = {}
	var best_score: float = -999.0
	for item: Dictionary in _interactables:
		var ipos: Vector3 = item["pos"]
		var d: float = p_pos.distance_to(ipos)
		if d > float(item["radius"]):
			continue
		var dir_to_item: Vector3 = (ipos - cam_origin).normalized()
		var look_align: float = cam_dir.dot(dir_to_item)
		var score: float = look_align * 2.2 - d * 0.65
		if str(item["id"]) == ray_id:
			score += 1.5
		if score > best_score:
			best_score = score
			best = item

	_active_interactable = best
	var hud := get_node_or_null("Player/PlayerHUD")
	if hud:
		var cur_id: String = str(best.get("id", ""))
		if cur_id != _last_prompt_id:
			_last_prompt_id = cur_id
			if cur_id.is_empty() and hud.has_method("hide_interact_prompt"):
				hud.call("hide_interact_prompt")
			elif not cur_id.is_empty() and hud.has_method("show_interact_prompt"):
				hud.call("show_interact_prompt", str(best["prompt"]))


func _trigger_interaction(item: Dictionary) -> void:
	var id: String = str(item.get("id", ""))
	var hud := get_node_or_null("Player/PlayerHUD")
	var sm := get_node_or_null("/root/SoundManager")
	match id:
		"workstation":
			_open_workstation()
		"window":
			_toggle_window_observation(true)
		"backpack":
			if player and player.has_method("trigger_echo_pulse"):
				player.call("trigger_echo_pulse")
			_start_mira_dialogue()
		"bed":
			_heal_player(100.0)
			_cycle_time_preset()
			if hud and hud.has_method("show_lore_card"):
				var t_name: String = str(_env_controller.call("get_time_label"))
				hud.call("show_lore_card", "Rested Up", "Time slipped ahead to %s." % t_name, 4.0)
		"notes":
			if sm and sm.has_method("play_ui"):
				sm.call("play_ui", "ui", -6.0)
			if hud and hud.has_method("show_lore_card"):
				hud.call(
					"show_lore_card",
					"Kai's Desk Notes",
					"North turbine conduit repaired. Check Midtown relay routes before nightfall.",
					5.5
				)
		"fridge":
			_heal_player(15.0)
			if sm and sm.has_method("play_ui"):
				sm.call("play_ui", "ui", -5.0)
			if hud and hud.has_method("show_lore_card"):
				hud.call(
					"show_lore_card",
					"Mini Fridge",
					"Grabbed a chilled ginger brew and two wrapped courier ration bars.",
					4.0
				)
		"coffee":
			if sm and sm.has_method("play_ui"):
				sm.call("play_ui", "beacon", -7.0)
			if hud and hud.has_method("show_lore_card"):
				hud.call(
					"show_lore_card",
					"Coffee Brewer",
					"Fresh dark roast poured. Keeps hands steady along high rooftop rails.",
					4.0
				)
		"radio":
			var playing: bool = bool(_env_controller.call("toggle_radio"))
			if sm and sm.has_method("play_ui"):
				sm.call("play_ui", "ui", -5.0)
			if hud and hud.has_method("show_lore_card"):
				var msg: String = (
					"Low-fi rooftop synth playing softly by the bed."
					if playing
					else "Bedside radio muted."
				)
				hud.call("show_lore_card", "Bedside Radio", msg, 3.5)
		"door":
			if not _door_open:
				_set_door_open(true)
			else:
				_leave_to_city()


func _open_workstation() -> void:
	if player:
		player.set_physics_process(false)
	var hud := get_node_or_null("Player/PlayerHUD")
	if hud:
		if hud.has_method("hide_interact_prompt"):
			hud.call("hide_interact_prompt")
		var lcard := hud.get_node_or_null("LoreCard") as CanvasItem
		if lcard:
			lcard.visible = false
	var gm := get_node_or_null("/root/GameManager")
	var gs := get_node_or_null("/root/GameState")
	var stats := {
		"deliveries": (
			int(gm.get("saved_deliveries")) if gm
			else (int(gs.get("deliveries_completed")) if gs else 0)
		),
		"credits": (
			int(gm.get("saved_credits")) if gm
			else (int(gs.get("credits")) if gs else 180)
		),
		"echoes": int(gs.get("echoes_collected")) if gs else 0,
		"time_label": str(_env_controller.call("get_time_label")),
	}
	_workstation_ui.call(
		"open_terminal",
		int(_env_controller.get("time_preset")),
		int(_env_controller.get("story_state")),
		stats
	)


func _on_workstation_closed() -> void:
	_last_prompt_id = ""
	if player and not _leaving:
		player.set_physics_process(true)


func _on_time_requested(preset_id: int) -> void:
	_env_controller.call("apply_atmosphere", preset_id, int(_env_controller.get("story_state")))
	_workstation_ui.call(
		"update_state_labels",
		preset_id,
		int(_env_controller.get("story_state")),
		str(_env_controller.call("get_time_label"))
	)


func _on_story_requested(state_id: int) -> void:
	_env_controller.call("apply_atmosphere", int(_env_controller.get("time_preset")), state_id)
	_workstation_ui.call(
		"update_state_labels",
		int(_env_controller.get("time_preset")),
		state_id,
		str(_env_controller.call("get_time_label"))
	)


func _cycle_time_preset() -> void:
	var nxt: int = (int(_env_controller.get("time_preset")) + 1) % 3
	_env_controller.call("apply_atmosphere", nxt, int(_env_controller.get("story_state")))
	var hud := get_node_or_null("Player/PlayerHUD")
	if hud and hud.has_method("show_alert"):
		var lbl: String = str(_env_controller.call("get_time_label"))
		hud.call("show_alert", "Loft Lighting: %s" % lbl, false, 1.5)


func _toggle_window_observation(enable: bool) -> void:
	_window_view_active = enable
	var hud := get_node_or_null("Player/PlayerHUD")
	if enable:
		_player_cam_prev = get_viewport().get_camera_3d()
		if _window_cam:
			_window_cam.current = true
		if player:
			player.set_physics_process(false)
		if hud and hud.has_method("show_interact_prompt"):
			hud.call("show_interact_prompt", "[E / Esc] Step Back From Window")
		if hud and hud.has_method("show_lore_card"):
			hud.call(
				"show_lore_card",
				"Helios Skyline",
				"Courier traffic hums past the Halo Spire across Residential Heights.",
				4.5
			)
	else:
		if _player_cam_prev and is_instance_valid(_player_cam_prev):
			_player_cam_prev.current = true
		elif player and player.get("cam") is Camera3D:
			(player.get("cam") as Camera3D).current = true
		if player:
			player.set_physics_process(true)
		_last_prompt_id = ""
		if hud and hud.has_method("hide_interact_prompt"):
			hud.call("hide_interact_prompt")


func _start_mira_dialogue() -> void:
	if player:
		player.set_physics_process(false)
	var tree := {
		"root": {
			"speaker": "MIRA CHEN (COMMS)",
			"color": Color(1.0, 0.85, 0.14),
			"text": "Kai! Courier Dispatch says Midtown roof relays are live. Are you hitting "
			+ "the skyline now or checking Sector 07 first?",
			"choices": [
				{"label": "Heading out the rooftops now.", "next": "run", "combo": "MIRA COMMS"},
				{"label": "Tell me about the blue Echo glow.", "next": "echo_info"},
				{"label": "Staying inside a minute longer.", "next": ""},
			],
		},
		"run": {
			"speaker": "MIRA CHEN",
			"color": Color(0.25, 0.9, 1.0),
			"text": "Copy that! Stay agile, chain those slides into vaults, and hit the "
			+ "high roof beacons.",
			"next": "",
		},
		"echo_info": {
			"speaker": "MIRA CHEN",
			"color": Color(1.0, 0.85, 0.14),
			"text": "Dr. Lena Hart found those traces near Research Wing B right before "
			+ "the Silence locked down the spire.",
			"next": "",
		},
	}
	_dialogue_ui.call("start_dialogue", tree, "root")


func _on_dialogue_finished(last_node: String) -> void:
	if player and not _leaving:
		player.set_physics_process(true)
	if last_node == "run":
		_leave_to_city()


func _build_exterior_balcony(deck_mat: Material, rail_mat: Material) -> void:
	# Rooftop terrace & skyline backdrop right outside the open South doorway
	_add_shell_box(
		"BalconyDeck", Vector3(7.4, 0.24, 3.8), Vector3(0.32, -0.12, 5.0), deck_mat, true
	)
	_add_shell_box(
		"BalconyParapet", Vector3(7.4, 1.05, 0.22), Vector3(0.32, 0.525, 6.8), rail_mat, true
	)
	_add_shell_box("BalconyRailW", Vector3(0.22, 1.05, 3.8), Vector3(-3.3, 0.525, 5.0), rail_mat, true)
	_add_shell_box("BalconyRailE", Vector3(0.22, 1.05, 3.8), Vector3(3.94, 0.525, 5.0), rail_mat, true)
	var strip_mat := StandardMaterial3D.new()
	strip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strip_mat.albedo_color = Color(1.0, 0.72, 0.34)
	strip_mat.emission_enabled = true
	strip_mat.emission = Color(1.0, 0.72, 0.34)
	strip_mat.emission_energy_multiplier = 1.8
	_add_shell_box(
		"BalconyStepGlow", Vector3(1.18, 0.04, 0.14), Vector3(0.32, 0.02, 3.22), strip_mat, false
	)
	var tower_mat := _make_arch_mat(Color(0.18, 0.22, 0.3))
	_add_shell_box(
		"SouthSkyTowerA", Vector3(14.0, 44.0, 10.0), Vector3(-9.0, 10.0, 26.0), tower_mat, false
	)
	_add_shell_box(
		"SouthSkyTowerB", Vector3(12.0, 36.0, 10.0), Vector3(10.0, 7.0, 28.0), tower_mat, false
	)


func _build_hinged_door_leaf() -> void:
	_door_pivot = Node3D.new()
	_door_pivot.name = "EntranceDoorPivot"
	_door_pivot.position = Vector3(0.86, 0.0, 2.98)
	loft_geometry.add_child(_door_pivot)

	var steel_mat := _make_arch_mat(Color(0.2, 0.23, 0.28))
	var panel_mat := _make_arch_mat(Color(0.31, 0.35, 0.42))
	_door_led_mat = StandardMaterial3D.new()
	_door_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_door_led_mat.albedo_color = Color(0.16, 0.88, 1.0)
	_door_led_mat.emission_enabled = true
	_door_led_mat.emission = Color(0.16, 0.88, 1.0)
	_door_led_mat.emission_energy_multiplier = 2.0

	var parts: Array = [
		[Vector3(1.06, 2.24, 0.08), Vector3(-0.54, 1.12, 0.0), steel_mat],
		[Vector3(0.86, 0.88, 0.11), Vector3(-0.54, 1.56, 0.0), panel_mat],
		[Vector3(0.86, 0.72, 0.11), Vector3(-0.54, 0.56, 0.0), panel_mat],
		[Vector3(0.22, 0.05, 0.16), Vector3(-0.88, 1.06, -0.02), steel_mat],
		[Vector3(0.08, 0.22, 0.13), Vector3(-0.96, 1.24, -0.01), _door_led_mat],
	]
	for p: Array in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[0]
		mi.mesh = bm
		mi.position = p[1]
		mi.material_override = p[2]
		_door_pivot.add_child(mi)


func _set_door_open(open_state: bool) -> void:
	_door_open = open_state
	if _door_col:
		_door_col.disabled = open_state
	if _door_led_mat:
		var c: Color = Color(0.2, 1.0, 0.55) if open_state else Color(0.16, 0.88, 1.0)
		_door_led_mat.albedo_color = c
		_door_led_mat.emission = c
	for item: Dictionary in _interactables:
		if str(item["id"]) == "door":
			item["prompt"] = (
				"[E / G / X] Walk Out to Helios"
				if open_state
				else "[E / G / X] Open Door to Helios"
			)
	_last_prompt_id = ""
	if _door_pivot:
		if _door_tween:
			_door_tween.kill()
		var target_y: float = 105.0 if open_state else 0.0
		if DisplayServer.get_name() == "headless":
			_door_pivot.rotation_degrees.y = target_y
		else:
			_door_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_door_tween.tween_property(_door_pivot, "rotation_degrees:y", target_y, 0.5)
	var sm := get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("play_sfx"):
		sm.call("play_sfx", "beacon" if open_state else "ui", -5.0)
	var hud := get_node_or_null("Player/PlayerHUD")
	if hud and hud.has_method("show_lore_card") and open_state:
		hud.call(
			"show_lore_card",
			"Door Unlocked",
			"Walk straight through the doorway or press E, G, or X to head out.",
			4.0
		)


func _leave_to_city() -> void:
	if _leaving:
		return
	_leaving = true
	var sm := get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("play_ui"):
		sm.call("play_ui", "ui", -4.0)
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.advance_campaign(gm.CampaignStage.DEN):
		return
	get_tree().call_deferred("change_scene_to_file", HELIOS_CITY_SCENE)


func _is_modal_active() -> bool:
	var dlg: bool = _dialogue_ui != null and bool(_dialogue_ui.call("is_active"))
	var ws: bool = _workstation_ui != null and bool(_workstation_ui.call("is_active"))
	return dlg or ws


func _heal_player(amount: float) -> void:
	if player and player.get("_health"):
		var hp: Node = player.get("_health")
		if hp.has_method("heal"):
			hp.call("heal", amount)


func _spawn_glb_kit(
	scene: PackedScene, node_name: String, pos: Vector3, rot_y: float, emissive: float
) -> Node3D:
	if not scene:
		return null
	var inst := scene.instantiate() as Node3D
	if not inst:
		return null
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	CelLib.apply_sculta_cel(inst, Color.WHITE, emissive)
	loft_geometry.add_child(inst)
	return inst


func _add_shell_box(
	node_name: String, sz: Vector3, pos: Vector3, mat: Material, add_col: bool
) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.position = pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	if add_col:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		sb.add_child(cs)
	loft_geometry.add_child(sb)
	return sb


func _add_collider(node_name: String, sz: Vector3, pos: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	loft_geometry.add_child(sb)
	return sb
