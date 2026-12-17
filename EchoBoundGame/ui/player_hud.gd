extends CanvasLayer

## Player HUD managing health/stamina bars, minimap, pause, and toggleable movement telemetry.

var _minimap_frame_counter: int = 0
var _player: Player

@onready var settings_btn: Button = $SettingsBtn
@onready var pause_menu: CanvasLayer = $PauseMenu
@onready var minimap_viewport: SubViewport = $MinimapContainer/SubViewport
@onready var minimap_cam: Camera3D = $MinimapContainer/SubViewport/MinimapCamera
@onready var stamina_bar: ProgressBar = $StaminaBar
@onready var state_label: Label = $StateLabel
@onready var debug_panel: PanelContainer = $MovementDebugPanel
@onready var debug_telemetry_label: Label = $MovementDebugPanel/DebugTelemetryLabel


func _ready() -> void:
	settings_btn.pressed.connect(_on_settings_pressed)
	_player = get_parent() as Player

	if minimap_viewport:
		minimap_viewport.msaa_3d = Viewport.MSAA_DISABLED
		minimap_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		minimap_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.settings_changed.connect(_sync_debug_visibility)
	_sync_debug_visibility()


func _process(_delta: float) -> void:
	if not _player or not is_instance_valid(_player):
		return

	if _player and stamina_bar:
		stamina_bar.max_value = _player.max_parkour_stamina
		stamina_bar.value = _player.parkour_stamina

	var horiz_speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var state_name: String = (
		_player.state_machine.get_current_state_name().to_upper()
		if _player.state_machine
		else "NONE"
	)
	if state_label:
		state_label.text = "%s | %.1f m/s" % [state_name, horiz_speed]

	if debug_panel and debug_panel.visible and debug_telemetry_label:
		_update_debug_panel(state_name, horiz_speed)

	_minimap_frame_counter += 1
	if minimap_cam and minimap_viewport and (_minimap_frame_counter % 4 == 0):
		var interp_pos: Vector3 = _player.get_global_transform_interpolated().origin
		minimap_cam.global_position = interp_pos + Vector3(0.0, 50.0, 0.0)
		minimap_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _update_debug_panel(state_name: String, horiz_speed: float) -> void:
	var sm: StateMachine = _player.state_machine
	var prev_name: String = sm.previous_state.name.to_upper() if sm and sm.previous_state else "-"
	var snap: Dictionary = (
		_player.traversal_detector.get_debug_snapshot()
		if _player.traversal_detector
		else {}
	)
	var lines: PackedStringArray = PackedStringArray([
		"STATE: %s (prev: %s)" % [state_name, prev_name],
		"SPEED: %.2f m/s | VY: %.2f m/s" % [horiz_speed, _player.velocity.y],
		"FLOOR: %s | COYOTE: %s | JUMP_BUF: %s | STAND: %s" % [
			str(_player.is_on_floor()),
			str(_player.has_coyote_time()),
			str(_player.has_jump_buffer()),
			str(snap.get("can_stand", true)),
		],
		"PROBES -> VAULT: %s | LEDGE: %s | WALL: %s" % [
			str(snap.get("vault", "none")),
			str(snap.get("ledge", "none")),
			str(snap.get("wall_run", "none")),
		],
		"STAMINA: %.0f%% | FPS: %d | MOUSE: %s" % [
			_player.parkour_stamina,
			Engine.get_frames_per_second(),
			"LOCKED" if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else "CLICK/DRAG/ARROWS",
		],
		"WASD Move | Shift Sprint | Space Jump | C Crouch/Slide | R Respawn | F3 Debug",
	])
	debug_telemetry_label.text = "\n".join(lines)


func _sync_debug_visibility() -> void:
	if not debug_panel:
		return
	var gm := get_node_or_null("/root/GameManager")
	debug_panel.visible = gm.debug_movement_overlay if gm else true


func _on_settings_pressed() -> void:
	if pause_menu.visible:
		pause_menu.hide_menu()
	else:
		pause_menu.show_menu()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_toggle"):
		var gm := get_node_or_null("/root/GameManager")
		if gm:
			gm.apply_settings(
				gm.mouse_sensitivity_scale,
				gm.base_fov,
				gm.invert_camera_y,
				not gm.debug_movement_overlay
			)
		elif debug_panel:
			debug_panel.visible = not debug_panel.visible
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		if pause_menu.visible:
			pause_menu.hide_menu()
		else:
			pause_menu.show_menu()
		get_viewport().set_input_as_handled()
