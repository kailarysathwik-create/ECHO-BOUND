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
const FLOW_INPUTS: Dictionary = {
	"flow_sprint": KEY_Z,
	"flow_crouch": KEY_X,
	"flow_reel": KEY_F,
}

var _player: Variant
var _loaded: bool = false
var _crouching: bool = false
var _flow_sprinting: bool = false
var _reeling: bool = false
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

	if Input.is_action_just_pressed("flow_reel"):
		_reeling = not _reeling
		_reel_index = 0
		_reel_timer = 0.0
	if _reeling:
		_run_reel(delta)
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
	if reel_locked or not _loaded or not is_instance_valid(_player):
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
