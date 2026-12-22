extends Control
## ECHOBOUND Stylized Main Menu with live 3D sunset rooftop backdrop, diagonal frost sidebar,
## save-aware Continue, Phase D Opening Cinematic New Game, Chapter Load, Settings, and Extras.

const VERTICAL_SLICE_SCENE := "res://levels/vertical_slice/VerticalSliceLevel.tscn"
const MOVEMENT_COURSE_SCENE := "res://levels/movement_gym/MovementTestCourse.tscn"
const OPENING_CINEMATIC_SCENE := "res://levels/cinematics/OpeningCinematic.tscn"
const INCIDENT_CINEMATIC_SCENE := "res://levels/cinematics/IncidentCinematic.tscn"
const KAI_APARTMENT_SCENE := "res://levels/apartment/KaiApartment.tscn"
const MenuGlyphScript := preload("res://ui/menu_glyph.gd")
const FONT_CHILLAX_BOLD := preload("res://assets/fonts/Chillax-Bold.otf")
const FONT_CABINET := preload("res://assets/fonts/CabinetGrotesk-Extrabold.otf")

var _nav_buttons: Array[Button] = []
var _slot_buttons: Array[Button] = []
var _glyphs: Dictionary = {}

@onready var menu_box: VBoxContainer = $VBoxContainer
@onready var btn_continue: Button = $VBoxContainer/BtnContinue
@onready var btn_new_game: Button = $VBoxContainer/BtnNewGame
@onready var btn_load_game: Button = $VBoxContainer/BtnLoadGame
@onready var btn_settings: Button = $VBoxContainer/BtnSettings
@onready var btn_extras: Button = $VBoxContainer/BtnExtras
@onready var btn_quit: Button = $VBoxContainer/BtnQuit

@onready var load_panel: PanelContainer = $LoadGamePanel
@onready var save_summary_label: Label = $LoadGamePanel/Margin/VBox/SaveSummaryLabel
@onready var btn_vertical_slice: Button = $LoadGamePanel/Margin/VBox/BtnVerticalSlice
@onready var btn_opening: Button = $LoadGamePanel/Margin/VBox/BtnOpeningCinematic
@onready var btn_phase_e: Button = $LoadGamePanel/Margin/VBox/BtnPhaseEFacility
@onready var btn_phase_f: Button = $LoadGamePanel/Margin/VBox/BtnPhaseFApartment
@onready var btn_course: Button = $LoadGamePanel/Margin/VBox/BtnMovementCourse
@onready var btn_free_roam: Button = $LoadGamePanel/Margin/VBox/BtnFreeRoam
@onready var btn_load_back: Button = $LoadGamePanel/Margin/VBox/BtnLoadBack

@onready var settings_panel: PanelContainer = $SettingsPanel
@onready var sens_label: Label = $SettingsPanel/Margin/VBox/SensLabel
@onready var sens_slider: HSlider = $SettingsPanel/Margin/VBox/SensSlider
@onready var fov_label: Label = $SettingsPanel/Margin/VBox/FovLabel
@onready var fov_slider: HSlider = $SettingsPanel/Margin/VBox/FovSlider
@onready var ctrl_layout_btn: Button = $SettingsPanel/Margin/VBox/CtrlLayoutBtn
@onready var ctrl_sens_label: Label = $SettingsPanel/Margin/VBox/CtrlSensLabel
@onready var ctrl_sens_slider: HSlider = $SettingsPanel/Margin/VBox/CtrlSensSlider
@onready var deadzone_label: Label = $SettingsPanel/Margin/VBox/DeadzoneLabel
@onready var deadzone_slider: HSlider = $SettingsPanel/Margin/VBox/DeadzoneSlider
@onready var vib_check: CheckButton = $SettingsPanel/Margin/VBox/VibrationCheck
@onready var invert_check: CheckButton = $SettingsPanel/Margin/VBox/InvertYCheck
@onready var debug_check: CheckButton = $SettingsPanel/Margin/VBox/DebugHudCheck
@onready var btn_back: Button = $SettingsPanel/Margin/VBox/BtnBack

@onready var extras_panel: PanelContainer = $ExtrasPanel
@onready var extras_body: Label = $ExtrasPanel/Margin/VBox/ExtrasScroll/ExtrasBody
@onready var btn_tab_controls: Button = $ExtrasPanel/Margin/VBox/Tabs/BtnTabControls
@onready var btn_tab_lore: Button = $ExtrasPanel/Margin/VBox/Tabs/BtnTabLore
@onready var btn_tab_credits: Button = $ExtrasPanel/Margin/VBox/Tabs/BtnTabCredits
@onready var btn_extras_back: Button = $ExtrasPanel/Margin/VBox/BtnExtrasBack


