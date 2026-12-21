extends CanvasLayer
## Interactive three-screen terminal interface for Kai Vance's loft workstation.
## Displays live Courier Dashboard, Helios City Map routes, and Communications.

signal closed
signal time_preset_requested(preset_id: int)
signal story_state_requested(state_id: int)

const TABS: PackedStringArray = [
	"COURIER DASHBOARD",
	"HELIOS CITY MAP",
	"COMMUNICATIONS",
]

var _active: bool = false
var _tab_index: int = 0
var _time_label: String = "Evening"
var _story_state: int = 0
var _time_preset: int = 1
var _deliveries_count: int = 0
var _credits_amount: int = 0
var _echo_count: int = 0

@onready var _tab_buttons: Array[Button] = [
	$Root/Frame/Margin/VBox/TabBar/BtnDashboard,
	$Root/Frame/Margin/VBox/TabBar/BtnMap,
	$Root/Frame/Margin/VBox/TabBar/BtnComms,
]
@onready var _header_title: Label = $Root/Frame/Margin/VBox/Header/TitleLabel
@onready var _status_label: Label = $Root/Frame/Margin/VBox/Header/StatusLabel
@onready var _content_title: Label = $Root/Frame/Margin/VBox/BodyPanel/BodyMargin/BodyVBox/PageTitle
@onready var _content_body: RichTextLabel = (
	$Root/Frame/Margin/VBox/BodyPanel/BodyMargin/BodyVBox/PageBody
)
@onready var _btn_time: Button = $Root/Frame/Margin/VBox/Footer/BtnCycleTime
@onready var _btn_story: Button = $Root/Frame/Margin/VBox/Footer/BtnCycleStory
@onready var _btn_close: Button = $Root/Frame/Margin/VBox/Footer/BtnClose


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in _tab_buttons.size():
		var idx: int = i
		_tab_buttons[i].pressed.connect(func() -> void: select_tab(idx))
	_btn_time.pressed.connect(_on_cycle_time_pressed)
	_btn_story.pressed.connect(_on_cycle_story_pressed)
	_btn_close.pressed.connect(close_terminal)


func open_terminal(time_preset: int, story_state: int, stats: Dictionary) -> void:
	_time_preset = time_preset
	_story_state = story_state
	_deliveries_count = int(stats.get("deliveries", 0))
	_credits_amount = int(stats.get("credits", 180))
	_echo_count = int(stats.get("echoes", 0))
	_time_label = str(stats.get("time_label", "Evening"))
	_active = true
	visible = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_tab_buttons[_tab_index].grab_focus()
	_refresh_view()


func close_terminal() -> void:
	if not _active:
		return
	_active = false
	visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func is_active() -> bool:
	return _active


func select_tab(index: int) -> void:
	_tab_index = clampi(index, 0, TABS.size() - 1)
	var sm := get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("play_ui"):
		sm.call("play_ui", "ui", -6.0)
	_refresh_view()


func get_active_tab() -> int:
	return _tab_index


func update_state_labels(time_preset: int, story_state: int, time_label: String) -> void:
	_time_preset = time_preset
	_story_state = story_state
	_time_label = time_label
	if _active:
		_refresh_view()


func _refresh_view() -> void:
	var story_names: PackedStringArray = [
		"Routine Shift",
		"After the Silence",
		"Lena's Signal",
	]
	var st_name: String = story_names[clampi(_story_state, 0, story_names.size() - 1)]
	_header_title.text = "HELIOS COURIER TERMINAL"
	_status_label.text = "%s  |  %s" % [_time_label.to_upper(), st_name.to_upper()]
	_btn_time.text = "Lighting: %s" % _time_label
	_btn_story.text = "Timeline: %s" % st_name

	for i in _tab_buttons.size():
		_tab_buttons[i].disabled = (i == _tab_index)

	match _tab_index:
		0:
			_render_dashboard()
		1:
			_render_city_map()
		2:
			_render_comms()


