@tool
extends BTAction
## Pauses to face and wave or startle when the Player walks/sprints past nearby.

@export var react_duration: float = 1.6
@export var cooldown_seconds: float = 8.0
@export var cooldown_var: StringName = &"react_cd_until"

var _elapsed: float = 0.0
var _npc: CityNPC


func _generate_name() -> String:
	return "ReactToPlayer (%.1fs)" % react_duration


func _enter() -> void:
	_elapsed = 0.0
	_npc = agent as CityNPC
	if _npc:
		_npc.stop_horizontal()
		var is_fast: bool = bool(blackboard.get_var(&"player_fast", false))
		_npc.set_behavior_mode("CHEER" if is_fast else "WAVE")


func _tick(delta: float) -> Status:
	if not _npc:
		return FAILURE
	_elapsed += delta
	var target: Vector3 = blackboard.get_var(&"player_pos", _npc.global_position)
	_npc.look_toward(target, delta)
	if _elapsed >= react_duration:
		var now: float = float(Time.get_ticks_msec()) * 0.001
		blackboard.set_var(cooldown_var, now + cooldown_seconds)
		return SUCCESS
	return RUNNING


func _exit() -> void:
	if _npc:
		_npc.set_behavior_mode("IDLE")
