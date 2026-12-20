extends Node
## Loads the Flow animation set and adds its sprint, crouch, beam, and reel controls to Kai.

const FLOW_SCENE: PackedScene = preload("res://entities/player/flow_moves.glb")
const LOOP_CLIPS: PackedStringArray = [
	"sprint", "crouch_walk", "crouch_idle", "balance_walk", "ledge_hang",
	"ledge_shimmy_right", "ledge_shimmy_left", "bar_swing", "wall_slide",
]
const REEL_CLIPS: PackedStringArray = [
	"sprint_start", "sprint", "turn_180_left", "skid_stop", "crouch_idle",
	"crouch_walk", "balance_walk", "front_handspring", "butterfly_twist", "tic_tac",
	"wall_slide", "cat_leap", "ledge_hang", "ledge_shimmy_right",
	"ledge_shimmy_left", "ledge_pullup", "stumble_recover", "bar_swing",
	"swing_release", "kip_up", "turn_180_right", "tic_tac_left",
]
const CONTROLLED_MOVES: Dictionary = {
	"flow_tic_tac": "tic_tac",
	"flow_tic_tac_left": "tic_tac_left",
	"flow_cat_leap": "cat_leap",
	"flow_front_handspring": "front_handspring",
	"flow_butterfly_twist": "butterfly_twist",
	"flow_kip_up": "kip_up",
	"flow_stumble_recover": "stumble_recover",
}
const FLOW_INPUTS: Dictionary = {
	"flow_sprint": KEY_Z,
	"flow_crouch": KEY_X,
	"flow_reel": KEY_F6,
	"flow_tic_tac": KEY_Y,
	"flow_tic_tac_left": KEY_U,
	"flow_cat_leap": KEY_I,
	"flow_front_handspring": KEY_O,
	"flow_butterfly_twist": KEY_P,
	"flow_kip_up": KEY_K,
	"flow_stumble_recover": KEY_L,
	"flow_bar_swing": KEY_B,
}

var _player: Variant
var _loaded: bool = false
var _crouching: bool = false
var _flow_sprinting: bool = false
var _reeling: bool = false
var _bar_swinging: bool = false
var _bar_uses_anchor: bool = false
var _bar_anchor: Vector3 = Vector3.ZERO
var _bar_phase: float = 0.0
var _previous_wish: bool = false
var _previous_speed: float = 0.0
var _reel_index: int = 0
var _reel_timer: float = 0.0
var _base_walk_speed: float = 0.0
var _base_run_speed: float = 0.0


func setup(player: CharacterBody3D) -> void:
	_player = player
	_base_walk_speed = float(_player.get("walk_speed"))
	_base_run_speed = float(_player.get("run_speed"))
	_ensure_inputs()
	_load_animations()


func before_step(delta: float, wish: Vector3, flat: Vector3) -> bool:
	if not _loaded or not is_instance_valid(_player):
		return false
	if _bar_swinging:
		return _step_bar_swing(delta)
	if Input.is_action_just_pressed("flow_bar_swing"):
		_start_bar_swing()
		return true

	if Input.is_action_just_pressed("flow_reel"):
		_reeling = not _reeling
		_reel_index = 0
		_reel_timer = 0.0
	if _reeling:
		_run_reel(delta)
		return true
	var controlled_clip: String = _pressed_controlled_move()
	if not controlled_clip.is_empty():
		_play_controlled_move(controlled_clip, flat)
		return true

	var ground_state: int = int(_player.get("state"))
	if Input.is_action_just_pressed("flow_crouch") and ground_state == 0:
		if not _crouching:
			_crouching = true
			_player.call("_height", 1.1)
		elif _can_stand():
			_crouching = false
			_player.call("_height", 1.8)

	_flow_sprinting = Input.is_action_pressed("flow_sprint") and wish.length() > 0.1
	var current_sprinting: bool = bool(_player.get("sprinting"))
	_player.set("sprinting", not _crouching and (current_sprinting or _flow_sprinting))
	_player.set("walk_speed", 3.5 if _crouching else _base_walk_speed)
	_player.set("run_speed", 11.5 if _flow_sprinting else _base_run_speed)

	var speed: float = flat.length()
	var started: bool = wish.length() > 0.1 and (
		not _previous_wish or Input.is_action_just_pressed("flow_sprint")
	)
	if ground_state == 0 and float(_player.get("timer")) <= 0.0:
		if _flow_sprinting and started and speed < 3.0:
			if str(_player.get("current")) in ["idle", "idle_relaxed"]:
				_player.call("_play", "sprint_start")
				_player.set("timer", 0.7)
		elif _previous_speed > 9.0 and wish.length() < 0.1 and speed > 4.0:
			_player.call("_play", "skid_stop")
			_player.set("timer", 0.85)
		elif speed > 6.0 and wish.length() > 0.1:
			var velocity: Vector3 = _player.velocity
			if velocity.length_squared() > 0.001 and velocity.normalized().dot(wish.normalized()) < -0.5:
				var facing: Vector3 = _player.get("facing")
				var clip: String = "turn_180_left" if facing.cross(wish).y > 0.0 else "turn_180_right"
				_player.call("_play", clip)
				_player.set("timer", 0.5)

	_previous_speed = speed
	_previous_wish = wish.length() > 0.1
	return false