func _ready() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.current_state = gm.GameState.MAIN_MENU
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_close_all_drawers()
	_nav_buttons = [
		btn_continue, btn_new_game, btn_load_game,
		btn_settings, btn_extras, btn_quit,
	]
	_setup_nav_glyphs()

	btn_continue.pressed.connect(_on_continue)
	btn_new_game.pressed.connect(_on_new_game)
	btn_load_game.pressed.connect(func() -> void: _open_drawer(load_panel, btn_phase_f))
	btn_settings.pressed.connect(func() -> void:
		_load_from_manager()
		_open_drawer(settings_panel, btn_back)
	)
	btn_extras.pressed.connect(func() -> void:
		_show_extras_tab("controls")
		_open_drawer(extras_panel, btn_extras_back)
	)
	btn_quit.pressed.connect(_on_quit)

	btn_vertical_slice.pressed.connect(_on_vertical_slice)
	btn_opening.pressed.connect(func() -> void: _start_chapter(OPENING_CINEMATIC_SCENE))
	if btn_phase_e:
		btn_phase_e.pressed.connect(_on_phase_e_facility)
	if btn_phase_f:
		btn_phase_f.pressed.connect(_on_phase_f_apartment)
	btn_course.pressed.connect(_on_movement_course)
	btn_free_roam.pressed.connect(func() -> void: _start_chapter(VERTICAL_SLICE_SCENE, true))
	for btn: Button in _nav_buttons:
		btn.add_theme_font_override("font", FONT_CHILLAX_BOLD)
	btn_load_back.pressed.connect(_close_all_drawers)
	btn_back.pressed.connect(_close_all_drawers)
	btn_extras_back.pressed.connect(_close_all_drawers)

	btn_tab_controls.pressed.connect(func() -> void: _show_extras_tab("controls"))
	btn_tab_lore.pressed.connect(func() -> void: _show_extras_tab("lore"))
	btn_tab_credits.pressed.connect(func() -> void: _show_extras_tab("credits"))

	ctrl_layout_btn.pressed.connect(_on_cycle_ctrl_layout)
	sens_slider.value_changed.connect(func(_v: float) -> void: _push_settings())
	fov_slider.value_changed.connect(func(_v: float) -> void: _push_settings())
	ctrl_sens_slider.value_changed.connect(func(_v: float) -> void: _push_settings())
	deadzone_slider.value_changed.connect(func(_v: float) -> void: _push_settings())
	vib_check.toggled.connect(func(_b: bool) -> void: _push_settings())
	invert_check.toggled.connect(func(_b: bool) -> void: _push_settings())
	debug_check.toggled.connect(func(_b: bool) -> void: _push_settings())

	_load_from_manager()
	_setup_slot_selector()
	_refresh_save_summary()
	if DisplayServer.get_name() != "headless":
		btn_continue.call_deferred("grab_focus")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if load_panel.visible or settings_panel.visible or extras_panel.visible:
			_close_all_drawers()
			get_viewport().set_input_as_handled()


func _setup_nav_glyphs() -> void:
	var glyph_map: Dictionary = {
		btn_continue: "play",
		btn_new_game: "plus",
		btn_load_game: "folder",
		btn_settings: "gear",
		btn_extras: "layers",
		btn_quit: "power",
	}
	for b: Button in _nav_buttons:
		var g := MenuGlyphScript.new()
		g.glyph = str(glyph_map.get(b, "play"))
		g.position = Vector2(16.0, 12.0)
		g.size = Vector2(22.0, 22.0)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(g)
		_glyphs[b] = g
		b.mouse_entered.connect(func() -> void: b.grab_focus())
		b.focus_entered.connect(func() -> void: _sync_glyph_tints(b))
		b.focus_exited.connect(func() -> void: _sync_glyph_tints(null))
	_sync_glyph_tints(btn_continue)


func _sync_glyph_tints(active_btn: Button) -> void:
	for b: Button in _nav_buttons:
		var g := _glyphs.get(b) as Control
		if g:
			var is_hi: bool = b == active_btn or b.has_focus()
			g.set("tint", Color(0.55, 0.96, 1.0, 1.0) if is_hi else Color(0.86, 0.91, 0.98, 0.85))


