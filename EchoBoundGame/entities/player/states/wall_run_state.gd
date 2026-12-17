class_name WallRunState
extends PlayerState

## Surface-normal validated horizontal wall run on designated WallRunSurface geometry.

@export var camera_tilt_deg: float = 11.0

var _timer: float = 0.0
var _wall_side: int = 0
var _wall_normal: Vector3 = Vector3.ZERO
var _run_direction: Vector3 = Vector3.ZERO


func enter() -> void:
	_timer = 0.0
	set_ground_snap(false)
	var wall_data: Dictionary = take_pending_wall()
	if wall_data.is_empty():
		wall_data = player.detect_horizontal_wall()

	if wall_data.is_empty():
		state_machine.change_state("fall")
		return

	_wall_side = wall_data["side"]
	_wall_normal = wall_data["normal"]
	_run_direction = wall_data["along"]

	player.velocity.y = maxf(player.velocity.y, 1.2)
	player.current_speed = player.wall_run_speed
	player.set_facing_direction(_run_direction, 1.0, true)
	set_camera_fov(
		player.parkour_fov,
		camera_tilt_deg * float(_wall_side),
		player.config.sprint_spring_length,
		-_wall_side
	)
	var wr_clip: String = "wall_run_left" if _wall_side < 0 else "wall_run_right"
	var wr_rate: float = clampf(player.wall_run_speed / 6.4, 0.90, 1.45)
	player.play_anim(wr_clip, 0.12, wr_rate)


func exit() -> void:
	set_camera_fov(player.base_fov, 0.0)


func physics_update(delta: float) -> void:
	_timer += delta
	var drain: float = player.wall_stamina_drain * delta
	player.parkour_stamina = maxf(0.0, player.parkour_stamina - drain)

	if _check_wall_run_transitions():
		return

	var live_wall: Dictionary = player.detect_horizontal_wall()
	if live_wall.is_empty():
		state_machine.change_state("fall")
		return

	_wall_side = live_wall["side"]
	_wall_normal = live_wall["normal"]
	_run_direction = live_wall["along"]
	player.set_facing_direction(_run_direction, delta)
	var wr_clip_live: String = "wall_run_left" if _wall_side < 0 else "wall_run_right"
	player.play_anim(wr_clip_live, 0.12, clampf(player.wall_run_speed / 6.4, 0.90, 1.45))
	set_camera_fov(
		player.parkour_fov,
		camera_tilt_deg * float(_wall_side),
		player.config.sprint_spring_length,
		-_wall_side
	)

	var t: float = clampf(_timer / player.wall_run_duration, 0.0, 1.0)
	var grav_scale: float = lerpf(
		player.wall_run_gravity_start, player.wall_run_gravity_end, t
	)
	player.apply_gravity(delta, grav_scale)

	# Keep Kai smoothly pressed along the designated panel while driving forward momentum.
	var desired_vel: Vector3 = _run_direction * player.wall_run_speed - _wall_normal * 1.6
	var alpha: float = 1.0 - exp(-16.0 * delta)
	player.velocity.x = lerpf(player.velocity.x, desired_vel.x, alpha)
	player.velocity.z = lerpf(player.velocity.z, desired_vel.z, alpha)
	player.move_and_slide()


func _check_wall_run_transitions() -> bool:
	if player.has_jump_buffer():
		player.consume_jump_triggers()
		_perform_wall_jump()
		state_machine.change_state("jump")
		return true

	var ledge_data: Dictionary = player.traversal_detector.detect_ledge_grab(
		player.get_facing_direction(), player.ledge_regrab_timer
	)
	if not ledge_data.is_empty():
		player.pending_ledge = ledge_data
		state_machine.change_state("ledgegrab")
		return true

	var vault_data: Dictionary = player.check_vault_target()
	if not vault_data.is_empty():
		player.pending_vault = vault_data
		state_machine.change_state("vault")
		return true

	if _timer >= player.wall_run_duration or player.parkour_stamina <= 0.0:
		state_machine.change_state("fall")
		return true

	if player.is_on_floor() and _timer > 0.12:
		state_machine.change_state("sprint")
		return true

	return false


func _perform_wall_jump() -> void:
	player.mark_wall_jumped(_wall_normal)
	var away: Vector3 = _wall_normal * player.wall_jump_away_force
	var fwd: Vector3 = _run_direction * player.wall_jump_forward_force
	var launch: Vector3 = away + fwd
	player.velocity.x = launch.x
	player.velocity.z = launch.z
	player.velocity.y = player.wall_jump_up_force
	player.set_facing_direction(Vector3(launch.x, 0.0, launch.z), 1.0, true)