func after_step(wish: Vector3, reel_locked: bool) -> void:
	if reel_locked or _bar_swinging or not _loaded or not is_instance_valid(_player):
		return
	if int(_player.get("state")) != 0 or float(_player.get("timer")) > 0.0:
		return

	var clip: String = ""
	if _crouching:
		var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
		clip = "crouch_idle" if speed < 1.0 else "crouch_walk"
	elif _is_on_beam():
		clip = "balance_walk"
	elif _flow_sprinting and wish.length() > 0.1:
		clip = "sprint"

	if clip.is_empty():
		return
	_player.call("_play", clip)
	var flat_speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var run_speed: float = maxf(float(_player.get("run_speed")), 0.1)
	_player.anim.speed_scale = clampf(flat_speed / run_speed, 0.55, 1.15)


func _load_animations() -> void:
	var instance: Node = FLOW_SCENE.instantiate()
	var players: Array[Node] = instance.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		push_warning("Flow GLB did not import an AnimationPlayer.")
		instance.free()
		return

	var source: AnimationPlayer = players[0] as AnimationPlayer
	var library: AnimationLibrary = _player.anim.get_animation_library("")
	if library == null:
		library = AnimationLibrary.new()
		_player.anim.add_animation_library("", library)

	for source_name: String in source.get_animation_list():
		var animation: Animation = source.get_animation(source_name).duplicate() as Animation
		var clip_name: String = source_name.trim_suffix("_loop")
		animation.loop_mode = Animation.LOOP_LINEAR if clip_name in LOOP_CLIPS else Animation.LOOP_NONE
		if library.has_animation(clip_name):
			library.remove_animation(clip_name)
		var error: Error = library.add_animation(clip_name, animation)
		if error != OK:
			push_warning("Could not add Flow animation: %s" % clip_name)

	instance.free()
	_loaded = _player.anim.has_animation("sprint") and _player.anim.has_animation("front_handspring")
	if not _loaded:
		push_warning("Flow animations were not added to Kai's AnimationPlayer.")


func _run_reel(delta: float) -> void:
	_player.velocity = Vector3.ZERO
	_player.set("state", 0)
	_player.set("timer", 0.5)
	_reel_timer -= delta
	if _reel_timer <= 0.0:
		var clip: String = REEL_CLIPS[_reel_index % REEL_CLIPS.size()]
		_reel_index += 1
		_player.call("_play", clip)
		_reel_timer = minf(_player.anim.get_animation(clip).length, 2.6) + 0.1


func _pressed_controlled_move() -> String:
	for action: String in CONTROLLED_MOVES:
		if Input.is_action_just_pressed(action):
			return str(CONTROLLED_MOVES[action])
	return ""


