extends CanvasLayer
## Phase F Ultimate Spider-Man Comic-Book Branching Dialogue Box.
## Supports speaker badges, typewriter progression, and up to 3 dialogue branches.

signal dialogue_finished(last_node: String)

var _tree: Dictionary = {}
var _node_id: String = ""
var _full_text: String = ""
var _char_idx: float = 0.0
var _active: bool = false
var _choice_buttons: Array[Button] = []

@onready var panel: PanelContainer = $Root/ComicPanel
@onready var speaker_badge: PanelContainer = $Root/ComicPanel/Margin/VBox/SpeakerBadge
@onready var speaker_label: Label = $Root/ComicPanel/Margin/VBox/SpeakerBadge/SpeakerLabel
@onready var body_label: Label = $Root/ComicPanel/Margin/VBox/BodyLabel
@onready var choices_box: VBoxContainer = $Root/ComicPanel/Margin/VBox/ChoicesBox
@onready var next_hint: Label = $Root/ComicPanel/Margin/VBox/NextHint


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


func start_dialogue(tree_data: Dictionary, start_id: String = "root") -> void:
	if tree_data.is_empty() or not tree_data.has(start_id):
		return
	_tree = tree_data
	_active = true
	visible = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_node(start_id)


func close_dialogue() -> void:
	_active = false
	visible = false
	_clear_choices()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dialogue_finished.emit(_node_id)


func is_active() -> bool:
	return _active


func _show_node(nid: String) -> void:
	if not _tree.has(nid):
		close_dialogue()
		return
	_node_id = nid
	var entry: Dictionary = _tree[nid]
	speaker_label.text = str(entry.get("speaker", "UNKNOWN")).to_upper()
	var s_col := entry.get("color", Color(1.0, 0.86, 0.14)) as Color
	var sb_style := speaker_badge.get_theme_stylebox("panel") as StyleBoxFlat
	if sb_style:
		var dup := sb_style.duplicate() as StyleBoxFlat
		dup.bg_color = s_col
		speaker_badge.add_theme_stylebox_override("panel", dup)

	_full_text = str(entry.get("text", ""))
	_char_idx = 0.0
	body_label.text = ""
	_clear_choices()

	var choices: Array = entry.get("choices", []) as Array
	if not choices.is_empty():
		next_hint.text = "PICK A RESPONSE [1-%d] OR CLICK" % choices.size()
		for ci in choices.size():
			var ch: Dictionary = choices[ci]
			var btn := Button.new()
			btn.text = "[%d] %s" % [ci + 1, str(ch.get("label", "..."))]
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.add_theme_font_size_override("font_size", 15)
			var next_id: String = str(ch.get("next", ""))
			var combo_tag: String = str(ch.get("combo", ""))
			btn.pressed.connect(func() -> void: _choose(next_id, combo_tag))
			choices_box.add_child(btn)
			_choice_buttons.append(btn)
		if not _choice_buttons.is_empty() and DisplayServer.get_name() != "headless":
			_choice_buttons[0].call_deferred("grab_focus")
	else:
		var has_next: bool = not str(entry.get("next", "")).is_empty()
		next_hint.text = "[SPACE / ENTER / CLICK] %s" % ("Continue" if has_next else "Finish")

	var sm := get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("play_ui"):
		sm.call("play_ui", "dialogue", -6.0)


func _clear_choices() -> void:
	for b: Button in _choice_buttons:
		if is_instance_valid(b):
			b.queue_free()
	_choice_buttons.clear()


func _choose(next_id: String, combo_tag: String) -> void:
	if not combo_tag.is_empty():
		var players := get_tree().get_nodes_in_group(&"player")
		if not players.is_empty() and players[0].has_method("_register_combo"):
			players[0].call("_register_combo", combo_tag)
	if next_id.is_empty():
		close_dialogue()
	else:
		_show_node(next_id)


func _process(delta: float) -> void:
	if not _active:
		return
	if int(_char_idx) < _full_text.length():
		_char_idx = minf(float(_full_text.length()), _char_idx + delta * 65.0)
		body_label.text = _full_text.substr(0, int(_char_idx))


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_dialogue()
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var ke := event as InputEventKey
		var idx: int = ke.physical_keycode - KEY_1
		if idx >= 0 and idx < _choice_buttons.size():
			get_viewport().set_input_as_handled()
			_choice_buttons[idx].emit_signal("pressed")
			return
		if _choice_buttons.is_empty() and (
			event.is_action_pressed("ui_accept") or event.is_action_pressed("pk_jump")
		):
			get_viewport().set_input_as_handled()
			if int(_char_idx) < _full_text.length():
				_char_idx = float(_full_text.length())
				body_label.text = _full_text
			else:
				var entry: Dictionary = _tree.get(_node_id, {})
				var nxt: String = str(entry.get("next", ""))
				if nxt.is_empty():
					close_dialogue()
				else:
					_show_node(nxt)