func _open_drawer(panel: PanelContainer, first_focus: Control) -> void:
	_close_all_drawers(false)
	panel.visible = true
	if first_focus and DisplayServer.get_name() != "headless":
		first_focus.call_deferred("grab_focus")


func _close_all_drawers(focus_menu: bool = true) -> void:
	load_panel.visible = false
	settings_panel.visible = false
	extras_panel.visible = false
	if focus_menu and DisplayServer.get_name() != "headless" and btn_continue:
		btn_continue.call_deferred("grab_focus")


func _setup_slot_selector() -> void:
	var vbox := load_panel.get_node_or_null("Margin/VBox") as VBoxContainer
	if not vbox:
		return
	var row := HBoxContainer.new()
	row.name = "SaveSlotRow"
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)
	vbox.move_child(row, 2)
	var gm := get_node_or_null("/root/GameManager")
	for si in 3:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 34.0)
		var slot_id: int = si
		btn.pressed.connect(func() -> void:
			if gm and gm.has_method("set_active_slot"):
				gm.call("set_active_slot", slot_id)
			_refresh_save_summary()
		)
		row.add_child(btn)
		_slot_buttons.append(btn)


func _refresh_save_summary() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("get_slot_summary"):
		var cur_slot: int = int(gm.get("active_slot"))
		for si in _slot_buttons.size():
			var info: Dictionary = gm.call("get_slot_summary", si)
			var tag: String = "* " if si == cur_slot else ""
			var d_cnt: int = int(info["deliveries"])
			var st: String = "Empty" if bool(info.get("empty", true)) else "%d del." % d_cnt
			_slot_buttons[si].text = "%sSlot %d (%s)" % [tag, si + 1, st]
	if gm and gm.has_save_data():
		var hr: float = float(gm.saved_time_hours)
		var hh: int = int(floor(hr)) % 24
		var mm: int = int(floor((hr - floor(hr)) * 60.0)) % 60
		var bc: int = gm.saved_beacons.size()
		var chapter: String = gm.get_campaign_title(gm.saved_campaign_stage)
		var rank_s: String = (
			str(gm.call("get_courier_rank")) if gm.has_method("get_courier_rank") else "RUNNER"
		)
		save_summary_label.text = "SLOT %d: %s  |  %02d:%02d  |  %s" % [
			int(gm.get("active_slot")) + 1, chapter, hh, mm, rank_s
		]
		if gm.saved_scene == VERTICAL_SLICE_SCENE:
			save_summary_label.text += "  |  Beacons %d/6" % bc
	else:
		save_summary_label.text = "Empty save slot — choose any chapter or New Game."


func _load_from_manager() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if not gm:
		return
	sens_slider.set_value_no_signal(gm.mouse_sensitivity_scale)
	fov_slider.set_value_no_signal(gm.base_fov)
	ctrl_sens_slider.set_value_no_signal(gm.gamepad_sensitivity_scale)
	deadzone_slider.set_value_no_signal(gm.gamepad_deadzone)
	vib_check.set_pressed_no_signal(gm.controller_vibration)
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
			debug_check.button_pressed,
			ctrl_sens_slider.value,
			deadzone_slider.value,
			gm.controller_layout,
			1 if vib_check.button_pressed else 0,
		)
	_refresh_labels()


func _on_cycle_ctrl_layout() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if not gm:
		return
	var order := ["AUTO", "XBOX", "PS4"]
	var next_layout: String = order[(order.find(gm.controller_layout) + 1) % order.size()]
	gm.apply_settings(
		sens_slider.value, fov_slider.value, invert_check.button_pressed,
		debug_check.button_pressed, ctrl_sens_slider.value, deadzone_slider.value,
		next_layout, 1 if vib_check.button_pressed else 0
	)
	_refresh_labels()


func _refresh_labels() -> void:
	sens_label.text = "Camera Sensitivity: %.2fx" % sens_slider.value
	fov_label.text = "Field of View: %d deg" % int(fov_slider.value)
	ctrl_sens_label.text = "Controller Stick Sens: %.2fx" % ctrl_sens_slider.value
	deadzone_label.text = "Controller Deadzone: %.2f" % deadzone_slider.value
	var gm := get_node_or_null("/root/GameManager")
	var lay: String = gm.controller_layout if gm else "AUTO"
	ctrl_layout_btn.text = "Controller Prompts: %s" % lay


