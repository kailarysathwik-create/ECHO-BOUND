class_name CrouchState
extends PlayerState

## Stealth & low-clearance crouch state with ShapeCast3D ceiling lock.


func enter() -> void:
	player.current_speed = player.crouch_speed
	set_ground_snap(true)
	player.set_collision_stance("crouch")
	set_camera_fov(player.base_fov - 4.0, 0.0, player.config.base_spring_length * 0.92)


func exit() -> void:
	if player.can_stand_up():
		player.set_collision_stance("stand")


func physics_update(delta: float) -> void:
	if not player.is_on_floor():
		state_machine.change_state("fall")
		return

	var wants_stand: bool = not Input.is_action_pressed("crouch")
	if wants_stand and player.can_stand_up():
		var direction_exit: Vector3 = player.get_movement_input()
		if direction_exit == Vector3.ZERO:
			state_machine.change_state("idle")
		elif Input.is_action_pressed("sprint"):
			state_machine.change_state("sprint")
		else:
			state_machine.change_state("walk")
		return

	if player.has_jump_buffer() and player.is_on_floor() and player.can_stand_up():
		player.consume_jump_triggers()
		state_machine.change_state("jump")
		return

	var direction: Vector3 = player.get_movement_input()
	var horiz_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	if direction != Vector3.ZERO and horiz_speed > 0.2:
		player.play_anim("crouch_walk", 0.16, clampf(horiz_speed / 2.2, 0.65, 1.45))
	else:
		player.play_anim("crouch_idle", 0.18, 1.0)

	player.apply_gravity(delta)
	player.apply_ground_movement(direction, player.crouch_speed, delta)
	player.move_and_slide()
