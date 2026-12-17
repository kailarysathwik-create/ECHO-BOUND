class_name TraversalDetector
extends Node

## Reusable raycast & shapecast parkour probe component.
## Separates designated wall-run surfaces, vault hurdles/mantles, and ledge grabs.

var wall_ray_left: RayCast3D
var wall_ray_right: RayCast3D
var forward_wall_ray: RayCast3D
var ceiling_cast: ShapeCast3D
var ground_shape_cast: ShapeCast3D

var _body: CharacterBody3D
var _config: MovementConfig
var _stand_clearance_capsule: CapsuleShape3D
var _hang_clearance_capsule: CapsuleShape3D
var _last_debug_snapshot: Dictionary = {}


func setup(
	body: CharacterBody3D,
	sensors_root: Node3D,
	config: MovementConfig
) -> void:
	_body = body
	_config = config

	wall_ray_left = sensors_root.get_node_or_null("WallRayLeft") as RayCast3D
	wall_ray_right = sensors_root.get_node_or_null("WallRayRight") as RayCast3D
	forward_wall_ray = sensors_root.get_node_or_null("ForwardWallRay") as RayCast3D
	ceiling_cast = sensors_root.get_node_or_null("CeilingCast") as ShapeCast3D
	ground_shape_cast = sensors_root.get_node_or_null("GroundShapeCast") as ShapeCast3D

	var combined_mask: int = _get_world_mask() | _get_wall_run_mask()
	for ray: RayCast3D in [wall_ray_left, wall_ray_right, forward_wall_ray]:
		if ray:
			ray.add_exception(body)
			ray.collide_with_areas = false
			ray.collision_mask = combined_mask

	for cast: ShapeCast3D in [ceiling_cast, ground_shape_cast]:
		if cast:
			cast.add_exception(body)
			cast.collide_with_areas = false
			cast.collision_mask = combined_mask

	_stand_clearance_capsule = CapsuleShape3D.new()
	_stand_clearance_capsule.radius = 0.30
	_stand_clearance_capsule.height = 1.65

	_hang_clearance_capsule = CapsuleShape3D.new()
	_hang_clearance_capsule.radius = 0.30
	_hang_clearance_capsule.height = 1.50


func is_designated_wall_run_collider(collider: Object) -> bool:
	if not _config or not _config.require_designated_wall_surface:
		return true
	var is_designated := false
	if collider is CollisionObject3D:
		var col_obj := collider as CollisionObject3D
		is_designated = (
			(col_obj.collision_layer & _get_wall_run_mask()) != 0
			or col_obj.is_in_group(&"wall_run_surface")
		)
	if not is_designated and collider is Node:
		var node := collider as Node
		var parent := node.get_parent()
		is_designated = (
			node.is_in_group(&"wall_run_surface")
			or (parent != null and parent.is_in_group(&"wall_run_surface"))
		)
	return is_designated


func detect_horizontal_wall(
	facing_dir: Vector3,
	stamina: float,
	wall_regrab_timer: float,
	last_wall_normal: Vector3
) -> Dictionary:
	if not _body or not _config or stamina <= 5.0:
		_last_debug_snapshot["wall_run"] = "no_stamina"
		return {}

	var rays: Array[Dictionary] = [
		{"ray": wall_ray_left, "side": -1},
		{"ray": wall_ray_right, "side": 1},
	]
	for entry: Dictionary in rays:
		var ray: RayCast3D = entry["ray"]
		if not ray:
			continue
		ray.force_raycast_update()
		if not ray.is_colliding():
			continue

		var collider: Object = ray.get_collider()
		if not is_designated_wall_run_collider(collider):
			_last_debug_snapshot["wall_run"] = "blocked_undesignated"
			continue

		var normal: Vector3 = ray.get_collision_normal()
		if absf(normal.dot(Vector3.UP)) > 0.25:
			continue

		var flat_normal: Vector3 = Vector3(normal.x, 0.0, normal.z).normalized()
		if wall_regrab_timer > 0.0 and flat_normal.dot(last_wall_normal) > 0.80:
			_last_debug_snapshot["wall_run"] = "regrab_cooldown"
			continue

		var along_wall: Vector3 = flat_normal.cross(Vector3.UP).normalized()
		if along_wall.dot(facing_dir) < 0.0:
			along_wall = -along_wall

		if absf(facing_dir.dot(flat_normal)) > 0.78:
			continue

		var data := {
			"side": entry["side"],
			"normal": flat_normal,
			"along": along_wall,
			"point": ray.get_collision_point(),
			"collider": collider,
		}
		_last_debug_snapshot["wall_run"] = "side_%d" % entry["side"]
		return data

	_last_debug_snapshot["wall_run"] = "none"
	return {}


