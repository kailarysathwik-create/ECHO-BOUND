class_name IdleState
extends PlayerState


func enter() -> void:
	player.current_speed = 0.0
	set_ground_snap(true)
	set_camera_fov(player.base_fov, 0.0)
	player.play_locomotion(0.0, 0.0)


func physics_update(delta: float) -> void:
	if not player.is_on_floor():
		state_machine.change_state("fall")
		return

	if player.has_jump_buffer() and player.has_coyote_time():
		player.consume_jump_triggers()
		state_machine.change_state("jump")
		return

	if Input.is_action_just_pressed("crouch"):
		state_machine.change_state("crouch")
		return

	var direction: Vector3 = player.get_movement_input()
	if direction != Vector3.ZERO:
		if Input.is_action_pressed("sprint"):
			state_machine.change_state("sprint")
		else:
			state_machine.change_state("walk")
		return

	var cur_horiz: float = Vector2(player.velocity.x, player.velocity.z).length()
	player.play_locomotion(cur_horiz, delta)
	player.apply_gravity(delta)
	player.apply_ground_movement(Vector3.ZERO, 0.0, delta)
	player.move_and_slide()
