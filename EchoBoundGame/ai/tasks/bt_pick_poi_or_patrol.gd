@tool
extends BTAction
## Selects a nearby city Point of Interest (kiosk/bench/plaza) or navmesh patrol point.

@export var min_radius: float = 4.0
@export var max_radius: float = 20.0
@export var poi_chance: float = 0.55
@export var target_pos_var: StringName = &"patrol_pos"
@export var look_pos_var: StringName = &"poi_look_pos"
@export var poi_mode_var: StringName = &"poi_mode"
@export var speed_var: StringName = &"speed"


func _generate_name() -> String:
	return "PickPoiOrPatrol [%.0f..%.0fm]" % [min_radius, max_radius]


func _tick(_delta: float) -> Status:
	var body := agent as Node3D
	if not body or not body.is_inside_tree():
		return FAILURE

	var origin: Vector3 = body.home_position if "home_position" in body else body.global_position
	var night: float = 0.0
	var cycles := body.get_tree().get_nodes_in_group(&"day_night_cycle")
	if not cycles.is_empty() and cycles[0].has_method("get_night_factor"):
		night = float(cycles[0].get_night_factor())

	var base_spd: float = body.wander_speed if "wander_speed" in body else 2.4
	blackboard.set_var(speed_var, base_spd * lerpf(1.0, 1.28, night))

	var chosen := Vector3.ZERO
	var found_poi: bool = false
	var pois := body.get_tree().get_nodes_in_group(&"city_poi")
	if not pois.is_empty() and randf() < poi_chance:
		var cand_poi := pois[randi() % pois.size()] as Node3D
		if cand_poi and cand_poi.global_position.distance_to(origin) <= 45.0:
			var offset := Vector3(randf_range(-1.4, 1.4), 0.0, randf_range(-1.4, 1.4))
			chosen = cand_poi.global_position + offset
			blackboard.set_var(look_pos_var, cand_poi.global_position)
			blackboard.set_var(poi_mode_var, "INSPECT")
			found_poi = true

	if not found_poi:
		var angle: float = randf() * TAU
		var radius: float = randf_range(min_radius, max_radius)
		chosen = origin + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		blackboard.set_var(look_pos_var, chosen)
		blackboard.set_var(poi_mode_var, "LOOK")

	var nav_world := body.get_world_3d()
	if nav_world:
		var map_rid: RID = nav_world.navigation_map
		if map_rid.is_valid() and NavigationServer3D.map_is_active(map_rid):
			chosen = NavigationServer3D.map_get_closest_point(map_rid, chosen)

	blackboard.set_var(target_pos_var, chosen)
	return SUCCESS
