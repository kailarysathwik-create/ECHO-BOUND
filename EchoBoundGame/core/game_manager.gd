extends Node

## ECHOBOUND Game Manager — global state, persisted mouse/controller settings, InputMap fallback.

signal settings_changed

enum GameState { MAIN_MENU, PLAYING, PAUSED, DIALOGUE, CUTSCENE }
enum CampaignStage { NONE, DEN, TRAINING, OPENING, CITY, INCIDENT, FACILITY, EPILOGUE, FREE_ROAM }

const SETTINGS_PATH: String = "user://settings.cfg"
const SAVE_PATH: String = "user://save.cfg"
const SLOT_COUNT: int = 3
const VERTICAL_SLICE_SCENE: String = "res://levels/vertical_slice/VerticalSliceLevel.tscn"
const OPENING_CINEMATIC_SCENE: String = "res://levels/cinematics/OpeningCinematic.tscn"
const INCIDENT_CINEMATIC_SCENE: String = "res://levels/cinematics/IncidentCinematic.tscn"
const RESEARCH_FACILITY_SCENE: String = "res://levels/facility/ResearchFacility.tscn"
const KAI_APARTMENT_SCENE: String = "res://levels/apartment/KaiApartment.tscn"
const MOVEMENT_COURSE_SCENE: String = "res://levels/movement_gym/MovementTestCourse.tscn"
const EPILOGUE_SCENE: String = "res://levels/cinematics/CampaignEpilogue.tscn"

const CAMPAIGN_SCENES: Dictionary = {
	CampaignStage.DEN: KAI_APARTMENT_SCENE,
	CampaignStage.TRAINING: MOVEMENT_COURSE_SCENE,
	CampaignStage.OPENING: OPENING_CINEMATIC_SCENE,
	CampaignStage.CITY: VERTICAL_SLICE_SCENE,
	CampaignStage.INCIDENT: INCIDENT_CINEMATIC_SCENE,
	CampaignStage.FACILITY: RESEARCH_FACILITY_SCENE,
	CampaignStage.EPILOGUE: EPILOGUE_SCENE,
	CampaignStage.FREE_ROAM: VERTICAL_SLICE_SCENE,
}
const CAMPAIGN_TITLES: Dictionary = {
	CampaignStage.DEN: "Prologue / Kai's Loft",
	CampaignStage.TRAINING: "Parkour Training",
	CampaignStage.OPENING: "Act I / Daybreak",
	CampaignStage.CITY: "Act II / Helios City",
	CampaignStage.INCIDENT: "Act III / Incident",
	CampaignStage.FACILITY: "Act III / Sector-07",
	CampaignStage.EPILOGUE: "Epilogue",
	CampaignStage.FREE_ROAM: "Helios Free Roam",
}
const STAGE_SPAWNS: Dictionary = {
	CampaignStage.DEN: Vector3(0.4, 0.05, 2.0),
	CampaignStage.TRAINING: Vector3(0.0, 0.05, 4.0),
	CampaignStage.CITY: Vector3(10.0, 0.1, -26.0),
	CampaignStage.FACILITY: Vector3(0.0, 0.05, 22.0),
	CampaignStage.FREE_ROAM: Vector3(10.0, 0.1, -26.0),
}

var current_state: GameState = GameState.PLAYING
var campaign_stage: CampaignStage = CampaignStage.NONE
var saved_campaign_stage: CampaignStage = CampaignStage.NONE
var free_roam_only: bool = false
var chapter_session: bool = false
var has_active_save: bool = false
var saved_scene: String = VERTICAL_SLICE_SCENE
var saved_player_pos: Vector3 = Vector3(10.0, 0.1, -26.0)
var saved_time_hours: float = 6.5
var saved_beacons: PackedInt32Array = PackedInt32Array()
var saved_mission_id: String = ""
var saved_mission_step: int = 0
var saved_credits: int = 180
var saved_deliveries: int = 0
var saved_health: float = 100.0
var saved_best_times: Dictionary = {}
var saved_unlocked_gear: PackedStringArray = PackedStringArray()
var active_slot: int = 0
var pending_restore_save: bool = false
var mouse_sensitivity_scale: float = 1.0
var base_fov: float = 75.0
var invert_camera_y: bool = false
var debug_movement_overlay: bool = false
var gamepad_sensitivity_scale: float = 1.4
var gamepad_deadzone: float = 0.15
var controller_layout: String = "AUTO"
var controller_vibration: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_settings()
	_load_save_metadata()
	_setup_inputs()