func _render_dashboard() -> void:
	_content_title.text = "COURIER DISPATCH OVERVIEW"
	var alert_line: String = "City Transit: Maglev Express operating on standard intervals."
	if _story_state == 1:
		alert_line = (
			"[color=#7eeeff]Acoustic Alert: Faint harmonic interference logged near Relay "
			+ "Sector.[/color]"
		)
	elif _story_state == 2:
		alert_line = (
			"[color=#7eeeff]Lena Hart: Encrypted beacon sync established. "
			+ "Sub-level archives unlocked.[/color]"
		)
	var gm := get_node_or_null("/root/GameManager")
	var rank_str: String = (
		str(gm.call("get_courier_rank"))
		if gm and gm.has_method("get_courier_rank")
		else "ROOKIE RUNNER"
	)
	var gear_str: String = "Standard Courier Rig"
	if gm and gm.get("saved_unlocked_gear") is PackedStringArray:
		var g_arr: PackedStringArray = gm.get("saved_unlocked_gear")
		if not g_arr.is_empty():
			gear_str = ", ".join(g_arr)
	var lines: PackedStringArray = [
		"[b]Operator:[/b] Kai Vance   |   [b]Rank:[/b] %s" % rank_str,
		"[b]Residence:[/b] Residential Heights, Loft 4B",
		"[b]Completed Drops:[/b] %d   |   [b]Credits:[/b] %d Cr   |   [b]Echo Traces:[/b] %d"
		% [_deliveries_count, _credits_amount, _echo_count],
		"[b]Unlocked Gear:[/b] %s" % gear_str,
		"",
		"[b]PRIORITY DISPATCH QUEUE[/b]",
		"• Midtown Relay Capsule — High Priority — Drop Zone: Corporate Towers",
		"• Harbor Cooler Assembly — Standard — Drop Zone: Industrial Harbor",
		"• Clinic Optical Module — Urgent — Drop Zone: Residential Skyline",
		"",
		alert_line,
	]
	_content_body.text = "\n".join(lines)


func _render_city_map() -> void:
	_content_title.text = "HELIOS SKYLINE & COURIER CORRIDORS"
	var harbor_note: String = "Loading gantries clear; watch harbor rail traffic."
	var core_note: String = "Central Spire perimeter active; Maglev bridge unobstructed."
	if _story_state >= 1:
		core_note = (
			"[color=#7eeeff]Resonance spikes reported around Helios Spire and "
			+ "the Research Wing.[/color]"
		)
	var lines: PackedStringArray = [
		"[b]PRIMARY DISTRICTS VISIBLE FROM NORTH WINDOW[/b]",
		"",
		"[b]1. Courier Rooftops (Local Sector)[/b]",
		"Connected maintenance roofs, turbine decks, and high-line clotheslines.",
		"Best route: Wall-run east ledges toward the Maglev overpass.",
		"",
		"[b]2. Corporate Towers (Midtown Core)[/b]",
		core_note,
		"",
		"[b]3. Industrial Harbor (South Docks)[/b]",
		harbor_note,
	]
	_content_body.text = "\n".join(lines)


func _render_comms() -> void:
	_content_title.text = "PERSONAL & DISPATCH COMMUNICATIONS"
	var lines: PackedStringArray = [
		"[b]MIRA CHEN (DISPATCH):[/b]",
		"\"Rain cleared off the high roofs. Keep your boots dry and check the north",
		"beacon before you head into Midtown.\"",
		"",
	]
	if _story_state == 0:
		lines.append("[b]RENT NOTICE — UNIT 4B:[/b]")
		lines.append("\"Maintenance credit applied for repairing the rooftop turbine conduit.\"")
	elif _story_state == 1:
		lines.append("[color=#7eeeff][b]UNIDENTIFIED AUDIO BUFFER:[/b][/color]")
		lines.append(
			"[color=#7eeeff]\"...frequency lock unstable... Kai, do you hear the city humming "
			+ "under the rails?\"[/color]"
		)
	else:
		lines.append("[color=#7eeeff][b]LENA HART (SECURE CHANNEL):[/b][/color]")
		lines.append(
			"[color=#7eeeff]\"Nova stopped responding after the Silence hit Research Wing B. "
			+ "Meet me by the spire catwalk whenever you gear up.\"[/color]"
		)
	_content_body.text = "\n".join(lines)


func _on_cycle_time_pressed() -> void:
	time_preset_requested.emit((_time_preset + 1) % 3)


func _on_cycle_story_pressed() -> void:
	story_state_requested.emit((_story_state + 1) % 3)


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("ui_cancel") or (
		event is InputEventKey and event.is_pressed() and not event.is_echo()
		and (event as InputEventKey).physical_keycode == KEY_E
	):
		get_viewport().set_input_as_handled()
		close_terminal()
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		var kc: int = (event as InputEventKey).physical_keycode
		if kc >= KEY_1 and kc <= KEY_3:
			get_viewport().set_input_as_handled()
			select_tab(kc - KEY_1)
