extends RefCounted
## Adds non-conflicting bindings for the supplied Kai kit while preserving project controls.

const ADDITIVE_KEYS: Dictionary = {
	"flow_sprint": KEY_Z,
	"flow_crouch": KEY_X,
	"pk_echo_layer": KEY_CTRL,
	"pk_pulse": KEY_V,
	"pk_transform": KEY_Y,
	"pk_showreel": KEY_F6,
	"pk_debug_light": KEY_F9,
	"pk_debug_heavy": KEY_F10,
}
const SECONDARY_KEYS: Dictionary = {
	"pk_controls": KEY_F1,
}
static var _configured: bool = false


static func configure() -> void:
	if _configured:
		return
	_configured = true
	for action: String in ADDITIVE_KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var key_code: Key = ADDITIVE_KEYS[action] as Key
		if not _has_key(action, key_code):
			var key := InputEventKey.new()
			key.physical_keycode = key_code
			InputMap.action_add_event(action, key)
	for action: String in SECONDARY_KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var sec_key: Key = SECONDARY_KEYS[action] as Key
		if not _has_key(action, sec_key):
			var sec_ev := InputEventKey.new()
			sec_ev.physical_keycode = sec_key
			InputMap.action_add_event(action, sec_ev)


static func _has_key(action: String, key_code: Key) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == key_code:
			return true
	return false
