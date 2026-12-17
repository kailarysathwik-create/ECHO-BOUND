class_name SlideState
extends PlayerState

## Momentum-preserving parkour slide with downhill slope gain, carve steer, and ceiling check.

var _timer: float = 0.0
var _slide_direction: Vector3 = Vector3.FORWARD
var _slide_speed: float = 0.0


func enter() -> void:
	_timer = 0.0
	set_ground_snap(true)

	var horiz_vel := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var entry_speed: float = horiz_vel.length()
	var cfg: MovementConfig = player.config

	_slide_direction = player.get_movement_input()
	if _slide_direction == Vector3.ZERO and entry_speed > 0.25:
		_slide_direction = horiz_vel.normalized()
	elif _slide_direction == Vector3.ZERO:
		_slide_direction = player.get_facing_direction()

	_slide_speed = clampf(
		maxf(entry_speed * cfg.slide_boost_factor, cfg.slide_base_speed),
		cfg.slide_min_exit_speed,
		cfg.slide_max_speed
	)

	player.set_facing_direction(_slide_direction, 1.0, true)
	player.current_speed = _slide_speed
	player.set_collision_stance("slide")
	set_camera_fov(player.parkour_fov, -4.5, cfg.base_spring_length * 0.90)
	player.play_anim("slide", 0.12)


func exit() -> void:
	if player.can_stand_up():
		player.set_collision_stance("stand")
	set_camera_fov(player.base_fov, 0.0)


func physics_update(delta: float) -> void:
	_timer += delta

	if not player.is_on_floor():
		state_machine.change_state("fall")
		return

	if player.has_jump_buffer() and player.can_stand_up():
		player.consume_jump_triggers()
		state_machine.change_state("jump")
		return

	_apply_carve_and_slope(delta)
	if _should_finish_slide():
		_transition_out_of_slide()
		return

	player.apply_gravity(delta)
	player.current_speed = _slide_speed
	player.set_facing_direction(_slide_direction, delta * 0.65)
	var alpha: float = 1.0 - exp(-18.0 * delta)
	player.velocity.x = lerpf(player.velocity.x, _slide_direction.x * _slide_speed, alpha)
	player.velocity.z = lerpf(player.velocity.z, _slide_direction.z * _slide_speed, alpha)
	player.move_and_slide()


func _apply_carve_and_slope(delta: float) -> void:
	var cfg: MovementConfig = player.config
	var steer_input: Vector3 = player.get_movement_input()
	if steer_input != Vector3.ZERO and steer_input.dot(_slide_direction) > -0.25:
		_slide_direction = _slide_direction.slerp(
			steer_input, clampf(cfg.slide_steer_rate * delta, 0.0, 1.0)
		).normalized()

	var floor_n: Vector3 = player.get_floor_normal()
	var slope_horiz := Vector3(floor_n.x, 0.0, floor_n.z)
	var downhill_dot: float = slope_horiz.dot(_slide_direction)

	if downhill_dot > 0.04:
		var boost := downhill_dot * cfg.slide_slope_accel * delta
		_slide_speed = minf(_slide_speed + boost, cfg.slide_max_speed)
		_timer = maxf(0.0, _timer - delta * 0.65)
	elif downhill_dot < -0.04:
		var uphill_drag := (
			(-downhill_dot * cfg.slide_uphill_decel + cfg.slide_flat_friction) * delta
		)
		_slide_speed = maxf(0.0, _slide_speed - uphill_drag)
	else:
		_slide_speed = maxf(0.0, _slide_speed - cfg.slide_flat_friction * delta)


func _should_finish_slide() -> bool:
	var blocked_by_wall: bool = (
		_timer > 0.12
		and player.is_on_wall()
		and Vector2(player.get_real_velocity().x, player.get_real_velocity().z).length() < 1.2
	)
	return (
		_timer >= player.slide_duration
		or _slide_speed <= player.config.slide_min_exit_speed
		or blocked_by_wall
	)


func _transition_out_of_slide() -> void:
	if not player.can_stand_up() or Input.is_action_pressed("crouch"):
		state_machine.change_state("crouch")
	else:
		var input_dir: Vector3 = player.get_movement_input()
		if input_dir == Vector3.ZERO:
			state_machine.change_state("idle")
		elif Input.is_action_pressed("sprint"):
			state_machine.change_state("sprint")
		else:
			state_machine.change_state("walk")
