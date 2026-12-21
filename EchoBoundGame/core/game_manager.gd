extends Node

## ECHOBOUND Game Manager — global state, persisted mouse/controller settings, InputMap fallback.

signal settings_changed

enum GameState { MAIN_MENU, PLAYING, PAUSED, DIALOGUE, CUTSCENE }

const SETTINGS_PATH: String = "user://settings.cfg"
const SAVE_PATH: String = "user://save.cfg"
const VERTICAL_SLICE_SCENE: String = "res://levels/vertical_slice/VerticalSliceLevel.tscn"
const OPENING_CINEMATIC_SCENE: String = "res://levels/cinematics/OpeningCinematic.tscn"
const INCIDENT_CINEMATIC_SCENE: String = "res://levels/cinematics/IncidentCinematic.tscn"
const RESEARCH_FACILITY_SCENE: String = "res://levels/facility/ResearchFacility.tscn"
const KAI_APARTMENT_SCENE: String = "res://levels/apartment/KaiApartment.tscn"
const MOVEMENT_COURSE_SCENE: String = "res://levels/movement_gym/MovementTestCourse.tscn"

var current_state: GameState = GameState.PLAYING
var has_active_save: bool = false
var saved_scene: String = VERTICAL_SLICE_SCENE
var saved_player_pos: Vector3 = Vector3(10.0, 0.1, -26.0)
var saved_time_hours: float = 6.5
var saved_beacons: PackedInt32Array = PackedInt32Array()
var saved_mission_id: String = ""
var saved_mission_step: int = 0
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


func save_progress(
	scene_path: String,
	player_pos: Vector3,
	time_hours: float,
	beacon_indices: PackedInt32Array = PackedInt32Array(),
	mission_id: String = "",
	mission_step: int = 0,
) -> void:
	saved_scene = scene_path
	saved_player_pos = player_pos
	saved_time_hours = fmod(time_hours, 24.0)
	saved_beacons = beacon_indices
	saved_mission_id = mission_id
	saved_mission_step = maxi(0, mission_step)
	has_active_save = true
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "scene", saved_scene)
	cfg.set_value("progress", "pos", saved_player_pos)
	cfg.set_value("progress", "hour", saved_time_hours)
	cfg.set_value("progress", "beacons", Array(saved_beacons))
	cfg.set_value("progress", "mission_id", saved_mission_id)
	cfg.set_value("progress", "mission_step", saved_mission_step)
	cfg.save(SAVE_PATH)


func _load_save_metadata() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		has_active_save = false
		return
	saved_scene = str(cfg.get_value("progress", "scene", VERTICAL_SLICE_SCENE))
	saved_player_pos = cfg.get_value(
		"progress", "pos", Vector3(10.0, 0.1, -26.0)
	) as Vector3
	saved_time_hours = float(cfg.get_value("progress", "hour", 6.5))
	saved_mission_id = str(cfg.get_value("progress", "mission_id", ""))
	saved_mission_step = int(cfg.get_value("progress", "mission_step", 0))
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
	var dir := DirAccess.open("user://")
	if dir and dir.file_exists("save.cfg"):
		dir.remove("save.cfg")


func start_new_game_opening() -> void:
	clear_progress()
	current_state = GameState.CUTSCENE
	get_tree().change_scene_to_file(OPENING_CINEMATIC_SCENE)


func continue_or_resume() -> void:
	pending_restore_save = has_active_save
	current_state = GameState.PLAYING
	var target: String = saved_scene if has_active_save else VERTICAL_SLICE_SCENE
	if not ResourceLoader.exists(target):
		target = VERTICAL_SLICE_SCENE
	get_tree().change_scene_to_file(target)
