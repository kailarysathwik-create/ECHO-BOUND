@tool
extends BTAction
## Pauses at a city destination to inspect a holo-kiosk, rest, or look around.

@export var min_duration: float = 1.2
@export var max_duration: float = 3.0
@export var look_pos_var: StringName = &"poi_look_pos"
@export var poi_mode_var: StringName = &"poi_mode"

var _elapsed: float = 0.0
var _duration: float = 1.5
var _npc: CityNPC


func _generate_name() -> String:
	return "PoiInteract [%.1f..%.1fs]" % [min_duration, max_duration]


func _enter() -> void:
	_elapsed = 0.0
	_duration = randf_range(min_duration, max_duration)
	_npc = agent as CityNPC
	if _npc:
		_npc.stop_horizontal()
		var mode: String = str(blackboard.get_var(poi_mode_var, "LOOK"))
		_npc.set_behavior_mode(mode)


func _tick(delta: float) -> Status:
	if not _npc:
		return FAILURE
	_elapsed += delta
	var look_pt: Vector3 = blackboard.get_var(look_pos_var, _npc.global_position)
	_npc.look_toward(look_pt, delta)
	if _elapsed >= _duration:
		return SUCCESS
	return RUNNING


func _exit() -> void:
	if _npc:
		_npc.set_behavior_mode("IDLE")