func detect_vertical_wall(
	facing_dir: Vector3,
	stamina: float,
	wall_regrab_timer: float,
	last_wall_normal: Vector3
) -> Dictionary:
	if not _body or not _config or stamina <= 8.0 or not forward_wall_ray:
		_last_debug_snapshot["vertical_wall"] = "none"
		return {}

	forward_wall_ray.force_raycast_update()
	if not forward_wall_ray.is_colliding():
		_last_debug_snapshot["vertical_wall"] = "none"
		return {}

	var normal: Vector3 = forward_wall_ray.get_collision_normal()
	if absf(normal.dot(Vector3.UP)) > 0.22:
		return {}

	var flat_normal: Vector3 = Vector3(normal.x, 0.0, normal.z).normalized()
	if wall_regrab_timer > 0.0 and flat_normal.dot(last_wall_normal) > 0.80:
		return {}

	if facing_dir.dot(-flat_normal) < 0.65:
		return {}

	_last_debug_snapshot["vertical_wall"] = "hit"
	return {
		"normal": flat_normal,
		"point": forward_wall_ray.get_collision_point(),
		"collider": forward_wall_ray.get_collider(),
	}


func detect_vault_target(facing_dir: Vector3) -> Dictionary:
	if not _body or not _config or facing_dir.length_squared() < 0.01:
		_last_debug_snapshot["vault"] = "none"
		return {}

	var space_state := _body.get_world_3d().direct_space_state
	var forward := Vector3(facing_dir.x, 0.0, facing_dir.z).normalized()
	var mask := _get_world_mask() | _get_wall_run_mask()
	var front_data := _probe_vault_front_and_top(space_state, forward, mask)
	if front_data.is_empty():
		return {}

	return _build_vault_target_result(space_state, front_data, mask)


func _probe_vault_front_and_top(
	space_state: PhysicsDirectSpaceState3D, forward: Vector3, mask: int
) -> Dictionary:
	var low_y: float = _config.vault_min_height + 0.12
	var probe_dist: float = _config.vault_probe_distance
	var low_origin: Vector3 = _body.global_position + Vector3.UP * low_y
	var low_end: Vector3 = low_origin + forward * probe_dist
	var low_hit := _raycast(space_state, low_origin, low_end, mask)
	if low_hit.is_empty():
		_last_debug_snapshot["vault"] = "no_front_hit"
		return {}

	var wall_normal: Vector3 = low_hit["normal"]
	if absf(wall_normal.dot(Vector3.UP)) > 0.45:
		_last_debug_snapshot["vault"] = "sloped_wall"
		return {}

	var flat_normal := Vector3(wall_normal.x, 0.0, wall_normal.z).normalized()
	if forward.dot(-flat_normal) < 0.50:
		return {}

	var hit_point: Vector3 = low_hit["position"]
	var top_hit := {}
	for inset: float in [0.14, 0.28, 0.42]:
		var top_probe_xz := hit_point - flat_normal * inset
		var down_start := Vector3(
			top_probe_xz.x,
			_body.global_position.y + _config.vault_max_height + 0.18,
			top_probe_xz.z
		)
		var down_end := Vector3(
			top_probe_xz.x,
			_body.global_position.y + _config.vault_min_height - 0.05,
			top_probe_xz.z
		)
		var candidate := _raycast(space_state, down_start, down_end, mask)
		var ok := not candidate.is_empty() and (candidate["normal"] as Vector3).dot(Vector3.UP) >= 0.75
		if ok:
			top_hit = candidate
			break

	if top_hit.is_empty():
		_last_debug_snapshot["vault"] = "no_top_ledge"
		return {}

	var ledge_point: Vector3 = top_hit["position"]
	var height := ledge_point.y - _body.global_position.y
	if height < _config.vault_min_height or height > _config.vault_max_height:
		_last_debug_snapshot["vault"] = "out_of_range"
		return {}

	return {
		"hit_point": hit_point,
		"ledge_point": ledge_point,
		"flat_normal": flat_normal,
		"height": height,
	}