func _setup_inputs() -> void:
	var key_actions: Dictionary = {
		"move_forward": KEY_W,
		"move_back": KEY_S,
		"move_left": KEY_A,
		"move_right": KEY_D,
		"jump": KEY_SPACE,
		"sprint": KEY_SHIFT,
		"crouch": KEY_C,
		"look_left": KEY_LEFT,
		"look_right": KEY_RIGHT,
		"look_up": KEY_UP,
		"look_down": KEY_DOWN,
		"debug_toggle": KEY_F3,
		"respawn": KEY_R,
	}
	for action: String in key_actions:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var key := InputEventKey.new()
			key.physical_keycode = key_actions[action]
			InputMap.action_add_event(action, key)


func set_paused(paused: bool) -> void:
	current_state = GameState.PAUSED if paused else GameState.PLAYING
	get_tree().paused = paused


func toggle_pause() -> void:
	set_paused(current_state != GameState.PAUSED)


func apply_settings(
	sens_scale: float,
	fov_val: float,
	invert_y: bool,
	debug_hud: bool,
	gp_sens: float = -1.0,
	gp_deadzone: float = -1.0,
	ctrl_layout: String = "",
	vibration: int = -1,
) -> void:
	mouse_sensitivity_scale = clampf(sens_scale, 0.25, 3.0)
	base_fov = clampf(fov_val, 60.0, 100.0)
	invert_camera_y = invert_y
	debug_movement_overlay = debug_hud
	if gp_sens > 0.0:
		gamepad_sensitivity_scale = clampf(gp_sens, 0.4, 3.5)
	if gp_deadzone >= 0.0:
		gamepad_deadzone = clampf(gp_deadzone, 0.05, 0.45)
	if not ctrl_layout.is_empty():
		controller_layout = ctrl_layout
	if vibration >= 0:
		controller_vibration = vibration > 0
	_save_settings()
	settings_changed.emit()


func resolve_controller_style() -> String:
	if controller_layout == "XBOX" or controller_layout == "PS4":
		return controller_layout
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var jname: String = Input.get_joy_name(pads[0]).to_lower()
		if (
			"ps" in jname
			or "sony" in jname
			or "dualshock" in jname
			or "dualsense" in jname
		):
			return "PS4"
	return "XBOX"


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	mouse_sensitivity_scale = float(cfg.get_value("controls", "mouse_sens", 1.0))
	base_fov = float(cfg.get_value("camera", "base_fov", 75.0))
	invert_camera_y = bool(cfg.get_value("controls", "invert_y", false))
	debug_movement_overlay = bool(cfg.get_value("hud", "debug_overlay", false))
	gamepad_sensitivity_scale = float(cfg.get_value("gamepad", "sens", 1.4))
	gamepad_deadzone = float(cfg.get_value("gamepad", "deadzone", 0.15))
	controller_layout = str(cfg.get_value("gamepad", "layout", "AUTO"))
	controller_vibration = bool(cfg.get_value("gamepad", "vibration", true))


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "mouse_sens", mouse_sensitivity_scale)
	cfg.set_value("camera", "base_fov", base_fov)
	cfg.set_value("controls", "invert_y", invert_camera_y)
	cfg.set_value("hud", "debug_overlay", debug_movement_overlay)
	cfg.set_value("gamepad", "sens", gamepad_sensitivity_scale)
	cfg.set_value("gamepad", "deadzone", gamepad_deadzone)
	cfg.set_value("gamepad", "layout", controller_layout)
	cfg.set_value("gamepad", "vibration", controller_vibration)
	cfg.save(SETTINGS_PATH)


func has_save_data() -> bool:
	return has_active_save


func get_campaign_title(stage: CampaignStage) -> String:
	return str(CAMPAIGN_TITLES.get(stage, "Helios City"))


func _slot_path(slot_idx: int) -> String:
	var clamped: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	return SAVE_PATH if clamped == 0 else ("user://save_slot_%d.cfg" % clamped)


func set_active_slot(slot_idx: int) -> void:
	active_slot = clampi(slot_idx, 0, SLOT_COUNT - 1)
	_load_save_metadata()


func get_slot_summary(slot_idx: int) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(_slot_path(slot_idx)) != OK:
		return {"empty": true, "slot": slot_idx, "stage": "Empty", "deliveries": 0, "credits": 180}
	var st_num: int = int(cfg.get_value("progress", "campaign_stage", 0))
	var st_enum: CampaignStage = (
		st_num as CampaignStage if CAMPAIGN_SCENES.has(st_num) else CampaignStage.NONE
	)
	return {
		"empty": false,
		"slot": slot_idx,
		"stage": get_campaign_title(st_enum),
		"deliveries": int(cfg.get_value("progress", "deliveries", 0)),
		"credits": int(cfg.get_value("progress", "credits", 180)),
	}


