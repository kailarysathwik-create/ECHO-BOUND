@tool
extends BTAction
## Navigates a CharacterBody3D toward a Blackboard Vector3 target via NavigationAgent3D.

@export var target_pos_var: StringName = &"patrol_pos"
@export var speed_var: StringName = &"speed"
@export var arrival_tolerance: float = 0.85

var _agent_body: CityNPC


func _generate_name() -> String:
	return "MoveToNavPoint %s (tol: %.1fm)" % [
		LimboUtility.decorate_var(target_pos_var),
		arrival_tolerance
	]


func _enter() -> void:
	_agent_body = agent as CityNPC
	if not _agent_body or not _agent_body.nav_agent:
		return
	var target: Vector3 = blackboard.get_var(target_pos_var, _agent_body.global_position)
	_agent_body.nav_agent.target_position = target


func _tick(delta: float) -> Status:
	if not _agent_body or not _agent_body.nav_agent:
		return FAILURE

	var target: Vector3 = blackboard.get_var(target_pos_var, _agent_body.global_position)
	var flat_dist: float = Vector2(
		_agent_body.global_position.x - target.x,
		_agent_body.global_position.z - target.z
	).length()
	if flat_dist <= arrival_tolerance or _agent_body.nav_agent.is_navigation_finished():
		_agent_body.stop_horizontal()
		return SUCCESS

	var next_pos: Vector3 = _agent_body.nav_agent.get_next_path_position()
	var move_dir: Vector3 = next_pos - _agent_body.global_position
	move_dir.y = 0.0
	if move_dir.length_squared() < 0.001:
		move_dir = target - _agent_body.global_position
		move_dir.y = 0.0

	var move_speed: float = blackboard.get_var(speed_var, _agent_body.wander_speed)
	_agent_body.move_along(move_dir.normalized(), move_speed, delta)
	return RUNNING


func _exit() -> void:
	if _agent_body:
		_agent_body.stop_horizontal()
