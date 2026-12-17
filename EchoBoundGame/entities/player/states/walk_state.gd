class_name WalkState
extends PlayerState

## Ground walk state with speed-scaled gait animation and smooth transitions.


func enter() -> void:
	player.current_speed = player.walk_speed
	set_ground_snap(true)
	set_camera_fov(player.base_fov, 0.0, player.config.base_spring_length)
	var horiz_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	player.play_locomotion(maxf(horiz_speed, 0.8), 0.0)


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
	if direction == Vector3.ZERO:
		state_machine.change_state("idle")
		return

	if Input.is_action_pressed("sprint"):
		state_machine.change_state("sprint")
		return

	var horiz_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	player.current_speed = horiz_speed
	player.play_locomotion(horiz_speed, delta)

	player.apply_gravity(delta)
	player.apply_ground_movement(direction, player.walk_speed, delta)
	player.move_and_slide()