func _show_extras_tab(tab_name: String) -> void:
	match tab_name:
		"controls":
			extras_body.text = (
				"MOVEMENT & PARKOUR CONTROLS\n\n"
				+ "• Move: W / A / S / D  (Left Stick)\n"
				+ "• Sprint: Hold Shift  (Hold RT / R2 or L3)\n"
				+ "• Free 360 Camera: Mouse / Arrows  (Right Stick)\n"
				+ "• Jump / Double-Jump / Mantle / Climb: Space  (A / Cross)\n"
				+ "• Power Slide: C  (B / Circle)\n"
				+ "• Air Dash / Lateral Dash: F  (X / Square)\n"
				+ "• Interact in Kai's Den: G  (X / Square)\n"
				+ "• Side Flip / Wall Leap: Q / E  (LB / RB or L1 / R1)\n"
				+ "• Focus Slow-Motion: V  (LT / L2)\n"
				+ "• Flow Sprint / Crouch: Z / X; Flow tricks trigger automatically from traversal.\n"
				+ "• Fast and diagonal jumps, wall rebounds, and roll recoveries choose Flow moves.\n"
				+ "• Jump under an existing handhold to swing; Space releases. Vehicle hits stop cars.\n"
				+ "• Climb ledges: W / Space Pull-Up, A/D Shimmy; idle hangs. Beams use Balance Walk.\n"
				+ "• Wall movement: move to Wall Run; release movement for Wall Slide.\n"
				+ "• Start, skid stops, and quick 180 turns blend automatically as you move.\n"
				+ "• Emotes: 1 - 5  |  Time Skip +2.5h: T  |  Controls Sheet: H\n"
				+ "• Echo State Test Keys: N (Normal)  |  M (Active)  |  K (Overpower)\n"
				+ "• Overpower Air: Hold Space to Hover  |  Press C for Slam Dive"
			)
		"lore":
			extras_body.text = (
				"HELIOS METROPOLIS — ARCHIVE DOSSIER\n\n"
				+ "KAI VANCE — Freelance Courier Runner operating out of Block-04 Safehouse.\n\n"
				+ "INCIDENT BRIEF: Over the past 72 hours, the Helios Halo Orbital Spire began "
				+ "transmitting anomalous sub-harmonic Echo pulses before dawn.\n\n"
				+ "Elevators and Maglev security gates lock down during sweep windows, leaving "
				+ "the skyline rooftops as Kai's only unmonitored traversal network.\n\n"
				+ "OBJECTIVE: Check Kai's Den terminal, corkboard, and workbench, then chain the "
				+ "6 Skyline Flow Beacons toward Corporate CommPlaza."
			)
		"credits":
			extras_body.text = (
				"ECHOBOUND — HELIOS CHRONICLE\n\n"
				+ "• Visual Style: Comic Cel-Shading, Halftone Shadows & Ink Outlines\n"
				+ "• Audio Design: Procedural Footsteps, Grapple, Echo Pulse & Wind\n"
				+ "• Playable Areas: Opening Dawn, Helios Rooftops, Sector-07 Lab & Kai's Loft"
			)


func _on_continue() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.continue_or_resume()
	else:
		get_tree().change_scene_to_file(VERTICAL_SLICE_SCENE)


func _on_new_game() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.start_new_game_opening()
	else:
		get_tree().change_scene_to_file(OPENING_CINEMATIC_SCENE)


func _on_vertical_slice() -> void:
	_start_chapter(VERTICAL_SLICE_SCENE)


func _on_movement_course() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.start_standalone(MOVEMENT_COURSE_SCENE)
	else:
		get_tree().change_scene_to_file(MOVEMENT_COURSE_SCENE)


func _on_phase_e_facility() -> void:
	var sm := get_node_or_null("/root/SoundManager")
	if sm:
		sm.call("play_ui", "ui", -5.0)
	_start_chapter(INCIDENT_CINEMATIC_SCENE)


func _on_phase_f_apartment() -> void:
	var sm := get_node_or_null("/root/SoundManager")
	if sm:
		sm.call("play_ui", "ui", -5.0)
	_start_chapter(KAI_APARTMENT_SCENE)


func _start_chapter(scene_path: String, free_roam: bool = false) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		if free_roam:
			gm.start_standalone(scene_path, true)
		else:
			gm.start_campaign_chapter(scene_path)
	else:
		get_tree().change_scene_to_file(scene_path)


func _on_quit() -> void:
	get_tree().quit()
