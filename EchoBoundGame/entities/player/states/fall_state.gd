class_name FallState
extends PlayerState

## Airborne descent state with air steering, coyote jump, parkour catch, and landing dip.

var _peak_fall_speed: float = 0.0
var _air_momentum_speed: float = 0.0


func enter() -> void:
	_peak_fall_speed = 0.0
	set_ground_snap(false)
	var horiz_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var input_target: float = (
		player.sprint_speed if Input.is_action_pressed("sprint") else player.walk_speed
	)
	_air_momentum_speed = maxf(horiz_speed, input_target)
	set_camera_fov(player.base_fov, 0.0)
	player.play_anim("fall", 0.18)


func physics_update(delta: float) -> void:
	if player.velocity.y < 0.0:
		_peak_fall_speed = maxf(_peak_fall_speed, -player.velocity.y)

	if player.has_jump_buffer() and player.has_coyote_time():
		player.consume_jump_triggers()
		state_machine.change_state("jump")
		return

	var direction: Vector3 = player.get_movement_input()
	if _try_air_parkour(direction):
		return

	if player.is_on_floor():
		_handle_landing(direction)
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

		if Input.is_action_pressed("jump"):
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


func _handle_landing(direction: Vector3) -> void:
	var horiz_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	if _peak_fall_speed >= 3.2:
		player.camera_rig.trigger_landing_dip(_peak_fall_speed)
	if _peak_fall_speed >= player.hard_landing_speed * 1.15 and horiz_speed >= player.walk_speed * 0.9:
		player.play_anim("land_roll", 0.08, 1.15, 0.50)
	elif _peak_fall_speed >= player.hard_landing_speed:
		player.play_anim("land", 0.08, 1.15, 0.28)

	if not player.can_stand_up():
		state_machine.change_state("crouch")
	elif player.has_jump_buffer():
		player.consume_jump_triggers()
		state_machine.change_state("jump")
	elif Input.is_action_pressed("crouch"):
		var land_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
		state_machine.change_state("slide" if land_speed >= player.walk_speed * 1.15 else "crouch")
	elif direction == Vector3.ZERO:
		state_machine.change_state("idle")
	elif Input.is_action_pressed("sprint"):
		state_machine.change_state("sprint")
	else:
		state_machine.change_state("walk")
