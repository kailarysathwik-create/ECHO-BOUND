extends Node
## Loads Flow moves and selects them from normal traversal, sprint, and landing events.

const FLOW_SCENE: PackedScene = preload("res://entities/player/flow_moves.glb")
const LOOP_CLIPS: PackedStringArray = [
	"sprint", "crouch_walk", "crouch_idle", "balance_walk", "ledge_hang",
	"ledge_shimmy_right", "ledge_shimmy_left", "bar_swing", "wall_slide",
	"lie_dazed", "fall", "zerog_drift",
]
const FLOW_INPUTS: Dictionary = {
	"flow_sprint": KEY_Z,
	"flow_crouch": KEY_X,
}

var _player: Variant
var _loaded: bool = false
var _crouching: bool = false
var _flow_sprinting: bool = false
var _bar_swinging: bool = false
var _bar_anchor: Vector3 = Vector3.ZERO
var _bar_phase: float = 0.0
var _grapple_active: bool = false
var _grapple_anchor: Vector3 = Vector3.ZERO
var _grapple_body: Object
var _grapple_length: float = 0.0
var _grapple_time: float = 0.0
var _grapple_cooldown: float = 0.0
var _grapple_rope: MeshInstance3D
var _previous_wish: bool = false
var _previous_speed: float = 0.0
var _skid_t: float = 0.0
var _drive_t: float = 0.0
var _skid_cap: float = 6.0
var _skid_accel: float = 14.0
var _base_walk_speed: float = 0.0
var _base_run_speed: float = 0.0


func setup(player: CharacterBody3D) -> void:
	_player = player
	_base_walk_speed = float(_player.get("walk_speed"))
	_base_run_speed = float(_player.get("run_speed"))
	_ensure_inputs()
	_load_animations()


func cancel_traversal() -> void:
	_bar_swinging = false
	if _grapple_active:
		_release_grapple(false)
	if _grapple_rope:
		_grapple_rope.visible = false


func before_step(delta: float, wish: Vector3, flat: Vector3) -> bool:
	if not _loaded or not is_instance_valid(_player):
		return false
	if _bar_swinging:
		return _step_bar_swing(delta)
	_grapple_cooldown = maxf(0.0, _grapple_cooldown - delta)
	if _grapple_active:
		return _step_grapple(delta, wish)
	if Input.is_action_just_pressed("pk_grapple") and _try_grapple():
		return true
	if Input.is_action_just_pressed("pk_jump") and _try_auto_bar_swing():
		return true

	var ground_state: int = int(_player.get("state"))
	if Input.is_action_just_pressed("flow_crouch") and ground_state == 0:
		if not _crouching:
			_crouching = true
			_player.call("_height", 1.1)
		elif _can_stand():
			_crouching = false
			_player.call("_height", 1.8)

	var sprint_requested: bool = (
		bool(_player.get("sprinting")) or Input.is_action_pressed("flow_sprint")
	)
	_flow_sprinting = sprint_requested and wish.length() > 0.1
	_player.set("sprinting", not _crouching and _flow_sprinting)
	_player.set("walk_speed", 3.5 if _crouching else _base_walk_speed)
	_player.set("run_speed", 11.5 if _flow_sprinting else _base_run_speed)
	if _skid_t > 0.0:
		_player.set("run_speed", minf(float(_player.get("run_speed")), _skid_cap))
		_player.set("ground_accel", _skid_accel)
		_player.set("turn_rate", 7.0)
	else:
		_player.set("ground_accel", 18.0 if _drive_t > 0.0 else 45.0)
		_player.set("turn_rate", 14.0)

	var speed: float = flat.length()
	var started: bool = wish.length() > 0.1 and (
		not _previous_wish
		or Input.is_action_just_pressed("flow_sprint")
		or Input.is_action_just_pressed("pk_dash")
	)
	if ground_state == 0 and float(_player.get("timer")) <= 0.0:
		if _flow_sprinting and started and speed < 3.0:
			if str(_player.get("current")) in ["idle", "idle_relaxed"]:
				_player.call("_play", "sprint_start")
				_player.set("timer", 0.7)
		elif _previous_speed > 9.0 and wish.length() < 0.1 and speed > 4.0:
			_player.call("_play", "skid_stop")
			_player.set("timer", 0.85)
			_start_skid(0.85, 14.0)
		elif speed > 6.0 and wish.length() > 0.1:
			var velocity: Vector3 = _player.velocity
			var alignment: float = velocity.normalized().dot(wish.normalized())
			if velocity.length_squared() > 0.001 and alignment < -0.57:
				var facing: Vector3 = _player.get("facing")
				var clip: String = "turn_180_left" if facing.cross(wish).y > 0.0 else "turn_180_right"
				_player.call("_play", clip)
				_player.set("timer", 0.5)
				_start_skid(0.55, 34.0)
			elif velocity.length_squared() > 0.001 and alignment < 0.57:
				var facing: Vector3 = _player.get("facing")
				var side: float = facing.cross(wish).y
				_player.call("_play", "skid_turn_left" if side > 0.0 else "skid_turn_right")
				_player.set("timer", 0.6)
				_start_skid(0.6, 26.0)

	_skid_t = maxf(0.0, _skid_t - delta)
	_drive_t = maxf(0.0, _drive_t - delta)

	_previous_speed = speed
	_previous_wish = wish.length() > 0.1
	return false