func _build_vault_target_result(
	space_state: PhysicsDirectSpaceState3D, front_data: Dictionary, mask: int
) -> Dictionary:
	var hit_point: Vector3 = front_data["hit_point"]
	var ledge_point: Vector3 = front_data["ledge_point"]
	var flat_normal: Vector3 = front_data["flat_normal"]
	var obstacle_height: float = front_data["height"]

	# Hurdles <= vault_max_hurdle_depth vault OVER; wider crates/blocks mantle ONTO top.
	var target_pos: Vector3 = ledge_point + Vector3.UP * 0.04
	var vault_kind := "mantle"
	var max_scan: float = _config.vault_max_hurdle_depth + 0.25
	var over_clear := _raycast(
		space_state,
		Vector3(hit_point.x, ledge_point.y + 0.45, hit_point.z) + flat_normal * 0.15,
		Vector3(hit_point.x, ledge_point.y + 0.45, hit_point.z) - flat_normal * (max_scan + 0.25),
		mask
	).is_empty()

	if over_clear:
		for scan_d: float in [0.55, 0.80, max_scan]:
			var scan_xz := Vector3(hit_point.x, 0.0, hit_point.z) - flat_normal * scan_d
			var drop_hit := _raycast(
				space_state,
				Vector3(scan_xz.x, ledge_point.y + 0.25, scan_xz.z),
				Vector3(scan_xz.x, _body.global_position.y - 2.2, scan_xz.z),
				mask
			)
			if drop_hit.is_empty():
				continue
			var drop_pos: Vector3 = drop_hit["position"]
			var is_past_top: bool = drop_pos.y < ledge_point.y - 0.18
			var level_landing: bool = absf(drop_pos.y - _body.global_position.y) <= 0.65
			if is_past_top and level_landing and _has_capsule_clearance(
				space_state, drop_pos + Vector3.UP * 0.95, _stand_clearance_capsule, mask
			):
				target_pos = drop_pos + Vector3.UP * 0.04
				vault_kind = "hurdle"
				break

	if vault_kind == "mantle" and not _has_capsule_clearance(
		space_state, ledge_point + Vector3.UP * 0.98, _stand_clearance_capsule, mask
	):
		_last_debug_snapshot["vault"] = "blocked_top"
		return {}

	_last_debug_snapshot["vault"] = "%s (%.2fm)" % [vault_kind, obstacle_height]
	return {
		"target_pos": target_pos,
		"apex_y": ledge_point.y + 0.18,
		"wall_normal": flat_normal,
		"height": obstacle_height,
		"kind": vault_kind,
	}


func detect_ledge_grab(facing_dir: Vector3, ledge_regrab_timer: float) -> Dictionary:
	if not _body or not _config or ledge_regrab_timer > 0.0 or facing_dir.length_squared() < 0.01:
		_last_debug_snapshot["ledge"] = "cooldown" if ledge_regrab_timer > 0.0 else "none"
		return {}

	var space_state := _body.get_world_3d().direct_space_state
	var forward := Vector3(facing_dir.x, 0.0, facing_dir.z).normalized()
	var mask := _get_world_mask() | _get_wall_run_mask()
	var wall_hit := _find_ledge_wall_hit(space_state, forward, mask)
	if wall_hit.is_empty():
		_last_debug_snapshot["ledge"] = "no_wall"
		return {}

	return _validate_ledge_top_and_hang(space_state, wall_hit, forward, mask)


func _find_ledge_wall_hit(
	space_state: PhysicsDirectSpaceState3D, forward: Vector3, mask: int
) -> Dictionary:
	for h_frac: float in [0.55, 0.78, 0.35]:
		var probe_y := lerpf(_config.ledge_min_height, _config.ledge_max_height - 0.15, h_frac)
		var origin := _body.global_position + Vector3.UP * probe_y
		var hit := _raycast(
			space_state, origin, origin + forward * _config.ledge_probe_distance, mask
		)
		if not hit.is_empty():
			return hit
	return {}


func _validate_ledge_top_and_hang(
	space_state: PhysicsDirectSpaceState3D, wall_hit: Dictionary, forward: Vector3, mask: int
) -> Dictionary:
	var wall_normal: Vector3 = wall_hit["normal"]
	if absf(wall_normal.dot(Vector3.UP)) > 0.25:
		return {}

	var flat_normal := Vector3(wall_normal.x, 0.0, wall_normal.z).normalized()
	if forward.dot(-flat_normal) < 0.55:
		return {}

	var hit_pt: Vector3 = wall_hit["position"]
	var top_xz := Vector3(hit_pt.x, 0.0, hit_pt.z) - flat_normal * 0.30
	var down_start := Vector3(
		top_xz.x, _body.global_position.y + _config.ledge_max_height + 0.15, top_xz.z
	)
	var down_end := Vector3(
		top_xz.x, _body.global_position.y + _config.ledge_min_height - 0.15, top_xz.z
	)
	var top_hit := _raycast(space_state, down_start, down_end, mask)
	if top_hit.is_empty() or (top_hit["normal"] as Vector3).dot(Vector3.UP) < 0.80:
		_last_debug_snapshot["ledge"] = "no_top_edge"
		return {}

	var ledge_y: float = (top_hit["position"] as Vector3).y
	var height_diff := ledge_y - _body.global_position.y
	if height_diff < _config.ledge_min_height or height_diff > _config.ledge_max_height:
		_last_debug_snapshot["ledge"] = "height_out"
		return {}

	var climb_target := Vector3(top_xz.x, ledge_y + 0.04, top_xz.z)
	var grab_pos := Vector3(
		hit_pt.x + flat_normal.x * _config.ledge_hang_offset,
		ledge_y - _config.ledge_hang_vertical_offset,
		hit_pt.z + flat_normal.z * _config.ledge_hang_offset
	)
	var has_space := _has_capsule_clearance(
		space_state, climb_target + Vector3.UP * 0.92, _stand_clearance_capsule, mask
	) and _has_capsule_clearance(
		space_state, grab_pos + Vector3.UP * 0.85, _hang_clearance_capsule, mask
	)
	if not has_space:
		_last_debug_snapshot["ledge"] = "blocked"
		return {}

	_last_debug_snapshot["ledge"] = "ready (%.2fm)" % height_diff
	return {
		"grab_pos": grab_pos,
		"top_pos": climb_target,
		"ledge_y": ledge_y,
		"wall_normal": flat_normal,
		"height": height_diff,
	}


