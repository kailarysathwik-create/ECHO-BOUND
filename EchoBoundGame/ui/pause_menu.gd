extends CanvasLayer

## In-game Pause Menu with Resume, Respawn, Camera, and PS4/Xbox Controller Settings.

const LAYOUT_MODES: Array[String] = ["AUTO", "XBOX", "PS4"]

var _layout_idx: int = 0

@onready var btn_resume: Button = $VBoxContainer/BtnResume
@onready var btn_respawn: Button = $VBoxContainer/BtnRespawn
@onready var btn_quit: Button = $VBoxContainer/BtnQuit
@onready var sens_label: Label = $VBoxContainer/SensLabel
@onready var sens_slider: HSlider = $VBoxContainer/SensSlider
@onready var fov_label: Label = $VBoxContainer/FovLabel
@onready var fov_slider: HSlider = $VBoxContainer/FovSlider
@onready var ctrl_layout_btn: Button = $VBoxContainer/CtrlLayoutBtn
@onready var ctrl_sens_label: Label = $VBoxContainer/CtrlSensLabel
@onready var ctrl_sens_slider: HSlider = $VBoxContainer/CtrlSensSlider
@onready var deadzone_label: Label = $VBoxContainer/DeadzoneLabel
@onready var deadzone_slider: HSlider = $VBoxContainer/DeadzoneSlider
@onready var invert_y_check: CheckButton = $VBoxContainer/InvertYCheck
@onready var vibration_check: CheckButton = $VBoxContainer/VibrationCheck
@onready var debug_check: CheckButton = $VBoxContainer/DebugCheck


func _ready() -> void:
	visible = false
	btn_resume.pressed.connect(_on_resume)
	btn_respawn.pressed.connect(_on_respawn)
	btn_quit.pressed.connect(_on_quit)
	ctrl_layout_btn.pressed.connect(_cycle_layout)
	sens_slider.value_changed.connect(func(_v: float) -> void: _push_settings())
	fov_slider.value_changed.connect(func(_v: float) -> void: _push_settings())
	ctrl_sens_slider.value_changed.connect(func(_v: float) -> void: _push_settings())
	deadzone_slider.value_changed.connect(func(_v: float) -> void: _push_settings())
	invert_y_check.toggled.connect(func(_b: bool) -> void: _push_settings())
	vibration_check.toggled.connect(func(_b: bool) -> void: _push_settings())
	debug_check.toggled.connect(func(_b: bool) -> void: _push_settings())


func _set_paused(paused: bool) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.set_paused(paused)
	else:
		get_tree().paused = paused


func show_menu() -> void:
	_load_from_manager()
	visible = true
	_set_paused(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func hide_menu() -> void:
	visible = false
	_set_paused(false)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _cycle_layout() -> void:
	_layout_idx = (_layout_idx + 1) % LAYOUT_MODES.size()
	_push_settings()


func _load_from_manager() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if not gm:
		return
	sens_slider.set_value_no_signal(gm.mouse_sensitivity_scale)
	fov_slider.set_value_no_signal(gm.base_fov)
	ctrl_sens_slider.set_value_no_signal(gm.gamepad_sensitivity_scale)
	deadzone_slider.set_value_no_signal(gm.gamepad_deadzone)
	invert_y_check.set_pressed_no_signal(gm.invert_camera_y)
	vibration_check.set_pressed_no_signal(gm.controller_vibration)
	debug_check.set_pressed_no_signal(gm.debug_movement_overlay)
	var pos: int = LAYOUT_MODES.find(str(gm.controller_layout))
	_layout_idx = pos if pos >= 0 else 0
	_refresh_labels()


func _push_settings() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.apply_settings(
			sens_slider.value,
			fov_slider.value,
			invert_y_check.button_pressed,
			debug_check.button_pressed,
			ctrl_sens_slider.value,
			deadzone_slider.value,
			LAYOUT_MODES[_layout_idx],
			1 if vibration_check.button_pressed else 0,
		)
	_refresh_labels()


func _refresh_labels() -> void:
	sens_label.text = "Mouse Sensitivity: %.2fx" % sens_slider.value
	fov_label.text = "Base FOV: %d" % int(fov_slider.value)
	ctrl_sens_label.text = "Controller Stick Sens: %.2fx" % ctrl_sens_slider.value
	deadzone_label.text = "Controller Deadzone: %.2f" % deadzone_slider.value
	ctrl_layout_btn.text = "Controller Prompts: %s" % LAYOUT_MODES[_layout_idx]


func _on_resume() -> void:
	hide_menu()


func _on_respawn() -> void:
	var hud := get_parent()
	var player := hud.get_parent() as Player if hud else null
	if player:
		player.respawn()
	hide_menu()


func _on_quit() -> void:
	_set_paused(false)
	get_tree().change_scene_to_file("res://ui/MainMenu.tscn")
