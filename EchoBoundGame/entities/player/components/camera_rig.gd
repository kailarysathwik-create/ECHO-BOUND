class_name CameraRig
extends Node

## Modular third-person interpolated camera controller for Kai Vance.
## Handles smooth XZ/Y follow, look-ahead, controller/mouse look, wall-run shoulder
## switching, landing dip, pitch-aware arm length, and dynamic parkour FOV.

var _body: CharacterBody3D
var _pivot: Node3D
var _spring_arm: SpringArm3D
var _camera: Camera3D
var _config: MovementConfig

var _base_pivot_y: float = 1.55
var _stance_offset_y: float = 0.0
var _landing_dip_y: float = 0.0
var _smoothed_cam_pos: Vector3 = Vector3.ZERO
var _look_ahead_offset: Vector3 = Vector3.ZERO

var _target_fov: float = 75.0
var _target_roll_rad: float = 0.0
var _target_shoulder_x: float = 0.38
var _target_spring_len: float = 2.9
var _base_camera_y: float = 0.2


func setup(
	body: CharacterBody3D,
	pivot: Node3D,
	spring_arm: SpringArm3D,
	camera: Camera3D,
	config: MovementConfig
) -> void:
	_body = body
	_pivot = pivot
	_spring_arm = spring_arm
	_camera = camera
	_config = config

	_base_pivot_y = pivot.position.y
	_target_fov = _get_base_fov()
	_target_shoulder_x = config.shoulder_offset_x
	_target_spring_len = config.base_spring_length
	if camera:
		_base_camera_y = camera.position.y
		_target_shoulder_x = (
			camera.position.x
			if absf(camera.position.x) > 0.05
			else config.shoulder_offset_x
		)

	pivot.top_level = true
	pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var start_origin := body.global_position
	_smoothed_cam_pos = Vector3(start_origin.x, start_origin.y + _base_pivot_y, start_origin.z)
	pivot.global_position = _smoothed_cam_pos

	if spring_arm:
		spring_arm.add_excluded_object(body.get_rid())
		spring_arm.collision_mask = config.world_collision_mask | config.wall_run_collision_mask
		spring_arm.spring_length = _target_spring_len


func snap_to_player() -> void:
	if not _body or not _pivot:
		return
	var origin := _body.global_position
	_smoothed_cam_pos = Vector3(origin.x, origin.y + _base_pivot_y + _stance_offset_y, origin.z)
	_look_ahead_offset = Vector3.ZERO
	_landing_dip_y = 0.0
	_pivot.global_position = _smoothed_cam_pos


func apply_mouse_motion(relative: Vector2) -> void:
	if not _config:
		return
	var scale := _get_sens_scale()
	var y_sign := 1.0 if _is_y_inverted() else -1.0
	_rotate_angles(
		-relative.x * _config.mouse_sensitivity * scale,
		y_sign * relative.y * _config.mouse_sensitivity * scale
	)


