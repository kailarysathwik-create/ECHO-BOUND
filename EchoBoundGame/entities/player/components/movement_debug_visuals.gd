class_name MovementDebugVisuals
extends MeshInstance3D

## Toggleable 3D parkour probe indicator rendering rays and target points cleanly.

var _player: Player
var _mesh: ImmediateMesh
var _mat: StandardMaterial3D


func _ready() -> void:
	_mesh = ImmediateMesh.new()
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.no_depth_test = true
	material_override = _mat

	_player = get_parent() as Player
	top_level = true
	global_transform = Transform3D.IDENTITY


func _process(_delta: float) -> void:
	if DisplayServer.get_name() == "headless" or not _player or not _mesh:
		return

	var gm := get_node_or_null("/root/GameManager")
	var show_debug: bool = gm.debug_movement_overlay if gm else true
	visible = show_debug
	if not show_debug:
		return

	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES)

	_draw_ray(_player.wall_ray_left, Color(0.2, 0.95, 0.45), Color(0.45, 0.50, 0.58))
	_draw_ray(_player.wall_ray_right, Color(0.2, 0.95, 0.45), Color(0.45, 0.50, 0.58))
	_draw_ray(_player.forward_wall_ray, Color(0.15, 0.85, 1.0), Color(0.45, 0.50, 0.58))

	var facing: Vector3 = _player.get_facing_direction()
	var snap: Dictionary = _player.traversal_detector.get_debug_snapshot()
	var vault_str: String = str(snap.get("vault", "none"))
	var ledge_str: String = str(snap.get("ledge", "none"))

	var origin_v: Vector3 = _player.global_position + Vector3.UP * 0.65
	var has_vault: bool = "hurdle" in vault_str or "mantle" in vault_str
	var v_color := Color(1.0, 0.82, 0.2) if has_vault else Color(0.35, 0.38, 0.45)
	_line(origin_v, origin_v + facing * 1.15, v_color)

	var origin_l: Vector3 = _player.global_position + Vector3.UP * 1.95
	var l_color := Color(0.10, 0.92, 1.0) if "ready" in ledge_str else Color(0.35, 0.38, 0.45)
	_line(origin_l, origin_l + facing * 0.95, l_color)

	_mesh.surface_end()


func _draw_ray(ray: RayCast3D, hit_color: Color, miss_color: Color) -> void:
	if not ray:
		return
	var start: Vector3 = ray.global_position
	var world_target: Vector3 = ray.to_global(ray.target_position)
	if ray.is_colliding():
		var col: Object = ray.get_collider()
		var designated: bool = _player.traversal_detector.is_designated_wall_run_collider(col)
		var c := hit_color if designated else Color(1.0, 0.28, 0.28)
		_line(start, ray.get_collision_point(), c)
	else:
		_line(start, world_target, miss_color)


func _line(a: Vector3, b: Vector3, color: Color) -> void:
	_mesh.surface_set_color(color)
	_mesh.surface_add_vertex(a)
	_mesh.surface_set_color(color)
	_mesh.surface_add_vertex(b)
