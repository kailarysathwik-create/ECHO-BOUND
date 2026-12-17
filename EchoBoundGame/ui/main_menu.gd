extends Control

## ECHOBOUND Main Menu with playable Movement Test Course, Vertical Slice City, and Settings.

@onready var menu_box: VBoxContainer = $VBoxContainer
@onready var btn_course: Button = $VBoxContainer/BtnMovementCourse
@onready var btn_city: Button = $VBoxContainer/BtnVerticalSlice
@onready var btn_settings: Button = $VBoxContainer/BtnSettings
@onready var btn_quit: Button = $VBoxContainer/BtnQuit

@onready var settings_panel: PanelContainer = $SettingsPanel
@onready var sens_label: Label = $SettingsPanel/VBox/SensLabel
@onready var sens_slider: HSlider = $SettingsPanel/VBox/SensSlider
@onready var fov_label: Label = $SettingsPanel/VBox/FovLabel
@onready var fov_slider: HSlider = $SettingsPanel/VBox/FovSlider
@onready var invert_check: CheckButton = $SettingsPanel/VBox/InvertYCheck
@onready var debug_check: CheckButton = $SettingsPanel/VBox/DebugHudCheck
@onready var btn_back: Button = $SettingsPanel/VBox/BtnBack


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	settings_panel.visible = false
	btn_course.pressed.connect(_on_movement_course)
	btn_city.pressed.connect(_on_vertical_slice)
	btn_settings.pressed.connect(_on_open_settings)
	btn_quit.pressed.connect(_on_quit)
	btn_back.pressed.connect(_on_close_settings)

	sens_slider.value_changed.connect(func(_v: float) -> void: _push_settings())
	fov_slider.value_changed.connect(func(_v: float) -> void: _push_settings())
	invert_check.toggled.connect(func(_b: bool) -> void: _push_settings())
	debug_check.toggled.connect(func(_b: bool) -> void: _push_settings())
	_load_from_manager()


func _load_from_manager() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if not gm:
		return
	sens_slider.set_value_no_signal(gm.mouse_sensitivity_scale)
	fov_slider.set_value_no_signal(gm.base_fov)
	invert_check.set_pressed_no_signal(gm.invert_camera_y)
	debug_check.set_pressed_no_signal(gm.debug_movement_overlay)
	_refresh_labels()


func _push_settings() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.apply_settings(
			sens_slider.value,
			fov_slider.value,
			invert_check.button_pressed,
			debug_check.button_pressed
		)
	_refresh_labels()


func _refresh_labels() -> void:
	sens_label.text = "Camera Sensitivity: %.2fx" % sens_slider.value
	fov_label.text = "Field of View: %d deg" % int(fov_slider.value)


func _on_movement_course() -> void:
	get_tree().change_scene_to_file("res://levels/movement_gym/MovementTestCourse.tscn")


func _on_vertical_slice() -> void:
	get_tree().change_scene_to_file("res://levels/vertical_slice/VerticalSliceLevel.tscn")


func _on_open_settings() -> void:
	_load_from_manager()
	menu_box.visible = false
	settings_panel.visible = true


func _on_close_settings() -> void:
	settings_panel.visible = false
	menu_box.visible = true


func _on_quit() -> void:
	get_tree().quit()