func get_courier_rank() -> String:
	if saved_deliveries >= 10:
		return "HELIOS LEGEND"
	if saved_deliveries >= 6:
		return "ECHO STRIDER"
	if saved_deliveries >= 3:
		return "SKYLINE COURIER"
	return "ROOKIE RUNNER"


func _refresh_gear_unlocks() -> void:
	var unlocked: Array[String] = ["Standard Courier Rig"]
	if saved_deliveries >= 1:
		unlocked.append("Echo Stabilizer Gloves")
	if saved_deliveries >= 3:
		unlocked.append("Maglev Dampener Boots")
	if saved_deliveries >= 6:
		unlocked.append("Resonance Overclock Pack")
	saved_unlocked_gear = PackedStringArray(unlocked)


func save_progress(
	scene_path: String,
	player_pos: Vector3,
	time_hours: float,
	beacon_indices: PackedInt32Array = PackedInt32Array(),
	mission_id: String = "",
	mission_step: int = 0,
) -> void:
	# Standalone chapter selection leaves an existing campaign checkpoint intact.
	if chapter_session or (
		campaign_stage == CampaignStage.NONE and saved_campaign_stage != CampaignStage.NONE
	):
		return
	var same_scene: bool = has_active_save and saved_scene == scene_path
	if same_scene and mission_id.is_empty():
		mission_id = saved_mission_id
		mission_step = saved_mission_step
	if same_scene and beacon_indices.is_empty():
		beacon_indices = saved_beacons
	saved_scene = scene_path
	saved_player_pos = player_pos
	saved_time_hours = fmod(time_hours, 24.0)
	saved_beacons = beacon_indices
	saved_mission_id = mission_id
	saved_mission_step = maxi(0, mission_step)
	saved_campaign_stage = campaign_stage
	has_active_save = true
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "scene", saved_scene)
	cfg.set_value("progress", "pos", saved_player_pos)
	cfg.set_value("progress", "hour", saved_time_hours)
	cfg.set_value("progress", "beacons", Array(saved_beacons))
	cfg.set_value("progress", "mission_id", saved_mission_id)
	cfg.set_value("progress", "mission_step", saved_mission_step)
	cfg.set_value("progress", "campaign_stage", int(saved_campaign_stage))
	cfg.set_value("progress", "credits", saved_credits)
	cfg.set_value("progress", "deliveries", saved_deliveries)
	cfg.set_value("progress", "health", saved_health)
	cfg.set_value("progress", "best_times", saved_best_times)
	_refresh_gear_unlocks()
	cfg.set_value("progress", "gear", Array(saved_unlocked_gear))
	cfg.save(_slot_path(active_slot))


func record_delivery_completion(
	credits_reward: int, contract_title: String = "", elapsed_sec: float = 0.0
) -> void:
	saved_credits += maxi(0, credits_reward)
	saved_deliveries += 1
	if not contract_title.is_empty() and elapsed_sec > 0.1:
		var prev_best: float = float(saved_best_times.get(contract_title, 0.0))
		if prev_best <= 0.01 or elapsed_sec < prev_best:
			saved_best_times[contract_title] = elapsed_sec
	_refresh_gear_unlocks()
	if has_active_save:
		save_progress(
			saved_scene, saved_player_pos, saved_time_hours,
			saved_beacons, saved_mission_id, saved_mission_step,
		)


func _load_save_metadata() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_slot_path(active_slot)) != OK:
		has_active_save = false
		saved_campaign_stage = CampaignStage.NONE
		saved_credits = 180
		saved_deliveries = 0
		saved_health = 100.0
		saved_best_times = {}
		_refresh_gear_unlocks()
		return
	saved_scene = str(cfg.get_value("progress", "scene", VERTICAL_SLICE_SCENE))
	saved_player_pos = cfg.get_value(
		"progress", "pos", Vector3(10.0, 0.1, -26.0)
	) as Vector3
	saved_time_hours = float(cfg.get_value("progress", "hour", 6.5))
	saved_mission_id = str(cfg.get_value("progress", "mission_id", ""))
	saved_mission_step = int(cfg.get_value("progress", "mission_step", 0))
	saved_credits = int(cfg.get_value("progress", "credits", 180))
	saved_deliveries = int(cfg.get_value("progress", "deliveries", 0))
	saved_health = clampf(float(cfg.get_value("progress", "health", 100.0)), 1.0, 100.0)
	var bt_raw: Variant = cfg.get_value("progress", "best_times", {})
	saved_best_times = bt_raw as Dictionary if bt_raw is Dictionary else {}
	_refresh_gear_unlocks()
	var stage_number: int = int(cfg.get_value("progress", "campaign_stage", 0))
	saved_campaign_stage = (
		stage_number as CampaignStage
		if CAMPAIGN_SCENES.has(stage_number) else CampaignStage.NONE
	)
	var arr: Array = cfg.get_value("progress", "beacons", []) as Array
	saved_beacons.clear()
	for v in arr:
		saved_beacons.append(int(v))
	has_active_save = true