func process_frame(delta: float, is_grounded: bool, velocity: Vector3) -> void:
	if not _body or not _pivot or not _config:
		return

	_process_controller_look(delta)

	var interp_origin: Vector3 = _body.get_global_transform_interpolated().origin
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var speed := horiz_vel.length()
	var desired_ahead := Vector3.ZERO
	if speed > 1.2:
		var ahead_ratio := clampf(speed / maxf(_config.sprint_speed, 1.0), 0.0, 1.0)
		desired_ahead = horiz_vel.normalized() * (_config.look_ahead_distance * ahead_ratio)

	var ahead_alpha := 1.0 - exp(-_config.look_ahead_damp * delta)
	_look_ahead_offset = _look_ahead_offset.lerp(desired_ahead, ahead_alpha)

	var dip_alpha := 1.0 - exp(-_config.landing_dip_damp * delta)
	_landing_dip_y = lerpf(_landing_dip_y, 0.0, dip_alpha)

	var desired_pos := Vector3(
		interp_origin.x + _look_ahead_offset.x,
		interp_origin.y + _base_pivot_y + _stance_offset_y + _landing_dip_y,
		interp_origin.z + _look_ahead_offset.z
	)

	var xz_alpha := 1.0 - exp(-_config.follow_horiz_damp * delta)
	var h_damp: float = _config.follow_height_damp
	var a_damp: float = _config.air_height_damp
	var y_damp: float = h_damp if is_grounded else a_damp
	var y_alpha := 1.0 - exp(-y_damp * delta)
	_smoothed_cam_pos.x = lerpf(_smoothed_cam_pos.x, desired_pos.x, xz_alpha)
	_smoothed_cam_pos.z = lerpf(_smoothed_cam_pos.z, desired_pos.z, xz_alpha)
	_smoothed_cam_pos.y = lerpf(_smoothed_cam_pos.y, desired_pos.y, y_alpha)
	_pivot.global_position = _smoothed_cam_pos

	var tilt_alpha := 1.0 - exp(-_config.camera_tilt_damp * delta)
	_pivot.rotation.z = lerpf(_pivot.rotation.z, _target_roll_rad, tilt_alpha)

	if _spring_arm:
		var max_down := deg_to_rad(maxf(-_config.min_pitch, 1.0))
		var pitch_factor := clampf(-_pivot.rotation.x / max_down, 0.0, 1.0)
		var arm_goal := _target_spring_len * lerpf(1.0, 0.78, pitch_factor * 0.55)
		var arm_alpha := 1.0 - exp(-_config.spring_length_damp * delta)
		_spring_arm.spring_length = lerpf(_spring_arm.spring_length, arm_goal, arm_alpha)

	if _camera:
		var fov_alpha := 1.0 - exp(-_config.fov_damp_speed * delta)
		_camera.fov = lerpf(_camera.fov, _target_fov, fov_alpha)
		var sh_alpha := 1.0 - exp(-_config.shoulder_damp * delta)
		_camera.position.x = lerpf(_camera.position.x, _target_shoulder_x, sh_alpha)
		_camera.position.y = _base_camera_y


func set_stance_offset(offset_y: float) -> void:
	_stance_offset_y = offset_y


func set_effects(
	fov_delta: float = 0.0,
	roll_degrees: float = 0.0,
	spring_len: float = -1.0,
	shoulder_side: int = 1
) -> void:
	if not _config:
		return
	_target_fov = clampf(_get_base_fov() + fov_delta, 60.0, 110.0)
	_target_roll_rad = deg_to_rad(roll_degrees)
	_target_spring_len = spring_len if spring_len > 0.0 else _config.base_spring_length
	_target_shoulder_x = _config.shoulder_offset_x * float(shoulder_side)


func set_camera_fov(
	fov_value: float,
	roll_degrees: float = 0.0,
	spring_len: float = -1.0,
	shoulder_side: int = 1
) -> void:
	var base: float = _config.base_fov if _config else 75.0
	set_effects(fov_value - base, roll_degrees, spring_len, shoulder_side)


func trigger_landing_dip(impact_speed: float) -> void:
	if not _config:
		return
	var norm := clampf(impact_speed / 12.0, 0.0, 1.0)
	_landing_dip_y = -_config.landing_dip_strength * norm


func get_yaw() -> float:
	return _pivot.rotation.y if _pivot else 0.0


func align_yaw(yaw_rad: float, instant: bool = false) -> void:
	if not _pivot:
		return
	if instant:
		_pivot.rotation.y = yaw_rad


func _process_controller_look(delta: float) -> void:
	var look_vec := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look_vec.length_squared() < 0.0004:
		return
	var scale := _get_sens_scale()
	var y_sign := 1.0 if _is_y_inverted() else -1.0
	_rotate_angles(
		-look_vec.x * _config.controller_look_sensitivity * scale * delta,
		y_sign * look_vec.y * _config.controller_look_sensitivity * scale * delta
	)


func _rotate_angles(yaw_delta: float, pitch_delta: float) -> void:
	if not _pivot or not _config:
		return
	_pivot.rotation.y += yaw_delta
	_pivot.rotation.x = clampf(
		_pivot.rotation.x + pitch_delta,
		deg_to_rad(_config.min_pitch),
		deg_to_rad(_config.max_pitch)
	)


func _get_sens_scale() -> float:
	var gm := get_node_or_null("/root/GameManager")
	return gm.mouse_sensitivity_scale if gm else 1.0


func _get_base_fov() -> float:
	var gm := get_node_or_null("/root/GameManager")
	return gm.base_fov if gm else (_config.base_fov if _config else 75.0)


func _is_y_inverted() -> bool:
	var gm := get_node_or_null("/root/GameManager")
	return gm.invert_camera_y if gm else false
