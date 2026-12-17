class_name JumpState
extends PlayerState

## Variable-height jump state preserving sprint/slide momentum with air control.

var _from_wall_jump: bool = false
var _jump_cut_applied: bool = false
var _air_momentum_speed: float = 0.0
var _elapsed: float = 0.0


func enter() -> void:
	_elapsed = 0.0
	_jump_cut_applied = false
	set_ground_snap(false)
	var prev_name: String = (
		state_machine.previous_state.name if state_machine.previous_state else ""
	)
	_from_wall_jump = prev_name == "WallRun" or prev_name == "VerticalWallRun"

	if not _from_wall_jump:
		player.velocity.y = player.jump_velocity
		if prev_name == "Slide":
			var horiz_dir := Vector3(player.velocity.x, 0.0, player.velocity.z)
			if horiz_dir.length_squared() > 0.01:
				var boost: Vector3 = horiz_dir.normalized() * player.slide_jump_boost
				player.velocity.x += boost.x
				player.velocity.z += boost.z

	var horiz_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var input_target: float = (
		player.sprint_speed if Input.is_action_pressed("sprint") else player.walk_speed
	)
	_air_momentum_speed = maxf(horiz_speed, input_target)
	set_camera_fov(
		player.sprint_fov if horiz_speed > player.walk_speed * 1.25 else player.base_fov,
		0.0,
		player.config.sprint_spring_length if Input.is_action_pressed("sprint") else -1.0
	)
	player.play_anim("jump", 0.1)


func physics_update(delta: float) -> void:
	_elapsed += delta
	var released_early: bool = (
		not _from_wall_jump
		and not _jump_cut_applied
		and player.velocity.y > 0.0
		and _elapsed >= delta
		and not Input.is_action_pressed("jump")
	)
	if released_early:
		player.velocity.y *= player.jump_cut_multiplier
		_jump_cut_applied = true

	var direction: Vector3 = player.get_movement_input()
	if _try_air_parkour(direction):
		return

	if player.velocity.y <= 0.0:
		state_machine.change_state("fall")
		return

	player.apply_gravity(delta)
	var base_target: float = (
		player.sprint_speed if Input.is_action_pressed("sprint") else player.walk_speed
	)
	var air_target: float = maxf(_air_momentum_speed, base_target)
	player.apply_air_movement(direction, air_target, delta)
	player.move_and_slide()


func _try_air_parkour(direction: Vector3) -> bool:
	var ledge_data: Dictionary = player.traversal_detector.detect_ledge_grab(
		player.get_facing_direction(), player.ledge_regrab_timer
	)
	if not ledge_data.is_empty():
		player.pending_ledge = ledge_data
		state_machine.change_state("ledgegrab")
		return true

	if direction != Vector3.ZERO:
		var vault_data: Dictionary = player.check_vault_target()
		if not vault_data.is_empty():
			player.pending_vault = vault_data
			state_machine.change_state("vault")
			return true

		if Input.is_action_pressed("jump") or Input.is_action_pressed("sprint"):
			var vert_wall: Dictionary = player.detect_vertical_wall()
			if not vert_wall.is_empty():
				player.pending_wall = vert_wall
				state_machine.change_state("verticalwallrun")
				return true

	var horiz_wall: Dictionary = player.detect_horizontal_wall()
	if not horiz_wall.is_empty():
		player.pending_wall = horiz_wall
		state_machine.change_state("wallrun")
		return true
	return false
