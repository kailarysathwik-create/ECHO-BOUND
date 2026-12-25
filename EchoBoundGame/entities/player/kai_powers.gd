extends Node
## Contextual powers, transformation sequence, showreel, and ambient idle variation for Kai.

const EMOTES: PackedStringArray = [
	"emote_wave", "emote_stretch", "emote_look", "emote_box", "emote_dance",
]
const REEL: PackedStringArray = [
	"idle_relaxed", "walk", "sprint_start", "front_handspring", "wall_kick",
	"ledge_grab", "ledge_pullup", "grapple_reach", "grapple_catch",
	"grapple_swing", "grapple_release", "grapple_land", "echo_pulse",
	"transform", "roll_land", "kip_up",
]
const HYPER_REEL: PackedStringArray = [
	"surge_sprint", "hover", "slam_dive", "slam_land",
]

@export var ambient_enabled: bool = true
@export_range(0.5, 30.0) var emote_delay: float = 4.0
@export_range(0.0, 30.0) var min_seconds_between_emotes: float = 5.0
@export var emote_weights: PackedFloat32Array = PackedFloat32Array([1, 1, 1, 1, 1])
@export var tier_ambient_enabled: Array[bool] = [true, true, true]

var _player: CharacterBody3D
var _still: float = 0.0
var _since_emote: float = 0.0
var _last_emote: int = -1
var _ambient_playing: bool = false
var _reel_index: int = -1
var _reel_time: float = 0.0
var _reel_clips: PackedStringArray = PackedStringArray()
var _idle_rate: float = 1.0


func setup(player: CharacterBody3D) -> void:
	_player = player


func step(delta: float, wish: Vector3) -> void:
	var state: int = int(_player.get("state"))
	if state == Player.S.RECOVER:
		_ambient_playing = false
		_reel_index = -1
		_still = 0.0
		return
	var intent: bool = _has_intent(wish)
	if intent and (_ambient_playing or _reel_index >= 0):
		_ambient_playing = false
		_reel_index = -1
		if state == Player.S.EMOTE:
			_player.set("state", Player.S.GROUND)
			_player.call("_play", "idle", 0.1)
			state = Player.S.GROUND
	if _handle_actions(state):
		return
	if _reel_index >= 0:
		_reel_time -= delta
		if _reel_time <= 0.0:
			_reel_index += 1
			if _reel_index < _reel_clips.size():
				_start_reel_clip()
			else:
				_reel_index = -1
				_player.set("state", Player.S.GROUND)
				_player.call("_play", "idle", 0.12)
		return
	if _ambient_playing and state != Player.S.EMOTE:
		_ambient_playing = false
		_still = 0.0
	_since_emote += delta
	var tier_index: int = int(_player.get("echo_tier"))
	var enabled: bool = ambient_enabled and tier_index < tier_ambient_enabled.size()
	if not enabled or not tier_ambient_enabled[tier_index] or intent or state != Player.S.GROUND:
		_still = 0.0
		return
	if _player.velocity.length_squared() > 0.1:
		_still = 0.0
		return
	_still += delta
	if _still >= emote_delay and _since_emote >= min_seconds_between_emotes:
		var choice: int = _choose_emote(tier_index)
		if choice >= 0 and _player.anim and _player.anim.has_animation(EMOTES[choice]):
			_last_emote = choice
			_ambient_playing = true
			_player.set("state", Player.S.EMOTE)
			_player.set("timer", _player.anim.get_animation(EMOTES[choice]).length)
			_player.call("_play", EMOTES[choice], 0.14)
			_since_emote = 0.0
			_still = 0.0
			_idle_rate = randf_range(0.92, 1.08)


func after_step() -> void:
	if not _ambient_playing and int(_player.get("state")) == Player.S.GROUND:
		if str(_player.get("current")) in ["idle", "idle_relaxed"]:
			_player.anim.speed_scale = _idle_rate


func trigger_transform_sequence(target_tier: int) -> void:
	_ambient_playing = false
	_reel_index = -1
	_player.call("set_echo_tier", target_tier)
	if _player.anim and _player.anim.has_animation("transform"):
		var clip_len: float = _player.anim.get_animation("transform").length
		_player.set("state", Player.S.EMOTE)
		_player.set("timer", clip_len)
		_player.call("_play", "transform", 0.06)
	_still = 0.0


func _handle_actions(state: int) -> bool:
	if (
		InputMap.has_action("pk_transform")
		and Input.is_action_just_pressed("pk_transform")
		and state == Player.S.GROUND
	):
		var next_tier: int = (int(_player.get("echo_tier")) + 1) % 3
		trigger_transform_sequence(next_tier)
		return true
	if (
		InputMap.has_action("pk_showreel")
		and Input.is_action_just_pressed("pk_showreel")
		and state == Player.S.GROUND
	):
		_reel_clips = REEL.duplicate()
		if int(_player.get("echo_tier")) == 2:
			_reel_clips.append_array(HYPER_REEL)
		_reel_index = 0
		_start_reel_clip()
		return true
	if OS.is_debug_build() and state in [Player.S.GROUND, Player.S.AIR]:
		if InputMap.has_action("pk_debug_heavy") and Input.is_action_just_pressed("pk_debug_heavy"):
			_player.call("begin_kai_recovery", 25.0)
			return true
		if InputMap.has_action("pk_debug_light") and Input.is_action_just_pressed("pk_debug_light"):
			_player.call("apply_impact_damage", 5.0, Vector3.ZERO, "LIGHT HIT")
			_player.call("_play", "hurt_light", 0.06)
			_player.set("timer", 0.5)
			return true
	return false


func _has_intent(wish: Vector3) -> bool:
	if wish.length_squared() > 0.01:
		return true
	for action: String in [
		"pk_jump", "pk_slide", "pk_dash", "pk_air_dash", "pk_dodge_l", "pk_dodge_r",
		"pk_lock", "pk_echo_layer", "pk_pulse", "pk_echo", "pk_grapple", "pk_slowmo",
		"pk_transform", "pk_showreel", "flow_sprint", "flow_crouch", "pk_emote_cycle",
		"pk_emote_1", "pk_emote_2", "pk_emote_3", "pk_emote_4", "pk_emote_5",
		"echo_normal", "echo_moderate", "echo_hyper",
	]:
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			return true
	return false


func _choose_emote(tier: int) -> int:
	var weights: Array[float] = []
	var total: float = 0.0
	for i in EMOTES.size():
		var weight: float = maxf(0.0, emote_weights[i]) if i < emote_weights.size() else 1.0
		if i == _last_emote:
			weight = 0.0
		elif tier == 2 and i >= 3:
			weight *= 1.8
		weights.append(weight)
		total += weight
	if total <= 0.0:
		return -1
	var roll: float = randf() * total
	for i in weights.size():
		roll -= weights[i]
		if roll < 0.0:
			return i
	return -1


func _start_reel_clip() -> void:
	while _reel_index < _reel_clips.size():
		var clip: String = _reel_clips[_reel_index]
		if _player.anim and _player.anim.has_animation(clip):
			var clip_len: float = _player.anim.get_animation(clip).length
			_player.set("state", Player.S.EMOTE)
			_player.set("timer", clip_len + 0.1)
			_player.call("_play", clip, 0.08)
			_reel_time = minf(clip_len, 2.6) + 0.08
			return
		_reel_index += 1
	_reel_index = -1