func _start_skid(duration: float, acceleration: float) -> void:
	_skid_t = duration
	_drive_t = duration + 0.5
	_skid_cap = 6.0
	_skid_accel = acceleration
	_player.set("ground_accel", acceleration)
	_player.set("turn_rate", 7.0)
	_player.call("_spawn_impact_dust", 10.0)


func _try_grapple() -> bool:
	if _grapple_cooldown > 0.0 or int(_player.get("state")) not in [0, 1]:
		return false
	var camera: Camera3D = _player.get("cam") as Camera3D
	if not camera or not camera.current:
		return false
	var origin: Vector3 = camera.global_position
	var direction: Vector3 = -camera.global_basis.z
	var hit: Dictionary = _player.call("_ray", origin, direction * 38.0)
	if hit.is_empty():
		return false
	var collider: Object = hit.get("collider")
	if not collider is StaticBody3D or collider.is_in_group(&"grapple_forbidden"):
		return false
	var normal: Vector3 = hit.get("normal", Vector3.UP)
	var anchor: Vector3 = hit.get("position", Vector3.ZERO)
	var chest_position: Vector3 = _player.global_position + Vector3.UP * 0.85
	var distance: float = chest_position.distance_to(anchor)
	if normal.y > 0.62 or distance < 3.0 or distance > 38.0:
		return false
	_grapple_anchor = anchor
	_grapple_body = collider
	_grapple_length = distance
	_grapple_time = 0.0
	_grapple_active = true
	_player.set("state", 1)
	_player.set("timer", 0.0)
	_player.call("_play", "bar_swing", 0.1)
	_create_grapple_rope()
	_update_grapple_rope()
	_player.call("_register_combo", "GRAPPLE CATCH")
	return true


func _step_grapple(delta: float, wish: Vector3) -> bool:
	if (
		bool(_player.get("is_reloading"))
		or not is_instance_valid(_grapple_body)
		or _grapple_time > 5.0
	):
		_release_grapple(false)
		return false
	if Input.is_action_just_pressed("pk_grapple") or Input.is_action_just_pressed("pk_jump"):
		_release_grapple(Input.is_action_just_pressed("pk_jump"))
		return true
	_grapple_time += delta
	var flat := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	if wish.length_squared() > 0.01:
		flat = flat.move_toward(wish.normalized() * 4.5, 5.5 * delta)
	else:
		flat = flat.move_toward(Vector3.ZERO, 0.7 * delta)
	_player.velocity.x = flat.x
	_player.velocity.z = flat.z
	if _player.is_on_floor():
		_player.velocity.y = -0.5
	else:
		_player.velocity.y -= float(_player.get("gravity")) * 0.82 * delta
	_player.move_and_slide()
	var chest: Vector3 = _player.global_position + Vector3.UP * 0.85
	var rope_vector: Vector3 = chest - _grapple_anchor
	var distance: float = rope_vector.length()
	if distance > _grapple_length and distance > 0.001:
		var outward: Vector3 = rope_vector / distance
		_player.global_position -= outward * (distance - _grapple_length)
		var outward_speed: float = _player.velocity.dot(outward)
		if outward_speed > 0.0:
			_player.velocity -= outward * outward_speed
	_player.set("state", 1)
	_player.call("_play", "bar_swing")
	_update_grapple_rope()
	return true


