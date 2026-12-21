extends CanvasLayer
## Compact cel-shaded Courier Dispatch Board UI allowing Kai to choose delivery contracts.

signal contract_selected(index: int)
signal closed

const FONT_BOLD := preload("res://assets/fonts/Chillax-Bold.otf")

var _active: bool = false
var _contracts: Array = []
var _buttons: Array[Button] = []
var _list_box: VBoxContainer
var _status_label: Label


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.09, 0.56)
	add_child(dim)

	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -310.0
	frame.offset_top = -220.0
	frame.offset_right = 310.0
	frame.offset_bottom = 220.0
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.08, 0.16, 0.96)
	st.border_width_left = 4
	st.border_width_top = 3
	st.border_width_right = 3
	st.border_width_bottom = 4
	st.border_color = Color(0.14, 0.88, 1.0, 0.95)
	st.corner_radius_top_left = 4
	st.corner_radius_top_right = 12
	st.corner_radius_bottom_right = 4
	st.corner_radius_bottom_left = 12
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.85)
	st.shadow_offset = Vector2(6, 6)
	st.shadow_size = 2
	frame.add_theme_stylebox_override("panel", st)
	add_child(frame)

	var margin := MarginContainer.new()
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 18)
	frame.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "HELIOS COURIER DISPATCH"
	title.add_theme_font_override("font", FONT_BOLD)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.24, 0.94, 1.0))
	vbox.add_child(title)

	_status_label = Label.new()
	_status_label.text = "Select a route to set your active waypoint."
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))
	vbox.add_child(_status_label)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	vbox.add_child(_list_box)

	var close_btn := Button.new()
	close_btn.text = "Close [Esc]"
	close_btn.pressed.connect(close_board)
	vbox.add_child(close_btn)


func open_board(contracts: Array, active_idx: int) -> void:
	_contracts = contracts
	_rebuild_rows(active_idx)
	_active = true
	visible = true
	var gm := get_node_or_null("/root/GameManager")
	if gm and _status_label:
		_status_label.text = "Rank: %s  |  Deliveries: %d  |  Credits: %d Cr" % [
			gm.call("get_courier_rank"),
			int(gm.get("saved_deliveries")),
			int(gm.get("saved_credits")),
		]
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if not _buttons.is_empty():
			_buttons[0].grab_focus()
	var sm := get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("play_ui"):
		sm.call("play_ui", "contract_open", -6.0)


func close_board() -> void:
	if not _active:
		return
	_active = false
	visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func is_active() -> bool:
	return _active


func _rebuild_rows(active_idx: int) -> void:
	for ch: Node in _list_box.get_children():
		ch.queue_free()
	_buttons.clear()
	var gm := get_node_or_null("/root/GameManager")
	var best_times: Dictionary = gm.get("saved_best_times") if gm else {}
	for i in _contracts.size():
		var c: Dictionary = _contracts[i]
		var title_str: String = str(c.get("title", "Route"))
		var tag: String = "FRAGILE" if bool(c.get("fragile", false)) else "STANDARD"
		var best_val: float = float(best_times.get(title_str, 0.0))
		var best_txt: String = ("Best %.1fs" % best_val) if best_val > 0.1 else "No record"
		var marker: String = "  [ACTIVE]" if i == active_idx else ""
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0.0, 58.0)
		btn.text = "%s%s\n%s  •  +%d Cr  •  Par %.0fs  •  %s" % [
			title_str, marker, tag, int(c.get("reward", 120)), float(c.get("par", 60.0)), best_txt
		]
		var idx: int = i
		btn.pressed.connect(func() -> void:
			contract_selected.emit(idx)
			close_board()
		)
		_list_box.add_child(btn)
		_buttons.append(btn)


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_board()
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		var kc: int = (event as InputEventKey).physical_keycode
		if kc >= KEY_1 and kc < KEY_1 + _buttons.size():
			get_viewport().set_input_as_handled()
			contract_selected.emit(kc - KEY_1)
			close_board()
