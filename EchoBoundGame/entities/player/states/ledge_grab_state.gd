class_name LedgeGrabState
extends PlayerState

## Ledge grab, lateral shimmy, climb-up, and release-drop traversal state.

enum SubMode { HANG, CLIMBING }

var _mode: SubMode = SubMode.HANG
var _grab_pos: Vector3 = Vector3.ZERO
var _top_pos: Vector3 = Vector3.ZERO
var _ledge_y: float = 0.0
var _wall_normal: Vector3 = Vector3.ZERO
var _hang_timer: float = 0.0
var _climb_elapsed: float = 0.0
var _climb_start: Vector3 = Vector3.ZERO
var _climb_apex: Vector3 = Vector3.ZERO


func enter() -> void:
	_mode = SubMode.HANG
	_hang_timer = 0.0
	_climb_elapsed = 0.0
	set_ground_snap(false)

	var data: Dictionary = take_pending_ledge()
	if data.is_empty():
		data = player.traversal_detector.detect_ledge_grab(
			player.get_facing_direction(), player.ledge_regrab_timer
		)

	if data.is_empty():
		state_machine.change_state("fall")
		return

	_grab_pos = data["grab_pos"]
	_top_pos = data["top_pos"]
	_ledge_y = data["ledge_y"]
	_wall_normal = data["wall_normal"]

	player.velocity = Vector3.ZERO
	player.current_speed = 0.0
	player.set_facing_direction(-_wall_normal, 1.0, true)
	set_camera_fov(player.base_fov - 2.0, 0.0)
	player.play_anim("ledge_hang", 0.14, 1.0)


func exit() -> void:
	set_camera_fov(player.base_fov, 0.0)


func begin_climb() -> void:
	if _mode == SubMode.CLIMBING:
		return
	_mode = SubMode.CLIMBING
	_climb_elapsed = 0.0
	_climb_start = player.global_position
	_climb_apex = Vector3(
		_climb_start.x,
		maxf(_top_pos.y + 0.12, _climb_start.y + 0.5),
		_climb_start.z
	)
	set_camera_fov(player.parkour_fov, 0.0)
	var climb_rate: float = clampf(0.37 / maxf(player.config.ledge_climb_duration, 0.15), 0.85, 1.35)
	player.play_anim("ledge_climb", 0.08, climb_rate)


func release_drop() -> void:
	player.ledge_regrab_timer = player.config.ledge_regrab_cooldown
	player.velocity = _wall_normal * 1.6 + Vector3.DOWN * 1.2
	state_machine.change_state("fall")


func physics_update(delta: float) -> void:
	if _mode == SubMode.CLIMBING:
		_step_climb(delta)
		return

	_hang_timer += delta
	player.velocity = Vector3.ZERO
	player.global_position = player.global_position.lerp(
		_grab_pos, 1.0 - exp(-20.0 * delta)
	)
	player.set_facing_direction(-_wall_normal, delta)

	if Input.is_action_just_pressed("crouch"):
		release_drop()
		return

	var input_dir: Vector3 = player.get_movement_input()
	if _hang_timer >= 0.10:
		if player.has_jump_buffer() or Input.is_action_just_pressed("jump"):
			player.consume_jump_triggers()
			begin_climb()
			return
		if input_dir != Vector3.ZERO:
			var forward_dot: float = input_dir.dot(-_wall_normal)
			if forward_dot > 0.55 and _hang_timer >= 0.18:
				begin_climb()
				return
			if forward_dot < -0.60 and _hang_timer >= 0.18:
				release_drop()
				return
			_try_shimmy(input_dir, delta)
		else:
			player.play_anim("ledge_hang", 0.14, 1.0)


func _try_shimmy(input_dir: Vector3, delta: float) -> void:
	var right_tangent: Vector3 = Vector3.UP.cross(_wall_normal).normalized()
	var side_amt: float = input_dir.dot(right_tangent)
	if absf(side_amt) < 0.35:
		player.play_anim("ledge_hang", 0.14, 1.0)
		return

	var shimmy_dir: Vector3 = right_tangent * signf(side_amt)
	var step: float = player.config.ledge_shimmy_speed * delta
	var res: Dictionary = player.traversal_detector.probe_ledge_shimmy(
		_grab_pos, _ledge_y, _wall_normal, shimmy_dir * (step / maxf(delta, 0.001) * 0.25)
	)
	if res.is_empty():
		return

	_wall_normal = res["wall_normal"]
	_top_pos = res["top_pos"]
	_grab_pos = _grab_pos.lerp(res["grab_pos"], clampf(step * 4.0, 0.0, 1.0))
	player.current_speed = player.config.ledge_shimmy_speed
	var shim_clip: String = "ledge_shimmy_r" if side_amt > 0.0 else "ledge_shimmy_l"
	var shim_rate: float = clampf(player.config.ledge_shimmy_speed / 2.0, 0.75, 1.35)
	player.play_anim(shim_clip, 0.10, shim_rate)


func _step_climb(delta: float) -> void:
	_climb_elapsed += delta
	var duration: float = maxf(player.config.ledge_climb_duration, 0.12)
	var t: float = clampf(_climb_elapsed / duration, 0.0, 1.0)
	var eased_t: float = 1.0 - pow(1.0 - t, 2.0)

	var p0: Vector3 = _climb_start.lerp(_climb_apex, eased_t)
	var p1: Vector3 = _climb_apex.lerp(_top_pos, eased_t)
	var target_pos: Vector3 = p0.lerp(p1, eased_t)

	if delta > 0.0:
		player.velocity = (target_pos - player.global_position) / delta
	player.move_and_slide()

	if t >= 1.0:
		var forward := -_wall_normal
		var out_speed: float = (
			player.sprint_speed * 0.65 if Input.is_action_pressed("sprint") else player.walk_speed
		)
		player.velocity = Vector3(forward.x * out_speed, 0.0, forward.z * out_speed)
		if player.get_movement_input() == Vector3.ZERO:
			state_machine.change_state("idle")
		elif Input.is_action_pressed("sprint"):
			state_machine.change_state("sprint")
		else:
			state_machine.change_state("walk")