func _release_grapple(jump_release: bool) -> void:
	_grapple_active = false
	_grapple_body = null
	_grapple_cooldown = 0.28
	if _grapple_rope:
		_grapple_rope.visible = false
	if not is_instance_valid(_player):
		return
	_player.set("state", 1)
	_player.set("timer", 0.18)
	if jump_release:
		_player.velocity.y = maxf(_player.velocity.y, 2.1)
	_player.call("_play", "swing_release", 0.08)
	_player.call("_register_combo", "GRAPPLE RELEASE")


func _create_grapple_rope() -> void:
	if _grapple_rope:
		_grapple_rope.visible = true
		return
	_grapple_rope = MeshInstance3D.new()
	_grapple_rope.name = "GrappleTether"
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.025
	cylinder.bottom_radius = 0.035
	cylinder.height = 1.0
	cylinder.radial_segments = 6
	_grapple_rope.mesh = cylinder
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.2, 0.9, 1.0)
	material.emission_enabled = true
	material.emission = Color(0.05, 0.7, 1.0)
	material.emission_energy_multiplier = 1.5
	_grapple_rope.material_override = material
	_grapple_rope.top_level = true
	_player.add_child(_grapple_rope)


func _update_grapple_rope() -> void:
	if not _grapple_rope or not _grapple_active:
		return
	var start: Vector3 = _player.global_position + Vector3.UP * 1.28
	var rope: Vector3 = _grapple_anchor - start
	var length: float = rope.length()
	if length < 0.01:
		return
	var rotation := Quaternion(Vector3.UP, rope / length)
	var basis := Basis(rotation).scaled(Vector3(1.0, length, 1.0))
	_grapple_rope.global_transform = Transform3D(basis, start + rope * 0.5)


func get_desired_loco_clip(flat: Vector3, wish: Vector3) -> String:
	if _bar_swinging or not _loaded or not is_instance_valid(_player):
		return ""
	if _crouching:
		var speed: float = flat.length()
		return "crouch_idle" if speed < 1.0 else "crouch_walk"
	if _is_on_beam():
		return "balance_walk"
	if _flow_sprinting and wish.length() > 0.1:
		return "sprint"
	return ""


func after_step(_wish: Vector3, traversal_locked: bool) -> void:
	if traversal_locked or _bar_swinging or not _loaded or not is_instance_valid(_player):
		return
	if int(_player.get("state")) != 0 or float(_player.get("timer")) > 0.0:
		return
	var cur: String = str(_player.get("current"))
	if cur in ["sprint", "crouch_walk", "balance_walk"]:
		var flat_speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
		var run_speed: float = maxf(float(_player.get("run_speed")), 0.1)
		_player.anim.speed_scale = clampf(flat_speed / run_speed, 0.55, 1.18)


func select_jump_clip(flat: Vector3, wish: Vector3, right: Vector3) -> String:
	if not _loaded:
		return ""
	var speed: float = flat.length()
	var forward: float = wish.dot(_player.get("facing"))
	var lateral: float = absf(wish.dot(right))
	if not bool(_player.get("realistic_traversal")) and speed >= 6.0 and lateral >= 0.62:
		return "butterfly_twist"
	if speed >= 7.0 and forward >= 0.65:
		return "front_handspring"
	if speed >= 4.8 and forward >= 0.25:
		return "cat_leap"
	return ""