func _play_controlled_move(clip: String, flat: Vector3) -> void:
	var current_state: int = int(_player.get("state"))
	var facing: Vector3 = _player.get("facing")
	var next_velocity: Vector3 = _player.velocity
	match clip:
		"tic_tac", "tic_tac_left":
			var normal: Vector3 = Vector3.ZERO
			if current_state == 2:
				normal = _player.get("wall_n")
			elif current_state == 7:
				normal = _player.get("climb_n")
			if normal.length() < 0.1:
				normal = -facing
			next_velocity = normal * 7.5 + facing * 2.0 + Vector3.UP * 6.3
			_player.set("state", 1)
			_player.set("wall_cd", 0.3)
			_player.set("climb_cd", 0.3)
			_player.set("flips", 0)
		"cat_leap":
			next_velocity = facing * 7.4 + Vector3.UP * 7.8
			_player.set("state", 1)
			_player.set("wall_cd", 0.25)
			_player.set("flips", 0)
		"front_handspring":
			next_velocity = facing * maxf(flat.length(), 6.0) + Vector3.UP * 6.2
			_player.set("state", 1)
			_player.set("flips", 0)
		"butterfly_twist":
			next_velocity.y = maxf(next_velocity.y, 5.5)
			_player.set("state", 1)
			_player.set("flips", 0)
		"kip_up":
			if current_state in [0, 5]:
				_player.call("_height", 1.8)
				_player.set("state", 0)
				next_velocity = Vector3(facing.x * 1.1, -1.0, facing.z * 1.1)
		"stumble_recover":
			next_velocity.x *= 0.25
			next_velocity.z *= 0.25
			if _player.is_on_floor():
				_player.set("state", 0)
				next_velocity.y = -1.0

	_player.velocity = next_velocity
	_player.call("_play", clip)
	var duration: float = _player.anim.get_animation(clip).length
	_player.set("timer", clampf(duration, 0.25, 1.1))


func _start_bar_swing() -> void:
	var bar: Node3D = _find_nearby_bar()
	_bar_uses_anchor = bar != null
	_bar_anchor = (
		bar.global_position
		if bar
		else _player.global_position + Vector3.UP * 2.2
	)
	_bar_phase = 0.0
	_bar_swinging = true
	_player.velocity = Vector3.ZERO
	_player.set("state", 1)
	_player.call("_play", "bar_swing")


func _step_bar_swing(delta: float) -> bool:
	if Input.is_action_just_pressed("flow_bar_swing") or Input.is_action_just_pressed("pk_jump"):
		_bar_swinging = false
		var facing: Vector3 = _player.get("facing")
		_player.velocity = facing * 7.0 + Vector3.UP * 6.0
		_player.set("state", 1)
		_player.set("timer", 0.65)
		_player.call("_play", "swing_release")
		return true

	_player.set("state", 1)
	_player.velocity = Vector3.ZERO
	if _bar_uses_anchor:
		_bar_phase += delta * 3.2
		var yaw: float = float(_player.get("yaw"))
		var swing_offset := Vector3(
			sin(_bar_phase) * 1.25, -2.2 - cos(_bar_phase) * 0.2, 0.0
		).rotated(Vector3.UP, yaw)
		_player.global_position = _bar_anchor + swing_offset
	_player.call("_play", "bar_swing")
	return true


func _find_nearby_bar() -> Node3D:
	var nearest: Node3D
	var nearest_distance: float = 2.5
	for candidate: Node in get_tree().get_nodes_in_group(&"flow_bar"):
		if not candidate is Node3D:
			continue
		var bar: Node3D = candidate as Node3D
		var distance: float = bar.global_position.distance_to(
			_player.global_position + Vector3.UP * 1.3
		)
		if distance < nearest_distance:
			nearest = bar
			nearest_distance = distance
	return nearest


func _can_stand() -> bool:
	var hit: Dictionary = _player.call(
		"_ray", _player.global_position + Vector3.UP * 0.2, Vector3.UP * 1.7
	)
	return hit.is_empty()


func _is_on_beam() -> bool:
	for index: int in _player.get_slide_collision_count():
		var collider: Object = _player.get_slide_collision(index).get_collider()
		if collider is Node and (collider as Node).is_in_group("beam"):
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