func clear_progress() -> void:
	has_active_save = false
	pending_restore_save = false
	saved_scene = VERTICAL_SLICE_SCENE
	saved_player_pos = Vector3(10.0, 0.1, -26.0)
	saved_time_hours = 6.5
	saved_beacons.clear()
	saved_mission_id = ""
	saved_mission_step = 0
	saved_credits = 180
	saved_deliveries = 0
	saved_health = 100.0
	saved_best_times = {}
	_refresh_gear_unlocks()
	campaign_stage = CampaignStage.NONE
	saved_campaign_stage = CampaignStage.NONE
	free_roam_only = false
	chapter_session = false
	var dir := DirAccess.open("user://")
	var fname: String = _slot_path(active_slot).get_file()
	if dir and dir.file_exists(fname):
		dir.remove(fname)


func start_new_game_opening() -> void:
	clear_progress()
	_enter_campaign_stage(CampaignStage.DEN)


func is_campaign_stage(stage: CampaignStage) -> bool:
	return campaign_stage == stage


func advance_campaign(expected: CampaignStage) -> bool:
	if campaign_stage != expected:
		return false
	var next_stage: CampaignStage
	match expected:
		CampaignStage.DEN:
			next_stage = CampaignStage.TRAINING
		CampaignStage.TRAINING:
			next_stage = CampaignStage.OPENING
		CampaignStage.OPENING:
			next_stage = CampaignStage.CITY
		CampaignStage.CITY:
			next_stage = CampaignStage.INCIDENT
		CampaignStage.INCIDENT:
			next_stage = CampaignStage.FACILITY
		CampaignStage.FACILITY:
			next_stage = CampaignStage.EPILOGUE
		CampaignStage.EPILOGUE:
			next_stage = CampaignStage.FREE_ROAM
		_:
			return false
	_enter_campaign_stage(next_stage)
	return true


func _enter_campaign_stage(stage: CampaignStage) -> void:
	campaign_stage = stage
	free_roam_only = stage == CampaignStage.FREE_ROAM
	var scene_path: String = CAMPAIGN_SCENES[stage]
	# A new chapter starts with its own checkpoint and mission data.
	if not chapter_session:
		has_active_save = false
		save_progress(scene_path, STAGE_SPAWNS.get(stage, Vector3.ZERO), 20.0)
	pending_restore_save = false
	current_state = (
		GameState.CUTSCENE if stage in [CampaignStage.OPENING, CampaignStage.INCIDENT]
		else GameState.PLAYING
	)
	get_tree().call_deferred("change_scene_to_file", scene_path)


func start_campaign_chapter(scene_path: String) -> void:
	for stage: int in CAMPAIGN_SCENES:
		if stage != CampaignStage.FREE_ROAM and CAMPAIGN_SCENES[stage] == scene_path:
			# Chapter selection follows the story while keeping the existing save intact.
			chapter_session = true
			_enter_campaign_stage(stage as CampaignStage)
			return


func start_standalone(scene_path: String, free_roam: bool = false) -> void:
	campaign_stage = CampaignStage.NONE
	chapter_session = true
	free_roam_only = free_roam
	pending_restore_save = false
	current_state = (
		GameState.CUTSCENE if scene_path in [OPENING_CINEMATIC_SCENE, INCIDENT_CINEMATIC_SCENE]
		else GameState.PLAYING
	)
	get_tree().call_deferred("change_scene_to_file", scene_path)


func continue_or_resume() -> void:
	_load_save_metadata()
	chapter_session = false
	campaign_stage = saved_campaign_stage
	free_roam_only = campaign_stage == CampaignStage.FREE_ROAM
	pending_restore_save = has_active_save
	current_state = GameState.PLAYING
	if not has_active_save:
		start_new_game_opening()
		return
	var target: String = saved_scene
	if not ResourceLoader.exists(target):
		target = VERTICAL_SLICE_SCENE
	get_tree().change_scene_to_file(target)