func _load_animations() -> void:
	var instance: Node = FLOW_SCENE.instantiate()
	var players: Array[Node] = instance.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		push_warning("Flow GLB did not import an AnimationPlayer.")
		instance.free()
		return

	var source: AnimationPlayer = players[0] as AnimationPlayer
	var shared_library: AnimationLibrary = _player.anim.get_animation_library("")
	var library := AnimationLibrary.new()
	if shared_library:
		for existing_name: StringName in shared_library.get_animation_list():
			var existing: Animation = shared_library.get_animation(existing_name).duplicate(true)
			library.add_animation(existing_name, existing)
	_player.anim.stop()
	if _player.anim.get_animation_library(""):
		_player.anim.remove_animation_library("")
	var install_error: Error = _player.anim.add_animation_library("", library)
	if install_error != OK:
		push_warning("Could not create a per-player animation library.")
		instance.free()
		return

	for source_name: String in source.get_animation_list():
		var animation: Animation = source.get_animation(source_name).duplicate(true) as Animation
		var clip_name: String = source_name.trim_suffix("_loop")
		animation.loop_mode = Animation.LOOP_LINEAR if clip_name in LOOP_CLIPS else Animation.LOOP_NONE
		if library.has_animation(clip_name):
			library.remove_animation(clip_name)
		var error: Error = library.add_animation(clip_name, animation)
		if error != OK:
			push_warning("Could not add Flow animation: %s" % clip_name)

	instance.free()
	_loaded = (
		_player.anim.has_animation("sprint")
		and _player.anim.has_animation("front_handspring")
		and _player.anim.has_animation("echo_attune")
	)
	_player.set("current", "")
	_player.call("_play", "idle", 0.0)
	if not _loaded:
		push_warning("Flow animations were not added to Kai's AnimationPlayer.")


func _try_auto_bar_swing() -> bool:
	var ray_origin: Vector3 = _player.global_position + Vector3.UP * 1.2
	var hit: Dictionary = _player.call("_ray", ray_origin, Vector3.UP * 3.0)
	if hit.is_empty():
		return false
	var collider: Object = hit.get("collider")
	if not collider is StaticBody3D or not _has_bar_shape(collider as StaticBody3D):
		return false

	_bar_anchor = hit.position
	_bar_phase = 0.0
	_bar_swinging = true
	_player.velocity = Vector3.ZERO
	_player.set("state", 1)
	_player.call("_play", "bar_swing")
	return true


func _step_bar_swing(delta: float) -> bool:
	if Input.is_action_just_pressed("pk_jump"):
		_bar_swinging = false
		var facing: Vector3 = _player.get("facing")
		_player.velocity = facing * 7.0 + Vector3.UP * 6.0
		_player.set("state", 1)
		_player.set("timer", 0.65)
		_player.call("_play", "swing_release")
		return true

	_bar_phase += delta * 3.2
	var yaw: float = float(_player.get("yaw"))
	var swing_offset := Vector3(
		sin(_bar_phase) * 1.25, -2.2 - cos(_bar_phase) * 0.2, 0.0
	).rotated(Vector3.UP, yaw)
	_player.global_position = _bar_anchor + swing_offset
	_player.velocity = Vector3.ZERO
	_player.set("state", 1)
	_player.call("_play", "bar_swing")
	return true


func _has_bar_shape(body: StaticBody3D) -> bool:
	if body.is_in_group(&"flow_bar"):
		return true
	for node: Node in body.find_children("*", "CollisionShape3D", true, false):
		var collision: CollisionShape3D = node as CollisionShape3D
		if not collision.shape is BoxShape3D:
			continue
		var size: Vector3 = (collision.shape as BoxShape3D).size
		if minf(size.x, size.z) <= 0.5 and maxf(size.x, size.z) >= 1.8 and size.y <= 0.55:
			return true
	return false


func _can_stand() -> bool:
	var hit: Dictionary = _player.call(
		"_ray", _player.global_position + Vector3.UP * 0.2, Vector3.UP * 1.7
	)
	return hit.is_empty()


func _is_on_beam() -> bool:
	for index: int in _player.get_slide_collision_count():
		var collision: KinematicCollision3D = _player.get_slide_collision(index)
		if collision.get_normal().y < 0.7:
			continue
		var collider: Object = collision.get_collider()
		if not collider is StaticBody3D:
			continue
		if collider.is_in_group(&"beam") or _has_beam_shape(collider as StaticBody3D):
			return true
	return false


func _has_beam_shape(body: StaticBody3D) -> bool:
	for node: Node in body.find_children("*", "CollisionShape3D", true, false):
		var collision: CollisionShape3D = node as CollisionShape3D
		if not collision.shape is BoxShape3D:
			continue
		var size: Vector3 = (collision.shape as BoxShape3D).size
		if minf(size.x, size.z) <= 0.5 and maxf(size.x, size.z) >= 2.0 and size.y <= 0.55:
			return true
	return false


func _ensure_inputs() -> void:
	for action: String in FLOW_INPUTS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = FLOW_INPUTS[action]
		InputMap.action_add_event(action, event)
