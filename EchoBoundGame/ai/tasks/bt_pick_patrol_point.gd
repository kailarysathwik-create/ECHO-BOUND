@tool
extends BTAction
## Picks a random wander point on the active 3D NavigationMesh around the NPC's home or current position.

@export var min_radius: float = 4.0
@export var max_radius: float = 16.0
@export var target_pos_var: StringName = &"patrol_pos"


func _generate_name() -> String:
	return "PickPatrolPoint [%.0f..%.0fm] -> %s" % [
		min_radius,
		max_radius,
		LimboUtility.decorate_var(target_pos_var)
	]


func _tick(_delta: float) -> Status:
	var body := agent as CharacterBody3D
	if not body:
		return FAILURE

	var origin: Vector3 = body.home_position if "home_position" in body else body.global_position
	var angle: float = randf() * TAU
	var radius: float = randf_range(min_radius, max_radius)
	var candidate: Vector3 = origin + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)

	var nav_world := body.get_world_3d()
	if nav_world:
		var map_rid: RID = nav_world.navigation_map
		if map_rid.is_valid() and NavigationServer3D.map_is_active(map_rid):
			candidate = NavigationServer3D.map_get_closest_point(map_rid, candidate)

	blackboard.set_var(target_pos_var, candidate)
	return SUCCESS
