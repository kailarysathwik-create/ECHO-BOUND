extends CanvasLayer

## Customized ECHOBOUND HUD with vital cards, sky clock, minimap frame, lore/interact prompts,
## and live KB + PS4/Xbox Controls & Combinational Controls Sheet.

var _minimap_frame_counter: int = 0
var _player: Player
var _lore_timer: float = 0.0
var _alert_timer: float = 0.0
var _comic_layer: Control
var _comic_cd: float = 0.0

@onready var settings_btn: Button = $SettingsBtn
@onready var controls_btn: Button = $ControlsBtn
@onready var clock_label: Label = $ClockPill/ClockLabel
@onready var beacon_pill: PanelContainer = $BeaconPill
@onready var beacon_label: Label = $BeaconPill/BeaconLabel
@onready var delivery_pill: PanelContainer = $DeliveryPill
@onready var delivery_label: Label = $DeliveryPill/DeliveryLabel
@onready var controls_sheet: PanelContainer = $ControlsSheet
@onready var basic_label: Label = $ControlsSheet/Margin/VBox/Columns/BasicLabel
@onready var combos_label: Label = $ControlsSheet/Margin/VBox/Columns/CombosLabel
@onready var pause_menu: CanvasLayer = $PauseMenu
@onready var minimap_viewport: SubViewport = $MinimapContainer/SubViewport
@onready var minimap_cam: Camera3D = $MinimapContainer/SubViewport/MinimapCamera
@onready var health_bar: ProgressBar = $HealthBar
@onready var hp_text_label: Label = $HpTextLabel
@onready var stamina_bar: ProgressBar = $StaminaBar
@onready var focus_bar: ProgressBar = $FocusBar
@onready var focus_label: Label = $FocusLabel
@onready var res_bar: ProgressBar = $ResonanceBar
@onready var res_label: Label = $ResonanceLabel
@onready var gait_label: Label = $GaitLabel
@onready var state_label: Label = $StateLabel
@onready var debug_panel: PanelContainer = $MovementDebugPanel
@onready var debug_telemetry_label: Label = $MovementDebugPanel/DebugTelemetryLabel
@onready var bt_vignette: ColorRect = $BulletTimeVignette
@onready var damage_vignette: ColorRect = $DamageVignette
@onready var flow_combo_label: Label = $FlowComboLabel
@onready var interact_prompt: PanelContainer = $InteractPrompt
@onready var interact_label: Label = $InteractPrompt/Label
@onready var lore_card: PanelContainer = $LoreCard
@onready var lore_title: Label = $LoreCard/VBox/LoreTitle
@onready var lore_body: Label = $LoreCard/VBox/LoreBody
@onready var alert_banner: PanelContainer = $AlertBanner
@onready var alert_label: Label = $AlertBanner/AlertLabel
@onready var reload_overlay: ColorRect = $ReloadOverlay
@onready var reload_bar: ProgressBar = $ReloadOverlay/CenterBox/ReloadBar


func _ready() -> void:
	add_to_group(&"player_hud")
	settings_btn.pressed.connect(_on_settings_pressed)
	if controls_btn:
		controls_btn.pressed.connect(_toggle_controls_sheet)
	_populate_controls_sheet()
	_player = get_parent() as Player
	_comic_layer = Control.new()
	_comic_layer.name = "ComicCalloutLayer"
	_comic_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_comic_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_comic_layer)
	if controls_sheet:
		move_child(_comic_layer, controls_sheet.get_index())

	if minimap_viewport:
		minimap_viewport.msaa_3d = Viewport.MSAA_DISABLED
		minimap_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		minimap_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if minimap_cam:
		minimap_cam.cull_mask = 1
	var scene_path: String = ""
	if get_tree().current_scene:
		scene_path = get_tree().current_scene.scene_file_path
	if scene_path.ends_with("VerticalSliceLevel.tscn"):
		show_lore_card(
			"CENTRAL CORE — COURIER RUN",
			"Collect the glowing parcel marker, follow the rooftop route, and deliver at the plaza. "
			+ "Middle Mouse grapples to solid structures; Space releases your swing.",
			9.0,
		)

	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.settings_changed.connect(_sync_debug_visibility)
		gm.settings_changed.connect(_populate_controls_sheet)
	_sync_debug_visibility()


