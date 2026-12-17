extends CanvasLayer

## In-game Pause Menu with working Resume, Respawn, and Settings controls.

@onready var btn_resume: Button = $VBoxContainer/BtnResume
@onready var btn_respawn: Button = $VBoxContainer/BtnRespawn
@onready var btn_quit: Button = $VBoxContainer/BtnQuit
@onready var sens_label: Label = $VBoxContainer/SensLabel
@onready var sens_slider: HSlider = $VBoxContainer/SensSlider
@onready var fov_label: Label = $VBoxContainer/FovLabel
@onready var fov_slider: HSlider = $VBoxContainer/FovSlider
@onready var debug_check: CheckButton = $VBoxContainer/DebugCheck


func _ready() -> void:
	visible = false
	btn_resume.pressed.connect(_on_resume)
	btn_respawn.pressed.connect(_on_respawn)
	btn_quit.pressed.connect(_on_quit)
	sens_slider.value_changed.connect(func(_v: float) -> void: _push_settings())
	fov_slider.value_changed.connect(func(_v: float) -> void: _push_settings())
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


func _load_from_manager() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if not gm:
		return
	sens_slider.set_value_no_signal(gm.mouse_sensitivity_scale)
	fov_slider.set_value_no_signal(gm.base_fov)
	debug_check.set_pressed_no_signal(gm.debug_movement_overlay)
	_refresh_labels()


func _push_settings() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.apply_settings(
			sens_slider.value,
			fov_slider.value,
			gm.invert_camera_y,
			debug_check.button_pressed
		)
	_refresh_labels()


func _refresh_labels() -> void:
	sens_label.text = "Sensitivity: %.2fx" % sens_slider.value
	fov_label.text = "Base FOV: %d" % int(fov_slider.value)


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
