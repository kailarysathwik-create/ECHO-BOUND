class_name VerticalWallRunState
extends PlayerState

## Vertical wall-climb run (from Noshot + DeiranZ) that auto-vaults upon reaching a ledge top.

var _timer: float = 0.0
var _wall_normal: Vector3 = Vector3.ZERO
var _climb_speed: float = 0.0


func enter() -> void:
	_timer = 0.0
	set_ground_snap(false)
	var wall_data: Dictionary = take_pending_wall()
	if wall_data.is_empty():
		wall_data = player.detect_vertical_wall()

	if wall_data.is_empty():
		state_machine.change_state("fall")
		return

	_wall_normal = wall_data["normal"]
	var rise_g := 2.0 * player.gravity * player.gravity_multiplier
	_climb_speed = sqrt(rise_g * player.vertical_wall_run_height) * 0.72
	player.velocity.y = _climb_speed
	player.current_speed = 0.0
	player.set_facing_direction(-_wall_normal, 1.0, true)
	set_camera_fov(player.parkour_fov, 0.0)
	player.play_anim("wall_climb", 0.10, clampf(maxf(_climb_speed, 1.5) / 3.8, 0.75, 1.45))


func exit() -> void:
	set_camera_fov(player.base_fov, 0.0)


func physics_update(delta: float) -> void:
	_timer += delta
	var drain: float = player.wall_stamina_drain * 1.15 * delta
	player.parkour_stamina = maxf(0.0, player.parkour_stamina - drain)

	# Auto-vault or grab ledge onto rooftop as soon as a top edge appears
	var ledge_data: Dictionary = player.traversal_detector.detect_ledge_grab(
		player.get_facing_direction(), player.ledge_regrab_timer
	)
	if not ledge_data.is_empty():
		player.pending_ledge = ledge_data
		state_machine.change_state("ledgegrab")
		return

	var vault_data: Dictionary = player.check_vault_target()
	if not vault_data.is_empty():
		player.pending_vault = vault_data
		state_machine.change_state("vault")
		return

	# Wall kick back off the wall if jump is tapped cleanly after initial frame
	if _timer > 0.12 and Input.is_action_just_pressed("jump"):
		player.mark_wall_jumped(_wall_normal)
		var kick := _wall_normal * player.wall_jump_away_force
		player.velocity = kick + Vector3.UP * player.wall_jump_up_force
		player.set_facing_direction(_wall_normal, 1.0, true)
		state_machine.change_state("jump")
		return

	if _timer >= player.vertical_wall_run_duration or player.parkour_stamina <= 0.0:
		state_machine.change_state("fall")
		return

	var live_wall: Dictionary = player.detect_vertical_wall()
	if live_wall.is_empty():
		state_machine.change_state("fall")
		return

	_wall_normal = live_wall["normal"]
	var t: float = clampf(_timer / player.vertical_wall_run_duration, 0.0, 1.0)
	player.velocity.y = lerpf(_climb_speed, 0.5, t)
	player.play_anim("wall_climb", 0.10, clampf(maxf(player.velocity.y, 1.5) / 3.8, 0.75, 1.45))
	player.velocity.x = -_wall_normal.x * 2.0
	player.velocity.z = -_wall_normal.z * 2.0
	player.move_and_slide()
