@tool
extends BTCondition
## Checks if the Player is within detection radius and writes player_pos/player_fast to Blackboard.

@export var detect_radius: float = 6.5
@export var cooldown_var: StringName = &"react_cd_until"


func _generate_name() -> String:
	return "CheckPlayerNearby (< %.1fm)" % detect_radius


func _tick(_delta: float) -> Status:
	var body := agent as Node3D
	if not body or not body.is_inside_tree():
		return FAILURE

	var now: float = float(Time.get_ticks_msec()) * 0.001
	if now < float(blackboard.get_var(cooldown_var, 0.0)):
		return FAILURE

	var players := body.get_tree().get_nodes_in_group(&"player")
	if players.is_empty():
		return FAILURE

	var p := players[0] as CharacterBody3D
	if not p or not is_instance_valid(p):
		return FAILURE

	var dist: float = body.global_position.distance_to(p.global_position)
	if dist > detect_radius:
		return FAILURE

	blackboard.set_var(&"player_pos", p.global_position)
	var p_spd: float = Vector2(p.velocity.x, p.velocity.z).length()
	blackboard.set_var(&"player_fast", p_spd > 6.8)
	return SUCCESS
