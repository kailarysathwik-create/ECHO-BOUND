extends Node

## ECHOBOUND Game Manager — global state, runtime settings, and fallback InputMap.

signal settings_changed

enum GameState { MAIN_MENU, PLAYING, PAUSED, DIALOGUE, CUTSCENE }

var current_state: GameState = GameState.PLAYING
var mouse_sensitivity_scale: float = 1.0
var base_fov: float = 75.0
var invert_camera_y: bool = false
var debug_movement_overlay: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	sens_scale: float, fov_val: float, invert_y: bool, debug_hud: bool
) -> void:
	mouse_sensitivity_scale = clampf(sens_scale, 0.25, 3.0)
	base_fov = clampf(fov_val, 60.0, 100.0)
	invert_camera_y = invert_y
	debug_movement_overlay = debug_hud
	settings_changed.emit()