func show_interact_prompt(text: String) -> void:
	if interact_prompt and interact_label:
		interact_label.text = text
		interact_prompt.visible = true


func hide_interact_prompt() -> void:
	if interact_prompt:
		interact_prompt.visible = false


func show_alert(msg: String, urgent: bool = true, duration: float = 0.6) -> void:
	if alert_banner and alert_label:
		alert_label.text = msg
		alert_label.modulate = Color(1.0, 0.34, 0.28) if urgent else Color(1.0, 0.82, 0.28)
		alert_banner.visible = true
		_alert_timer = maxf(_alert_timer, duration)
	if urgent:
		var sm := get_node_or_null("/root/SoundManager")
		if sm and sm.has_method("play_sfx"):
			sm.call("play_sfx", "alert", -6.0)


func spawn_comic_callout(word: String, bg_tint: Color = Color(1.0, 0.86, 0.14)) -> void:
	if not _comic_layer or DisplayServer.get_name() == "headless" or _comic_cd > 0.0:
		return
	_comic_cd = 0.22
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = bg_tint
	st.border_width_left = 3
	st.border_width_top = 3
	st.border_width_right = 3
	st.border_width_bottom = 3
	st.border_color = Color(0.02, 0.02, 0.04, 1.0)
	st.shadow_color = Color(0.01, 0.01, 0.03, 0.98)
	st.shadow_size = 1
	st.shadow_offset = Vector2(5, 5)
	st.content_margin_left = 12.0
	st.content_margin_right = 12.0
	st.content_margin_top = 4.0
	st.content_margin_bottom = 4.0
	st.skew = Vector2(-0.18, 0.0)
	box.add_theme_stylebox_override("panel", st)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = word
	lbl.add_theme_color_override("font_color", Color(0.03, 0.03, 0.06, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(1.0, 1.0, 1.0, 1.0))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_font_size_override("font_size", 22)
	var font_res := load("res://assets/fonts/CabinetGrotesk-Extrabold.otf") as Font
	if font_res:
		lbl.add_theme_font_override("font", font_res)
	box.add_child(lbl)

	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	var cx: float = clampf(vp_sz.x * randf_range(0.32, 0.64), 240.0, vp_sz.x - 220.0)
	var cy: float = clampf(vp_sz.y * randf_range(0.24, 0.42), 140.0, vp_sz.y - 200.0)
	box.position = Vector2(cx, cy)
	box.rotation_degrees = randf_range(-10.0, 10.0)
	box.scale = Vector2(0.35, 0.35)
	_comic_layer.add_child(box)

	var tw := box.create_tween()
	tw.set_parallel(true)
	tw.tween_property(box, "scale", Vector2(1.08, 1.08), 0.14).set_trans(Tween.TRANS_BACK)
	tw.tween_property(box, "position:y", cy - 28.0, 0.68)
	tw.chain().tween_property(box, "modulate:a", 0.0, 0.18)
	tw.chain().tween_callback(box.queue_free)


func hide_alert() -> void:
	if alert_banner:
		alert_banner.visible = false


func show_reload(progress: float) -> void:
	if reload_overlay and reload_bar:
		reload_overlay.visible = true
		reload_bar.value = clampf(progress * 100.0, 0.0, 100.0)


func hide_reload() -> void:
	if reload_overlay:
		reload_overlay.visible = false


func show_lore_card(title: String, body: String, duration: float = 5.5) -> void:
	if lore_card and lore_title and lore_body:
		lore_title.text = title
		lore_body.text = body
		lore_card.visible = true
		_lore_timer = duration


func update_beacon_progress(done_count: int, total_count: int) -> void:
	if beacon_pill and beacon_label:
		beacon_pill.visible = total_count > 0
		beacon_label.text = "SKYLINE BEACONS: %d / %d" % [done_count, total_count]
		beacon_label.modulate = (
			Color(0.35, 1.0, 0.72) if done_count >= total_count else Color(0.98, 0.84, 0.36)
		)


func _populate_controls_sheet() -> void:
	var gm := get_node_or_null("/root/GameManager")
	var style: String = gm.resolve_controller_style() if gm else "XBOX"
	var ps: bool = style == "PS4"
	var btn_j: String = "Cross" if ps else "A"
	var btn_s: String = "Circle" if ps else "B"
	var btn_d: String = "Square" if ps else "X"
	var btn_e: String = "Triangle" if ps else "Y"
	var sh_l: String = "L1" if ps else "LB"
	var sh_r: String = "R1" if ps else "RB"
	var tr_l: String = "L2" if ps else "LT"
	var tr_r: String = "R2 / L3" if ps else "RT / L3"
	var menu_b: String = "Share/Touchpad" if ps else "Back/View"

	if basic_label:
		basic_label.text = "\n".join([
			"BASIC CONTROLS (KB + %s)" % ("PS4/PS5" if ps else "XBOX"),
			"--------------------------------",
			"WASD / Left Stick      : Walk (4.6 m/s)",
			"Hold Shift / %s   : Sprint (9.0 m/s)" % tr_r,
			"Mouse / Right Stick    : Free 360 Camera",
			"Space / %s          : Jump / Double Jump / Vault / Mantle" % btn_j,
			"C / %s             : Power Slide (Sprint+Slide)" % btn_s,
			"F / Air %s      : Air Dash (directional burst)" % btn_d,
			"Middle Mouse / D-Pad Right : Grapple Hook / Release",
			"Q,E / %s,%s          : Side Flip / Wall Leap" % [sh_l, sh_r],
			"V / %s                 : Focus Slow-Mo / Zero-G Pulse" % tr_l,
			"G / Ground %s      : Interact" % btn_d,
			"1-5 / %s,D-Pad       : Expressions (Wave..Dance)" % btn_e,
			"T / D-Pad Up           : Advance Day/Night (+2.5h)",
			"Z / X                  : Alt Sprint / Crouch Toggle",
			"Chain leaps, wall rebounds, and vaults smoothly to maintain momentum",
			"H / F1 / %s : Toggle Controls Sheet" % menu_b,
			"B / D-Pad Left         : Echo Pulse Radar Wave",
			"Y                      : Transform Echo Tier (cycle)",
			"F6                     : Preview Move Showcase",
			"Left Ctrl (hold)       : Attune Echo Layer (solidify bridges)",
			"N / M / K              : Echo Tier (Normal / Active / Hyper)",
		])
	if combos_label:
		var pj: String = "Space/%s" % btn_j
		var ps_b: String = "C/%s" % btn_s
		combos_label.text = "\n".join([
			"COMBINATIONAL CONTROLS & HEALTH",
			"--------------------------------",
			"Shift / %s + Move    : Full Sprint + Speed Lines" % tr_r,
			"Sprint + %s (Low Wall): Auto Hurdle / Side Vault" % pj,
			"Sprint + %s             : Power Slide (0.95m gaps)" % ps_b,
			"%s near Ledge (1-2.5m): Ledge Grab & Mantle" % pj,
			"Air + %s                : Double Jump / Corkscrew / Flip" % pj,
			"Air + S + %s            : Back Flip (slow-mo peak)" % pj,
			"Air + A/D or Q/E        : Side Flip / Butterfly Twist",
			"Air + Side Wall         : Brief Wall Run -> Wall Kick / Leap",
			"Air + Ledge Edge        : Grab & Hang (A/D Shimmy, Space/W Pull-Up, C/S Drop)",
			"V                       : Focus Slow-Mo / Zero-G Echo Pulse",
			"Left Ctrl + Bridge      : Cross Translucent Echo Paths",
			"M / K + Sprint          : Surge Sprint (boosted speed)",
			"K + Air Hold Space      : Overpower Hover Glide",
			"K + Air C / %s          : Echo Slam Dive & Shockwave" % btn_s,
			"Low-G + Space / C       : Aim Zero-G Pulse Up / Down",
			"Sprint + Wall + %s  : Directional Wall Rebound" % pj,
			"Wall + no movement      : Wall Slide; move to Wall Run",
			"Narrow beams            : Balance Walk; jump under bars to swing",
			"Grapple                 : Reach, Catch, Swing & Release; Space launches",
			"Vehicle contact         : Street car stops; Kai takes damage",
			"Drop > 9 m/s            : Light impact damage",
			"Drop > 17 m/s           : Stumble & fall damage; >20 locks",
			"Drop > 40 m/s           : Fatal impact / respawn",
		])


func show_delivery_status(
	objective: String,
	step: int,
	total: int,
	distance: float,
	completed: bool,
	cargo_pct: float = -1.0,
) -> void:
	if not delivery_pill or not delivery_label:
		return
	delivery_pill.visible = true
	if completed:
		delivery_label.text = "DELIVERY COMPLETE — ROUTE CLEARED"
		delivery_label.modulate = Color(0.4, 1.0, 0.72)
	else:
		var cargo_tag: String = ("  •  CARGO %d%%" % int(round(cargo_pct))) if cargo_pct >= 0.0 else ""
		delivery_label.text = "DELIVERY %d/%d  •  %s\nWAYPOINT %.0f m%s" % [
			step, total, objective, distance, cargo_tag
		]
		delivery_label.modulate = Color(0.45, 0.92, 1.0)


func _toggle_controls_sheet() -> void:
	if controls_sheet:
		controls_sheet.visible = not controls_sheet.visible


func _process(delta: float) -> void:
	_comic_cd = maxf(0.0, _comic_cd - delta)
	if _lore_timer > 0.0:
		_lore_timer -= delta
		if _lore_timer <= 0.0 and lore_card:
			lore_card.visible = false
	if _alert_timer > 0.0:
		_alert_timer -= delta
		if _alert_timer <= 0.0 and alert_banner:
			alert_banner.visible = false

	if not _player or not is_instance_valid(_player):
		return

	if _player._health and health_bar:
		var hp_cur: float = float(_player._health.current_health)
		var hp_max: float = float(_player._health.max_health)
		health_bar.max_value = hp_max
		health_bar.value = hp_cur
		if hp_text_label:
			hp_text_label.text = "%d" % int(round(hp_cur))
			var pct: float = hp_cur / maxf(hp_max, 1.0)
			hp_text_label.modulate = (
				Color(1.0, 0.36, 0.32) if pct < 0.35
				else (Color(1.0, 0.84, 0.34) if pct < 0.65 else Color(0.62, 1.0, 0.78))
			)

	if stamina_bar:
		stamina_bar.max_value = 100.0
		stamina_bar.value = 100.0 if _player.can_dash else 30.0
	if focus_bar:
		var fm: Node = _player.get_node_or_null("FocusManager")
		if fm:
			focus_bar.max_value = float(fm.get("max_focus"))
			var target_f: float = float(fm.get("current_focus"))
			focus_bar.value = lerpf(focus_bar.value, target_f, 1.0 - exp(-10.0 * delta))
			if focus_label:
				var pct_f: float = target_f / maxf(focus_bar.max_value, 1.0)
				focus_label.modulate = (
					Color(0.32, 1.0, 1.0) if pct_f >= 0.9 else Color(0.16, 0.86, 0.98)
				)
				focus_label.text = "FOCUS %d" % int(round(target_f))
	if res_bar:
		var res_val: float = float(_player.get("resonance"))
		res_bar.max_value = 100.0
		res_bar.value = lerpf(res_bar.value, res_val, 1.0 - exp(-10.0 * delta))
		if res_label:
			var attuned: bool = bool(_player.get("echo_attuned"))
			var low_g: bool = float(_player.get("field_g")) < 0.85
			if attuned:
				res_label.text = "ECHO ON"
				res_label.modulate = Color(0.24, 1.0, 0.90)
			elif low_g:
				res_label.text = "LOW-G"
				res_label.modulate = Color(0.72, 0.86, 1.0)
			elif _player.echo_tier == 2:
				res_label.text = "HYPER [K]"
				res_label.modulate = Color(0.38, 1.0, 0.94)
			elif _player.echo_tier == 1:
				res_label.text = "ACTIVE [M]"
				res_label.modulate = Color(0.18, 0.92, 1.0)
			else:
				res_label.text = "NORMAL [N]"
				res_label.modulate = Color(0.70, 0.82, 0.96)
	if gait_label:
		gait_label.text = "SPRINT" if _player.sprinting else "WALK"

	if damage_vignette:
		damage_vignette.color.a = clampf(_player.damage_flash * 0.42, 0.0, 0.45)

	var horiz_speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var state_name: String = _player.get_state_name()
	if state_label:
		var bt_tag: String = (
			" • BT %.2fx" % Engine.time_scale if _player.bt_intensity > 0.15 else ""
		)
		state_label.text = "%s • %.1f m/s%s" % [state_name, horiz_speed, bt_tag]

	if bt_vignette:
		bt_vignette.color.a = clampf(_player.bt_intensity * 0.16, 0.0, 0.20)

	if flow_combo_label:
		if _player.combo_timer > 0.0 and not _player.combo_label.is_empty():
			flow_combo_label.modulate.a = clampf(_player.combo_timer, 0.0, 1.0)
			flow_combo_label.text = "%s x%d" % [_player.combo_label, _player.combo_count]
		elif _player.bt_intensity > 0.2:
			flow_combo_label.modulate.a = 1.0
			flow_combo_label.text = "BULLET TIME %.2fx" % Engine.time_scale
		else:
			flow_combo_label.text = ""

	if clock_label:
		var cycle_nodes := get_tree().get_nodes_in_group(&"day_night_cycle")
		var cur_sc := get_tree().current_scene
		var sc_path: String = cur_sc.scene_file_path if cur_sc else ""
		var in_lab: bool = (
			sc_path.ends_with("ResearchFacility.tscn")
			or get_tree().root.find_child("EchoCoreReactor", true, false) != null
		)
		var in_apt: bool = (
			sc_path.ends_with("KaiApartment.tscn")
			or get_tree().root.find_child("WindowGlassCollider", true, false) != null
		)
		if not cycle_nodes.is_empty() and cycle_nodes[0].has_method("get_clock_text"):
			clock_label.text = "%s | T: TIME" % cycle_nodes[0].get_clock_text()
		elif in_lab:
			clock_label.text = "SECTOR-07 LAB | G: INSPECT"
		elif in_apt:
			clock_label.text = "KAI'S LOFT | B: ECHO PULSE"
		else:
			clock_label.text = "TRAINING ROOFTOP | H: HELP"

	if debug_panel and debug_panel.visible and debug_telemetry_label:
		_update_debug_panel(state_name, horiz_speed)

	_minimap_frame_counter += 1
	if minimap_cam and minimap_viewport and (_minimap_frame_counter % 4 == 0):
		var interp_pos: Vector3 = _player.get_global_transform_interpolated().origin
		minimap_cam.global_position = interp_pos + Vector3(0.0, 50.0, 0.0)
		minimap_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _update_debug_panel(state_name: String, horiz_speed: float) -> void:
	var clip_name: String = _player.get_clip_name()
	if clip_name.is_empty():
		clip_name = "-"
	var cam_mode: String = (
		"FREE LOOK (ESC PAUSE)"
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		else "CLICK GAME / RMB DRAG"
	)
	var hp_now: int = int(round(_player._health.current_health)) if _player._health else 100
	var hp_max: int = int(round(_player._health.max_health)) if _player._health else 100
	var lines: PackedStringArray = PackedStringArray([
		"STATE: %s | CLIP: %s | HP: %d/%d | STRAFE: %s" % [
			state_name,
			clip_name,
			hp_now,
			hp_max,
			"ON" if _player.strafing else "OFF",
		],
		"SPEED: %.2f m/s | VY: %.2f m/s | FLOOR: %s" % [
			horiz_speed,
			_player.velocity.y,
			str(_player.is_on_floor()),
		],
		"FLIPS: %d/1 | AIR_DASH: %s | BT: %.2fx | COMBO: x%d" % [
			_player.flips,
			"READY" if _player.can_dash else "USED",
			Engine.time_scale,
			_player.combo_count,
		],
		"FPS: %d | CAMERA: %s" % [Engine.get_frames_per_second(), cam_mode],
		"WASD Walk | Shift Sprint | Space Vault/Climb/Leap | F Air Dash | G Interact | H Sheet",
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
	if event.is_action_pressed("pk_controls"):
		_toggle_controls_sheet()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("debug_toggle"):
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