func probe_ledge_shimmy(
	current_grab_pos: Vector3,
	ledge_y: float,
	wall_normal: Vector3,
	tangent_dir: Vector3
) -> Dictionary:
	if not _body or not _config:
		return {}

	var space_state := _body.get_world_3d().direct_space_state
	var mask := _get_world_mask() | _get_wall_run_mask()
	var test_origin := Vector3(
		current_grab_pos.x + tangent_dir.x * 0.35,
		ledge_y - 0.18,
		current_grab_pos.z + tangent_dir.z * 0.35
	)
	var wall_hit := _raycast(
		space_state,
		test_origin + wall_normal * 0.25,
		test_origin - wall_normal * (_config.ledge_hang_offset + 0.45),
		mask
	)
	if wall_hit.is_empty():
		return {}

	var n: Vector3 = wall_hit["normal"]
	var flat_n := Vector3(n.x, 0.0, n.z).normalized()
	if absf(n.dot(Vector3.UP)) > 0.25 or flat_n.dot(wall_normal) < 0.70:
		return {}

	var hit_pt: Vector3 = wall_hit["position"]
	var new_grab := Vector3(
		hit_pt.x + flat_n.x * _config.ledge_hang_offset,
		ledge_y - _config.ledge_hang_vertical_offset,
		hit_pt.z + flat_n.z * _config.ledge_hang_offset
	)
	var top_xz := Vector3(hit_pt.x, 0.0, hit_pt.z) - flat_n * 0.30
	var top_hit := _raycast(
		space_state,
		Vector3(top_xz.x, ledge_y + 0.55, top_xz.z),
		Vector3(top_xz.x, ledge_y - 0.35, top_xz.z),
		mask
	)
	var valid_shimmy := (
		not top_hit.is_empty()
		and (top_hit["normal"] as Vector3).dot(Vector3.UP) >= 0.80
		and _has_capsule_clearance(
			space_state, new_grab + Vector3.UP * 0.85, _hang_clearance_capsule, mask
		)
	)
	if not valid_shimmy:
		return {}

	return {
		"grab_pos": new_grab,
		"top_pos": Vector3(top_xz.x, (top_hit["position"] as Vector3).y + 0.04, top_xz.z),
		"wall_normal": flat_n,
	}


func can_stand_up() -> bool:
	if not ceiling_cast:
		return true
	ceiling_cast.force_shapecast_update()
	return not ceiling_cast.is_colliding()


func get_floor_slope_info() -> Dictionary:
	if not _body or not _body.is_on_floor():
		return {"normal": Vector3.UP, "angle_deg": 0.0}
	var floor_n := _body.get_floor_normal()
	return {
		"normal": floor_n,
		"angle_deg": rad_to_deg(floor_n.angle_to(Vector3.UP)),
	}


func get_debug_snapshot() -> Dictionary:
	_last_debug_snapshot["can_stand"] = can_stand_up()
	return _last_debug_snapshot.duplicate()


func _raycast(
	space_state: PhysicsDirectSpaceState3D,
	origin: Vector3,
	target: Vector3,
	mask: int
) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(origin, target, mask, [_body.get_rid()])
	query.collide_with_areas = false
	return space_state.intersect_ray(query)


func _has_capsule_clearance(
	space_state: PhysicsDirectSpaceState3D,
	center_pos: Vector3,
	shape: CapsuleShape3D,
	mask: int
) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, center_pos)
	query.collision_mask = mask
	query.exclude = [_body.get_rid()]
	query.collide_with_areas = false
	return space_state.intersect_shape(query, 1).is_empty()


func _get_world_mask() -> int:
	return _config.world_collision_mask if _config else 1


func _get_wall_run_mask() -> int:
	return _config.wall_run_collision_mask if _config else 2
