class_name VaultState
extends PlayerState

## Physics-tick quadratic Bezier vault handling thin pass-over hurdles and block mantles.

var _start_pos: Vector3 = Vector3.ZERO
var _apex_pos: Vector3 = Vector3.ZERO
var _end_pos: Vector3 = Vector3.ZERO
var _vault_dir: Vector3 = Vector3.FORWARD
var _duration: float = 0.28
var _elapsed: float = 0.0


func enter() -> void:
	_elapsed = 0.0
	set_ground_snap(false)
	var data: Dictionary = take_pending_vault()
	if data.is_empty():
		data = player.check_vault_target()

	if data.is_empty():
		state_machine.change_state("fall")
		return

	_start_pos = player.global_position
	_end_pos = data["target_pos"]
	var wall_normal: Vector3 = data["wall_normal"]
	_vault_dir = Vector3(-wall_normal.x, 0.0, -wall_normal.z).normalized()
	if _vault_dir.length_squared() < 0.01:
		_vault_dir = player.get_facing_direction()

	var height_diff: float = maxf(0.35, data["height"])
	var apex_y: float = maxf(
		data.get("apex_y", maxf(_start_pos.y, _end_pos.y)),
		maxf(_start_pos.y, _end_pos.y) + clampf(height_diff * 0.35, 0.28, 0.65)
	)
	_apex_pos = Vector3(
		(_start_pos.x + _end_pos.x) * 0.5,
		apex_y,
		(_start_pos.z + _end_pos.z) * 0.5
	)

	var dist: float = _start_pos.distance_to(_end_pos)
	var horiz_speed: float = maxf(Vector2(player.velocity.x, player.velocity.z).length(), 5.8)
	_duration = clampf(dist / horiz_speed, 0.20, 0.42)

	player.set_facing_direction(_vault_dir, 1.0, true)
	set_camera_fov(player.parkour_fov, 0.0)
	var vault_rate: float = clampf(0.40 / maxf(_duration, 0.16), 0.85, 1.55)
	player.play_anim("vault", 0.06, vault_rate)


func exit() -> void:
	set_camera_fov(player.base_fov, 0.0)


func physics_update(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var eased_t: float = 1.0 - pow(1.0 - t, 2.0)
	var p0: Vector3 = _start_pos.lerp(_apex_pos, eased_t)
	var p1: Vector3 = _apex_pos.lerp(_end_pos, eased_t)
	var target_pos: Vector3 = p0.lerp(p1, eased_t)

	if delta > 0.0:
		player.velocity = (target_pos - player.global_position) / delta
	player.move_and_slide()

	if t >= 1.0:
		_finish_vault()


func _finish_vault() -> void:
	var exit_speed: float = (
		player.sprint_speed if Input.is_action_pressed("sprint") else player.vault_exit_speed
	)
	player.velocity = Vector3(_vault_dir.x * exit_speed, 0.0, _vault_dir.z * exit_speed)

	if player.has_jump_buffer():
		player.consume_jump_triggers()
		state_machine.change_state("jump")
	elif not player.is_on_floor():
		state_machine.change_state("fall")
	elif Input.is_action_pressed("sprint"):
		state_machine.change_state("sprint")
	elif player.get_movement_input() != Vector3.ZERO:
		state_machine.change_state("walk")
	else:
		state_machine.change_state("idle")
