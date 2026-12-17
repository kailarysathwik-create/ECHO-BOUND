class_name SprintState
extends PlayerState

## High-speed ground sprint feeding slides, vaults, and wall-runs.


func enter() -> void:
	player.current_speed = player.sprint_speed
	set_ground_snap(true)
	set_camera_fov(player.sprint_fov, 0.0, player.config.sprint_spring_length)
	var cur_horiz: float = Vector2(player.velocity.x, player.velocity.z).length()
	player.play_locomotion(maxf(cur_horiz, player.walk_speed), 0.0)


func physics_update(delta: float) -> void:
	var direction: Vector3 = player.get_movement_input()
	if _try_exit_sprint(direction):
		return

	var cur_horiz: float = Vector2(player.velocity.x, player.velocity.z).length()
	player.current_speed = cur_horiz
	player.play_locomotion(cur_horiz, delta)
	player.apply_gravity(delta)
	player.apply_ground_movement(direction, player.sprint_speed, delta)
	player.move_and_slide()


func _try_exit_sprint(direction: Vector3) -> bool:
	if not player.is_on_floor():
		var horiz_wall: Dictionary = player.detect_horizontal_wall()
		if not horiz_wall.is_empty():
			player.pending_wall = horiz_wall
			state_machine.change_state("wallrun")
		else:
			state_machine.change_state("fall")
		return true

	if direction != Vector3.ZERO and _try_parkour_obstacle_entry():
		return true

	if player.has_jump_buffer() and player.has_coyote_time():
		player.consume_jump_triggers()
		state_machine.change_state("jump")
		return true

	if Input.is_action_just_pressed("crouch"):
		var horiz_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
		state_machine.change_state("slide" if horiz_speed >= player.walk_speed * 0.9 else "crouch")
		return true

	if direction == Vector3.ZERO or not Input.is_action_pressed("sprint"):
		state_machine.change_state("idle" if direction == Vector3.ZERO else "walk")
		return true
	return false


func _try_parkour_obstacle_entry() -> bool:
	if player.has_jump_buffer() or player.is_on_wall():
		var vault_data: Dictionary = player.check_vault_target()
		if not vault_data.is_empty():
			player.consume_jump_triggers()
			player.pending_vault = vault_data
			state_machine.change_state("vault")
			return true

	if Input.is_action_pressed("jump") and player.is_on_wall():
		var vert_wall: Dictionary = player.detect_vertical_wall()
		if not vert_wall.is_empty():
			player.consume_jump_triggers()
			player.pending_wall = vert_wall
			state_machine.change_state("verticalwallrun")
			return true
	return false
