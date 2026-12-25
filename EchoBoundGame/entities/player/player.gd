# gdlint: disable=max-file-lines
# The existing controller is kept intact while its traversal helpers are separated.
class_name Player
extends CharacterBody3D
## Third-person cel-shaded parkour controller for ECHOBOUND using all 39 parkour_moves.glb clips.
## WASD move, Space jump/vault/mantle/climb/leap/float, C slide, Shift dash, Q/E dodge/leap,
## V slow-motion focus, Tab strafe lock, 1-5 emotes, R respawn, free mouse look + RMB fallback.

enum S { GROUND, AIR, WALL, SLIDE, VAULT, ROLL, DASH, CLIMB, MANTLE, EMOTE, RECOVER, HANG }

const PARKOUR_MODEL_SCENE := preload("res://entities/player/parkour_moves.glb")
const KAI_HERO_SCENE := preload("res://entities/player/kai_hero.glb")
const KAI_ALBEDO_TEX := preload("res://entities/player/kai_albedo.png")
const COURIER_PACK_SCENE := preload("res://assets/characters/courier_pack.glb")
const CelLib := preload("res://materials/cel_material_library.gd")
const ParkourVfxScript := preload("res://entities/player/parkour_vfx.gd")
const InertialSmootherScript := preload("res://entities/player/inertial_smoother.gd")
const FlowExtrasScript := preload("res://entities/player/flow_extras.gd")
const EchoTraversalScript := preload("res://entities/player/echo_traversal.gd")
const EchoStateRigScript := preload("res://entities/player/echo_state_rig.gd")
const FocusManagerScript := preload("res://core/focus_manager.gd")
const LOOPS: PackedStringArray = [
	"idle", "idle_relaxed", "run", "wall_run", "wall_run_left",
	"wall_climb", "antigrav_float", "run_back", "strafe_left", "strafe_right",
	"sprint", "surge_sprint", "crouch_walk", "crouch_idle", "balance_walk", "ledge_hang",
	"ledge_shimmy_right", "ledge_shimmy_left", "bar_swing", "wall_slide",
	"fall", "lie_dazed", "zerog_drift", "hover", "slam_dive",
]
const LAND_AT: Dictionary = {
	"jump": 0.84, "jump_left": 0.84, "antigrav_flip": 0.96, "corkscrew": 1.0,
	"corkscrew_left": 1.0, "wall_kick": 0.9, "wall_kick_left": 0.9,
	"air_dash": 1.0, "dash_left": 0.65, "dash_right": 0.65,
	"side_flip_left": 0.86, "side_flip_right": 0.86, "back_flip": 0.92,
	"wall_leap_left": 0.56, "wall_leap_right": 0.56, "wall_leap_back": 0.56,
}
const HIT_TIMES: Dictionary = {
	"vault": 0.80, "side_vault_right": 0.80, "side_vault_left": 0.80,
	"roll_land": 0.22, "roll_land_left": 0.22, "corkscrew": 1.0,
	"corkscrew_left": 1.0, "antigrav_flip": 0.96, "wall_kick": 0.90,
	"wall_kick_left": 0.90, "air_dash": 0.12, "dash_left": 0.12,
	"dash_right": 0.12, "mantle": 0.88,
}
const BT_WINDOWS: Dictionary = {
	"corkscrew": Vector2(0.34, 0.74), "corkscrew_left": Vector2(0.34, 0.74),
	"antigrav_flip": Vector2(0.34, 0.70), "wall_kick": Vector2(0.36, 0.68),
	"wall_kick_left": Vector2(0.36, 0.68), "wall_leap_left": Vector2(0.12, 0.46),
	"wall_leap_right": Vector2(0.12, 0.46), "wall_leap_back": Vector2(0.12, 0.48),
	"back_flip": Vector2(0.28, 0.66), "side_flip_left": Vector2(0.26, 0.60),
	"side_flip_right": Vector2(0.26, 0.60),
}
const TOON: String = (
	"shader_type spatial; render_mode specular_disabled;"
	+ " uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;"
	+ " uniform bool use_albedo_tex = false;"
	+ " uniform vec3 rim_col = vec3(0.95, 0.62, 0.16);"
	+ " uniform float rim_amt = 0.14;"
	+ " uniform float emit_amt = 0.06;"
	+ " void fragment(){ALBEDO = use_albedo_tex ? texture(albedo_tex, UV).rgb : COLOR.rgb;"
	+ " float nv=clamp(dot(NORMAL,VIEW),0.0,0.999);"
	+ " float rim=step(0.68,1.0-nv);"
	+ " EMISSION=rim_col*rim*rim_amt + ALBEDO*emit_amt;}"
	+ " void light(){float n=dot(NORMAL,LIGHT);"
	+ " float b1=step(0.04,n); float b2=step(0.66,n);"
	+ " vec2 g=fract(FRAGCOORD.xy/5.0)-vec2(0.5);"
	+ " float dots=step(length(g),0.34)*(1.0-b1);"
	+ " vec3 sh=mix(vec3(0.46,0.42,0.72),vec3(0.20,0.18,0.34),dots*0.85);"
	+ " vec3 lit=mix(sh,mix(vec3(0.92,0.93,0.97),vec3(1.03),b2),b1);"
	+ " DIFFUSE_LIGHT+=LIGHT_COLOR*lit*ATTENUATION/PI;}"
)
const OUTLINE: String = (
	"shader_type spatial; render_mode unshaded, cull_front;"
	+ " uniform vec3 col = vec3(0.015, 0.012, 0.028);"
	+ " uniform float w_bias = 0.0;"
	+ " void vertex(){vec4 vp=MODELVIEW_MATRIX*vec4(VERTEX,1.0);"
	+ " vec3 rn=(MODELVIEW_NORMAL_MATRIX*NORMAL).xyz;"
	+ " float nl=length(rn); vec3 vn=(nl>0.0001)?(rn/nl):vec3(0.0,0.0,1.0);"
	+ " vp.xyz+=vn*min(0.0020+w_bias+length(vp.xyz)*0.0009,0.018); POSITION=PROJECTION_MATRIX*vp;}"
	+ " void fragment(){ALBEDO=col;}"
)
const TRICK_CLIPS: PackedStringArray = ["antigrav_flip", "corkscrew", "corkscrew_left"]
const VAULT_CLIPS: PackedStringArray = ["vault", "side_vault_right", "side_vault_left"]
const EMOTE_CLIPS: PackedStringArray = [
	"emote_wave", "emote_stretch", "emote_look", "emote_box", "emote_dance",
]
const ECHO_FLASH_CLIPS: PackedStringArray = [
	"antigrav_flip", "corkscrew", "corkscrew_left", "back_flip",
	"side_flip_left", "side_flip_right", "wall_leap_left",
	"wall_leap_right", "wall_leap_back", "wall_kick", "wall_kick_left",
]
const STATE_NAMES: PackedStringArray = [
	"GROUND", "AIR", "WALL", "SLIDE", "VAULT", "ROLL", "DASH", "CLIMB", "MANTLE", "EMOTE", "RECOVER",
	"HANG",
]

@export var spawn_test_course: bool = true
@export var realistic_traversal: bool = false
@export var walk_speed: float = 4.6
@export var run_speed: float = 9.0
@export var jump_force: float = 6.6
@export var gravity: float = 22.0
@export var roll_impact: float = 12.5
@export var climb_speed: float = 4.4
@export var echo_trails_enabled: bool = false
var ground_accel: float = 45.0
var turn_rate: float = 14.0

var state: S = S.GROUND
var model: Node3D
var anim: AnimationPlayer
var skel: Skeleton3D
var cam := Camera3D.new()
var col := CollisionShape3D.new()
var shape := CapsuleShape3D.new()
var facing: Vector3 = Vector3.FORWARD
var current: String = ""
var flips: int = 0
var tricks: int = 0
var can_dash: bool = true
var timer: float = 0.0
var wall_cd: float = 0.0
var climb_cd: float = 0.0
var hang_cd: float = 0.0
var hang_n: Vector3 = Vector3.ZERO
var hang_top_y: float = 0.0
var wall_entry_spd: float = 6.0
var shake: float = 0.0
var echo_t: float = 0.0
var yaw: float = 0.0
var pitch: float = 0.0
var wall_n: Vector3 = Vector3.ZERO
var vault_from: Vector3 = Vector3.ZERO
var vault_time: float = 0.6
var mantle_from: Vector3 = Vector3.ZERO
var mantle_to: Vector3 = Vector3.ZERO
var mantle_time: float = 0.62
var climb_n: Vector3 = Vector3.ZERO
var dash_dir: Vector3 = Vector3.ZERO
var strafing: bool = false
var wall_right: bool = true
var sprinting: bool = false
var manual_slowmo: bool = false
var bt_intensity: float = 0.0
var slow_t: float = 0.0
var slow_to: float = 1.0
var combo_count: int = 0
var combo_label: String = ""
var combo_timer: float = 0.0
var coyote_t: float = 0.0
var jump_buf_t: float = 0.0
var damage_flash: float = 0.0
var is_reloading: bool = false
var interior_camera_mode: bool = false
var smooth: SkeletonModifier3D
var grav_scale: float = 1.0
var air_ctrl: float = 1.0
var fall_clip: String = "fall"
var outline_mat: ShaderMaterial
var toon_mat: ShaderMaterial
var echo_tier: int = 0
var echo_attuned: bool = false
var resonance: float = 100.0
var field_g: float = 1.0

var _spawn_position: Vector3 = Vector3.ZERO
var _idle_still_t: float = 0.0
var _prev_clip_t: float = 0.0
var _regen_cd: float = 0.0
var _emote_cycle_idx: int = 0
var _health: Node
var _vfx: Node = ParkourVfxScript.new()
var _reload_timer: float = 0.0
var _echo_cd: float = 0.0
var _cam_sphere: SphereShape3D
var _cam_cur_dist: float = 5.5
var _recover_phase: int = 0


var _flow_extras: Node
var _echo_traversal: Node
var _focus: Node
var _tier_meshes: Array = [[], [], []]
var _slam_diving: bool = false
var _tier_fov_punch: float = 0.0
var _vehicle_hit_cd: float = 0.0

func _ready() -> void:
	add_to_group(&"player")
	_spawn_position = global_position
	_ensure_inputs()
	col = ParkourVfxScript.setup_collider(self, col, shape)
	shape = col.shape as CapsuleShape3D
	_setup_character()
	_flow_extras = FlowExtrasScript.new()
	_flow_extras.name = "FlowExtras"
	add_child(_flow_extras)
	_flow_extras.call("setup", self)
	_echo_traversal = EchoTraversalScript.new()
	_echo_traversal.name = "EchoTraversal"
	add_child(_echo_traversal)
	_echo_traversal.call("setup", self)
	ParkourVfxScript.setup_camera(self, cam)
	cam.near = 0.08
	_cam_sphere = SphereShape3D.new()
	_cam_sphere.radius = 0.34
	_health = get_node_or_null("HealthComponent")
	_focus = FocusManagerScript.new()
	_focus.name = "FocusManager"
	add_child(_focus)
	_vfx.name = "ParkourVfx"
	add_child(_vfx)
	_vfx.setup(self, skel)
	var tree := get_tree()
	if tree:
		tree.physics_interpolation = true
	var is_standalone: bool = tree != null and get_parent() == tree.root
	if spawn_test_course or is_standalone:
		_spawn_standalone_course()
	if DisplayServer.get_name() != "headless":
		call_deferred("_capture_mouse")


func _capture_mouse() -> void:
	if is_inside_tree() and not _is_pause_menu_open() and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func respawn() -> void:
	if _flow_extras and _flow_extras.has_method("cancel_traversal"):
		_flow_extras.call("cancel_traversal")
	if _echo_traversal and _echo_traversal.has_method("reset_state"):
		_echo_traversal.call("reset_state")
	Engine.time_scale = 1.0
	bt_intensity = 0.0
	manual_slowmo = false
	slow_t = 0.0
	slow_to = 1.0
	global_position = _spawn_position
	velocity = Vector3.ZERO
	state = S.GROUND
	_recover_phase = 0
	flips = 0
	can_dash = true
	timer = 0.0
	wall_cd = 0.0
	climb_cd = 0.0
	hang_cd = 0.0
	hang_n = Vector3.ZERO
	_vehicle_hit_cd = 0.0
	shake = 0.0
	combo_count = 0
	combo_label = ""
	combo_timer = 0.0
	coyote_t = 0.0
	jump_buf_t = 0.0
	damage_flash = 0.0
	is_reloading = false
	_reload_timer = 0.0
	_regen_cd = 0.0
	_idle_still_t = 0.0
	_cam_cur_dist = 5.5
	var hud := get_node_or_null("PlayerHUD")
	if hud and hud.has_method("hide_reload"):
		hud.hide_reload()
	if _health:
		if _health.has_method("heal_full"):
			_health.heal_full()
		else:
			_health.is_dead = false
			_health.current_health = _health.max_health
			_health.health_changed.emit(_health.current_health, _health.max_health)
	facing = Vector3.FORWARD
	col.disabled = false
	_height(1.8)
	if model:
		model.rotation = Vector3(0.0, atan2(facing.x, facing.z), 0.0)
	var target := global_position + Vector3.UP * 1.3
	var cam_off := Vector3(0.0, 1.1, 5.5).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
	cam.global_position = target + cam_off
	cam.look_at(target)
	reset_physics_interpolation()


func set_respawn_position(position: Vector3) -> void:
	_spawn_position = position
	respawn()


func set_interior_mode(enabled: bool) -> void:
	interior_camera_mode = enabled
	_cam_cur_dist = 2.65 if enabled else 5.5


func get_state_name() -> String:
	return STATE_NAMES[int(state)]


func get_clip_name() -> String:
	return current


func is_in_state(state_label: String) -> bool:
	return get_state_name().to_lower() == state_label.to_lower()


func _input(e: InputEvent) -> void:
	if get_tree() and get_tree().paused:
		return
	if _is_pause_menu_open():
		return
	if e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		var gm := get_node_or_null("/root/GameManager")
		var sens: float = float(gm.mouse_sensitivity_scale) if gm else 1.0
		var inv: float = -1.0 if (gm and gm.invert_camera_y) else 1.0
		yaw -= mm.relative.x * 0.005 * sens
		pitch = clampf(pitch - mm.relative.y * 0.0035 * sens * inv, -0.75, 0.85)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		var click_capture: bool = (
			mb.pressed
			and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT)
		)
		if click_capture and not _is_pause_menu_open():
			if DisplayServer.get_name() != "headless" and not (get_tree() and get_tree().paused):
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _is_pause_menu_open() -> bool:
	var pm := get_node_or_null("PlayerHUD/PauseMenu") as CanvasLayer
	return pm != null and pm.visible


func _physics_process(delta: float) -> void:
	if is_reloading:
		var real_d: float = delta / maxf(Engine.time_scale, 0.05)
		Engine.time_scale = 1.0
		_reload_timer = maxf(0.0, _reload_timer - real_d)
		var pct: float = clampf(1.0 - (_reload_timer / 1.6), 0.0, 1.0)
		var hud := get_node_or_null("PlayerHUD")
		if hud and hud.has_method("show_reload"):
			hud.show_reload(pct)
		if _reload_timer <= 0.0:
			respawn()
		return
	if Input.is_action_just_pressed("respawn"):
		respawn()
		return
	if global_position.y < -25.0:
		respawn()
		return

	_poll_keyboard_look(delta)

	var i := Input.get_vector("pk_left", "pk_right", "pk_fwd", "pk_back")
	var wish := Vector3(i.x, 0.0, i.y).rotated(Vector3.UP, yaw)
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var jump := Input.is_action_just_pressed("pk_jump")
	if jump:
		jump_buf_t = 0.12
	timer -= delta
	_echo_cd = maxf(0.0, _echo_cd - delta)
	_vehicle_hit_cd = maxf(0.0, _vehicle_hit_cd - delta)
	if InputMap.has_action("pk_echo") and Input.is_action_just_pressed("pk_echo"):
		trigger_echo_pulse()
	if InputMap.has_action("echo_normal") and Input.is_action_just_pressed("echo_normal"):
		set_echo_tier(EchoStateRigScript.Tier.NORMAL)
	elif InputMap.has_action("echo_moderate") and Input.is_action_just_pressed("echo_moderate"):
		set_echo_tier(EchoStateRigScript.Tier.MODERATE)
	elif InputMap.has_action("echo_hyper") and Input.is_action_just_pressed("echo_hyper"):
		set_echo_tier(EchoStateRigScript.Tier.HYPER)
	_tier_fov_punch = move_toward(_tier_fov_punch, 0.0, 18.0 * delta)
	wall_cd -= delta
	climb_cd -= delta
	hang_cd = maxf(0.0, hang_cd - delta)
	coyote_t = maxf(0.0, coyote_t - delta)
	jump_buf_t = maxf(0.0, jump_buf_t - delta)
	damage_flash = move_toward(damage_flash, 0.0, delta * 2.5)
	_regen_cd += delta
	if state == S.GROUND and _regen_cd > 4.5 and _health and not _health.is_dead:
		if float(_health.current_health) < float(_health.max_health):
			_health.heal(6.0 * delta)
	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_count = 0
			combo_label = ""
	if Input.is_action_just_pressed("pk_lock"):
		strafing = not strafing
	if Input.is_action_just_pressed("pk_slowmo") and not realistic_traversal and field_g >= 0.6:
		if manual_slowmo:
			manual_slowmo = false
		elif not _focus or float(_focus.get("current_focus")) > 8.0:
			manual_slowmo = true
			_register_combo("FOCUS SLOW-MO")
	elif realistic_traversal:
		manual_slowmo = false
	if _focus and not bool(_focus.call("drain", delta, manual_slowmo)):
		manual_slowmo = false
	sprinting = Input.is_action_pressed("pk_dash") or Input.is_action_pressed("sprint")
	var flow_locked: bool = false
	if _flow_extras:
		flow_locked = bool(_flow_extras.call("before_step", delta, wish, flat))

	var aim := Vector3.FORWARD.rotated(Vector3.UP, yaw) if strafing else wish
	var turn: float = 0.0
	if aim.length() > 0.1 and state in [S.GROUND, S.AIR]:
		var rate: float = (turn_rate if state == S.GROUND else 4.0) * delta
		turn = clampf(facing.signed_angle_to(aim.normalized(), Vector3.UP), -rate, rate)
		facing = facing.rotated(Vector3.UP, turn).normalized()

	var turn_rate: float = (-turn / delta) if delta > 0.0001 else 0.0
	var speed_ratio: float = clampf(flat.length() / maxf(run_speed, 0.1), 0.0, 1.0)
	var lean: float = clampf(turn_rate * 0.03, -0.22, 0.22) * speed_ratio
	model.rotation.z = lerpf(model.rotation.z, lean, 1.0 - exp(-8.0 * delta))

	var right := facing.cross(Vector3.UP)
	var side: float = wish.dot(right)
	var dodge: int = (
		int(Input.is_action_just_pressed("pk_dodge_r"))
		- int(Input.is_action_just_pressed("pk_dodge_l"))
	)
	var lead: String = (
		""
		if not anim.is_playing() or anim.current_animation_position < 0.25
		else "_left"
	)

	if not flow_locked:
		_step_state(delta, wish, flat, jump, right, side, dodge, lead)

	if not state in [S.VAULT, S.MANTLE, S.HANG]:
		var impact: float = -velocity.y
		move_and_slide()
		if state == S.GROUND and is_on_floor() and flat.length() > 1.8:
			var sm := get_node_or_null("/root/SoundManager")
			if sm and sm.has_method("play_step"):
				sm.call("play_step", sprinting)
		if state == S.AIR and is_on_floor():
			_land(impact)
		elif state == S.CLIMB and is_on_floor() and velocity.y < -0.5:
			_land(0.0)
	if _flow_extras:
		_flow_extras.call("after_step", wish, flow_locked)

	model.rotation.y = lerp_angle(
		model.rotation.y, atan2(facing.x, facing.z), 1.0 - exp(-15.0 * delta)
	)
	_check_clip_hits()
	_juice(delta)


func _step_state(
	delta: float,
	wish: Vector3,
	flat: Vector3,
	jump: bool,
	right: Vector3,
	side: float,
	dodge: int,
	lead: String,
) -> void:
	match state:
		S.GROUND:
			_step_ground(delta, wish, flat, jump, right, dodge, lead)
		S.AIR:
			_step_air(delta, wish, flat, jump, right, side, dodge)
		S.WALL:
			_step_wall(delta, wish, jump, right, dodge)
		S.CLIMB:
			_step_climb(delta, wish, jump)
		S.HANG:
			_step_hang(delta, wish, jump)
		S.MANTLE:
			var mk: float = clampf(1.0 - timer / maxf(mantle_time, 0.05), 0.0, 1.0)
			var up_k: float = clampf(mk * 1.45, 0.0, 1.0)
			var xz_k: float = smoothstep(0.32, 1.0, mk)
			var new_pos := Vector3(
				lerpf(mantle_from.x, mantle_to.x, xz_k),
				lerpf(mantle_from.y, mantle_to.y, smoothstep(0.0, 1.0, up_k)),
				lerpf(mantle_from.z, mantle_to.z, xz_k),
			)
			global_position = new_pos
			if timer <= 0.0:
				col.disabled = false
				flips = 0
				state = S.GROUND
				velocity = facing * 3.0
				if not realistic_traversal:
					_vfx.spawn_ring(global_position, Color(0.5, 1.0, 0.94))
		S.SLIDE:
			velocity = facing * 10.0
			velocity.y = -1.0
			var head_hit := _ray(global_position + Vector3.UP * 0.2, Vector3.UP * 1.7)
			if timer <= 0.0 and head_hit.is_empty():
				state = S.GROUND
				_height(1.8)
		S.ROLL:
			velocity = facing * run_speed
			velocity.y = -1.0
			if timer <= 0.0:
				state = S.GROUND
				if anim.has_animation("kip_up"):
					_play("kip_up")
					timer = minf(anim.get_animation("kip_up").length, 0.7)
					_register_combo("KIP-UP")
		S.DASH:
			velocity = dash_dir * 20.0
			if timer <= 0.0:
				state = S.AIR
		S.VAULT:
			var k: float = clampf(1.0 - timer / vault_time, 0.0, 1.0)
			global_position = (
				vault_from + facing * 3.0 * k + Vector3.UP * sin(PI * k) * 0.9
			)
			if timer <= 0.0:
				col.disabled = false
				flips = 0
				state = S.AIR
				velocity = facing * run_speed
		S.EMOTE:
			velocity = Vector3(0.0, -1.0, 0.0)
			var emote_idx: int = _poll_emote_index()
			if emote_idx >= 0:
				_start_emote(emote_idx)
			elif (
				wish.length() > 0.1
				or jump
				or dodge != 0
				or Input.is_action_just_pressed("pk_slide")
				or Input.is_action_just_pressed("pk_dash")
				or not anim.is_playing()
			):
				state = S.GROUND
				_loco(flat)
		S.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 28.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 28.0 * delta)
			if is_on_floor():
				velocity.y = -1.0
			else:
				velocity.y -= gravity * delta
			if timer <= 0.0:
				if _recover_phase == 0 and anim.has_animation("lie_dazed"):
					_recover_phase = 1
					_height(0.85)
					_play("lie_dazed", 0.08)
					timer = clampf(anim.get_animation("lie_dazed").length * 0.35, 0.7, 1.2)
				elif _recover_phase == 0:
					_recover_phase = 1
					timer = 0.35
				elif _recover_phase == 1:
					_recover_phase = 2
					var recover_clip: String = "kip_up"
					if _health and float(_health.current_health) < 45.0:
						recover_clip = "get_up_slow"
					if not anim.has_animation(recover_clip):
						recover_clip = "kip_up" if anim.has_animation("kip_up") else "stumble_recover"
					_play(recover_clip, 0.05)
					timer = clampf(anim.get_animation(recover_clip).length, 0.45, 1.6)
				else:
					_recover_phase = 0
					_height(1.8)
					state = S.GROUND
					velocity = Vector3.ZERO
					_play("idle", 0.08)


func _step_ground(
	delta: float,
	wish: Vector3,
	flat: Vector3,
	jump: bool,
	right: Vector3,
	dodge: int,
	lead: String,
) -> void:
	var tier_spec: Dictionary = EchoStateRigScript.get_spec(echo_tier)
	var spd_mult: float = float(tier_spec["speed_mult"])
	var jmp_mult: float = float(tier_spec["jump_mult"])
	var target_spd: float = (run_speed if sprinting else walk_speed) * spd_mult
	flat = flat.move_toward(wish * target_spd, ground_accel * delta)
	velocity = Vector3(flat.x, -1.0, flat.z)
	if is_on_floor():
		coyote_t = 0.16
	elif coyote_t <= 0.0 and velocity.y < -0.5:
		state = S.AIR
	var emote_idx: int = _poll_emote_index()
	if dodge != 0 and realistic_traversal:
		velocity += right * float(dodge) * 2.8
		timer = 0.34
		_play("skid_turn_right" if dodge > 0 else "skid_turn_left", 0.06)
		_register_combo("SIDESTEP")
	elif dodge != 0:
		velocity = right * float(dodge) * 9.0 + Vector3.UP * 5.5
		state = S.AIR
		coyote_t = 0.0
		_idle_still_t = 0.0
		var sclip: String = "side_flip_right" if dodge > 0 else "side_flip_left"
		_play(sclip, 0.12)
		_slowmo(0.42, 0.25)
		_register_combo("SIDE FLIP")
	elif jump or jump_buf_t > 0.0:
		jump_buf_t = 0.0
		coyote_t = 0.0
		_idle_still_t = 0.0
		if _try_vault():
			_register_combo("VAULT")
		elif _try_mantle():
			_register_combo("ROOF MANTLE")
		else:
			velocity.y = jump_force * jmp_mult
			state = S.AIR
			var flow_jump: String = ""
			if _flow_extras:
				flow_jump = str(_flow_extras.call("select_jump_clip", flat, wish, right))
			_play(flow_jump if not flow_jump.is_empty() else "jump" + lead, 0.16)
	elif Input.is_action_just_pressed("pk_slide") and (sprinting or flat.length() > 5.0):
		_idle_still_t = 0.0
		state = S.SLIDE
		timer = 0.75
		_height(0.9)
		_play("slide" + lead, 0.14)
		_register_combo("POWER SLIDE")
	elif emote_idx >= 0 and flat.length() < 1.2:
		_start_emote(emote_idx)
	elif timer <= 0.0:
		var flow_clip: String = (
			str(_flow_extras.call("get_desired_loco_clip", flat, wish)) if _flow_extras else ""
		)
		if not flow_clip.is_empty():
			if wish.length() > 0.1 or flat.length() >= 1.0:
				_idle_still_t = 0.0
			_loco(flat, flow_clip)
		elif wish.length() > 0.1 or current in LOOPS or not anim.is_playing():
			if wish.length() > 0.1 or flat.length() >= 1.0:
				_idle_still_t = 0.0
				_loco(flat, "")
			else:
				_idle_still_t += delta
				if _idle_still_t > 3.5:
					_play("idle_relaxed")
				else:
					_play("idle")


func _step_air(
	delta: float,
	wish: Vector3,
	flat: Vector3,
	jump: bool,
	right: Vector3,
	side: float,
	dodge: int,
) -> void:
	var tier_spec: Dictionary = EchoStateRigScript.get_spec(echo_tier)
	var target_spd: float = (run_speed if sprinting else walk_speed) * float(tier_spec["speed_mult"])
	if wish != Vector3.ZERO:
		var air_rate: float = (40.0 if flat.length() > target_spd else 14.0) * air_ctrl
		flat = flat.move_toward(wish * target_spd, air_rate * delta)
	velocity.x = flat.x
	velocity.z = flat.z

	var grav_mult: float = float(tier_spec["grav_mult"])
	if _slam_diving:
		velocity.y = -22.0
		_play("slam_dive", 0.06)
		return
	velocity.y -= gravity * grav_scale * grav_mult * delta
	if (
		echo_tier == EchoStateRigScript.Tier.HYPER
		and not realistic_traversal
		and Input.is_action_pressed("pk_jump")
		and velocity.y < -1.2
		and flips >= 1
	):
		velocity.y = maxf(velocity.y, -1.6)
		_play("hover", 0.1)
	if (
		echo_tier == EchoStateRigScript.Tier.HYPER
		and not realistic_traversal
		and Input.is_action_just_pressed("pk_slide")
		and velocity.y < 2.5
	):
		_slam_diving = true
		_vfx.spawn_ring(global_position + Vector3.UP * 0.8, Color(0.36, 1.0, 0.96))
		_register_combo("ECHO SLAM")
		_play("slam_dive", 0.05)
		return

	var n: Vector3 = _wall()
	var dash_pressed: bool = not realistic_traversal and (
		Input.is_action_just_pressed("pk_dash") or Input.is_action_just_pressed("pk_air_dash")
	)
	var auto_grabbed: bool = false
	if dash_pressed and can_dash:
		can_dash = false
		state = S.DASH
		timer = 0.45
		shake = 0.4
		dash_dir = wish.normalized() if wish != Vector3.ZERO else facing
		var dash_clip: String = (
			"dash_right"
			if side > 0.6
			else ("dash_left" if side < -0.6 else "air_dash")
		)
		_play(dash_clip, 0.1)
		_vfx.spawn_ring(global_position + Vector3.UP * 0.9, Color(0.5, 1.0, 0.94))
		_rumble(0.25, 0.5, 0.15)
		_register_combo("AIR DASH")
		auto_grabbed = true
	elif (
		n != Vector3.ZERO
		and not current.begins_with("hurt")
		and wall_cd <= 0.0
		and not (not realistic_traversal and jump and coyote_t <= 0.0 and flips < 1)
		and (flat.length() > 1.8 or (velocity.y < -2.0 and wish.length() > 0.1))
		and velocity.y > -16.0
	):
		state = S.WALL
		flips = 0
		hang_cd = 0.0
		wall_n = n
		wall_entry_spd = clampf(maxf(flat.length(), 4.2), 4.2, 6.8)
		timer = 0.62
		velocity.y = maxf(velocity.y * 0.25 + 1.8, 1.35)
		_register_combo("WALL RUN")
		auto_grabbed = true
	elif (
		hang_cd <= 0.0
		and not current.begins_with("hurt")
		and velocity.y <= 3.8
		and velocity.y > -16.0
		and _try_ledge_hang()
	):
		auto_grabbed = true
	elif climb_cd <= 0.0 and wish.length() > 0.2 and velocity.y > -6.5:
		if _try_mantle():
			flips = 0
			_register_combo("LEDGE MANTLE")
			auto_grabbed = true

	if not auto_grabbed and jump and coyote_t > 0.0:
		coyote_t = 0.0
		jump_buf_t = 0.0
		velocity.y = jump_force
		_play("jump", 0.14)
	elif not realistic_traversal and not auto_grabbed and (jump or dodge != 0) and flips < 1:
		jump_buf_t = 0.0
		flips += 1
		var trick: String = TRICK_CLIPS[tricks % 3]
		tricks += 1
		var combo_title: String = "CORKSCREW" if "corkscrew" in trick else "ANTIGRAV FLIP"
		if dodge != 0 or absf(side) > 0.5:
			var side_val: float = float(dodge) if dodge != 0 else side
			trick = "side_flip_right" if side_val > 0.0 else "side_flip_left"
			combo_title = "SIDE FLIP"
			velocity += right * float(dodge) * 6.0
		elif wish.dot(facing) < -0.5:
			trick = "back_flip"
			combo_title = "BACK FLIP"
		velocity.y = jump_force
		_play(trick, 0.18)
		_slowmo(0.45, 0.28)
		_rumble(0.2, 0.35, 0.12)
		_register_combo(combo_title)
	elif not auto_grabbed and LAND_AT.has(current) and anim.is_playing():
		var catch_t: float = float(LAND_AT[current])
		anim.speed_scale = clampf(
			(catch_t - 0.06 - anim.current_animation_position) / 0.2, 0.0, 1.0
		)
	if field_g < 0.6 and state == S.AIR and current != "zerog_pulse" and current != "zerog_drift":
		_play("zerog_drift", 0.14)
	elif state == S.AIR and velocity.y < -10.0 and not LAND_AT.has(current) and current != fall_clip:
		_play(fall_clip, 0.12)


func _step_wall(
	delta: float,
	wish: Vector3,
	jump: bool,
	right: Vector3,
	dodge: int,
) -> void:
	if hang_cd <= 0.0 and not jump and dodge == 0 and _try_ledge_hang():
		return
	var along := wall_n.cross(Vector3.UP)
	if along.dot(facing) < 0.0:
		along = -along
	facing = facing.slerp(along, 1.0 - exp(-14.0 * delta)).normalized()
	var vy: float = maxf(velocity.y - 8.2 * delta, -2.6)
	var wall_input: bool = wish.length() > 0.1
	var wall_speed: float = clampf(wall_entry_spd, 4.4, 6.8) if wall_input else 2.2
	velocity = along * wall_speed - wall_n
	velocity.y = vy
	wall_right = (-wall_n).dot(right) > 0.0
	var wall_clip: String = "wall_run" if wall_right else "wall_run_left"
	_play(wall_clip if wall_input else "wall_slide")
	if jump or dodge != 0:
		var opposite_hit := _ray(global_position + Vector3.UP, wall_n * 5.2)
		var pressing_across: bool = wish.dot(wall_n) > 0.35 or dodge != 0
		if opposite_hit.is_empty() and dodge == 0:
			velocity = wall_n * 6.5 + along * 4.2 + Vector3.UP * (jump_force * 0.90)
			state = S.AIR
			wall_cd = 0.34
			shake = 0.25
			_play("tic_tac" if wall_right else "tic_tac_left", 0.08)
			_register_combo("TIC-TAC")
		elif not opposite_hit.is_empty() or pressing_across:
			var leap_clip: String = "wall_leap_left" if wall_right else "wall_leap_right"
			var leap_dir := (wall_n * 1.15 + along * 0.72).normalized()
			facing = Vector3(leap_dir.x, 0.0, leap_dir.z).normalized()
			velocity = wall_n * 7.8 + along * 4.8 + Vector3.UP * (jump_force * 0.92)
			state = S.AIR
			wall_cd = 0.28
			shake = 0.3
			_play(leap_clip, 0.08)
			_slowmo(0.42, 0.24)
			if not realistic_traversal:
				_vfx.spawn_ring(global_position + Vector3.UP, Color(0.5, 1.0, 0.94))
			_register_combo("WALL LEAP")
		else:
			velocity = wall_n * 6.5 + along * 4.2 + Vector3.UP * (jump_force * 0.90)
			state = S.AIR
			wall_cd = 0.34
			shake = 0.25
			_play("wall_kick" if wall_right else "wall_kick_left", 0.18)
			_slowmo(0.45, 0.22)
			if not realistic_traversal:
				_vfx.spawn_ring(global_position + Vector3.UP, Color(0.5, 1.0, 0.94))
			_register_combo("WALL KICK")
	elif timer <= 0.0 or _wall() == Vector3.ZERO:
		state = S.AIR
		wall_cd = 0.45


func _step_hang(delta: float, wish: Vector3, jump: bool) -> void:
	velocity = Vector3.ZERO
	var wall_right_dir: Vector3 = facing.cross(Vector3.UP).normalized()
	if jump or wish.dot(facing) > 0.55:
		var top_hit := _ray(global_position + facing * 0.78 + Vector3.UP * 2.5, Vector3.DOWN * 2.0)
		if not top_hit.is_empty() and (top_hit.normal as Vector3).y >= 0.7:
			state = S.MANTLE
			mantle_from = global_position
			mantle_to = (top_hit.position as Vector3) + Vector3.UP * 0.05
			mantle_time = 0.62
			timer = mantle_time
			col.disabled = true
			_play("ledge_pullup", 0.05)
			if anim.has_animation("ledge_pullup"):
				anim.speed_scale = maxf(anim.get_animation("ledge_pullup").length / mantle_time, 0.8)
			_register_combo("LEDGE PULL-UP")
		else:
			state = S.AIR
			hang_cd = 0.32
		return
	if Input.is_action_just_pressed("pk_slide") or wish.dot(facing) < -0.55:
		state = S.AIR
		hang_cd = 0.38
		velocity = -facing * 1.4 + Vector3.DOWN * 1.2
		_play("fall", 0.1)
		return
	var side_amt: float = wish.dot(wall_right_dir)
	if absf(side_amt) > 0.25:
		var move_dir: Vector3 = wall_right_dir * signf(side_amt)
		var wall_probe := _ray(
			global_position + Vector3.UP * 1.5 + move_dir * 0.36, facing * 0.9
		)
		var ledge_probe := _ray(
			global_position + move_dir * 0.36 + facing * 0.58 + Vector3.UP * 2.25,
			Vector3.DOWN * 1.2,
		)
		if not wall_probe.is_empty() and not ledge_probe.is_empty():
			global_position += move_dir * 2.1 * delta
			_play("ledge_shimmy_right" if side_amt > 0.0 else "ledge_shimmy_left")
			return
	_play("ledge_hang")


# gdlint: disable=max-returns
func _try_ledge_hang() -> bool:
	var probes: Array[Vector3] = [facing]
	if wall_n != Vector3.ZERO:
		probes.append((-wall_n).normalized())
	var hit := {}
	for dir_p: Vector3 in probes:
		if dir_p.length_squared() < 0.01:
			continue
		var cand := _ray(global_position + Vector3.UP * 1.55, dir_p * 1.28)
		if not cand.is_empty():
			hit = cand
			break
	if hit.is_empty():
		return false
	var wn: Vector3 = hit.normal as Vector3
	var into := Vector3(-wn.x, 0.0, -wn.z).normalized()
	if absf(wn.y) > 0.35 or into.length() < 0.1:
		return false
	if state != S.WALL and facing.dot(into) < 0.20:
		return false
	var hp: Vector3 = hit.position as Vector3
	var roof_hit := _ray(
		Vector3(hp.x + into.x * 0.44, global_position.y + 3.15, hp.z + into.z * 0.44),
		Vector3.DOWN * 2.35,
	)
	if roof_hit.is_empty() or (roof_hit.normal as Vector3).y < 0.7:
		return false
	var roof_pt: Vector3 = roof_hit.position as Vector3
	var dy: float = roof_pt.y - global_position.y
	if dy < 0.85 or dy > 3.10:
		return false
	if not _ray(roof_pt + Vector3.UP * 0.25, Vector3.UP * 1.55).is_empty():
		return false
	hang_n = wn
	hang_top_y = roof_pt.y
	facing = into
	state = S.HANG
	flips = 0
	can_dash = true
	velocity = Vector3.ZERO
	global_position = Vector3(hp.x + wn.x * 0.34, roof_pt.y - 1.72, hp.z + wn.z * 0.34)
	_play("ledge_hang", 0.06)
	_register_combo("LEDGE HANG")
	return true


# gdlint: enable=max-returns
func _step_climb(_delta: float, _wish: Vector3, _jump: bool) -> void:
	# Vertical sheer-wall climbing removed per design; return cleanly to air state
	state = S.AIR
	climb_cd = 0.25


func _land(impact: float) -> void:
	state = S.GROUND
	flips = 0
	coyote_t = 0.16
	can_dash = true
	anim.speed_scale = 1.0
	timer = 0.18
	if _slam_diving:
		_slam_diving = false
		_play("slam_land" if anim.has_animation("slam_land") else "heavy_land", 0.05)
		timer = 0.38
		shake = 0.85
		_spawn_impact_dust(26.0)
		_vfx.spawn_ring(global_position + Vector3.UP * 0.08, Color(0.36, 1.0, 0.96))
		_rumble(0.45, 0.78, 0.22)
		_register_combo("SLAM IMPACT")
		return
	var is_rolling: bool = impact > roll_impact
	if impact > 24.0:
		state = S.RECOVER
		_recover_phase = 0
		var impact_clip: String = "heavy_land" if anim.has_animation("heavy_land") else "roll_land"
		_play(impact_clip, 0.12)
		timer = clampf(anim.get_animation(impact_clip).length * 0.7, 0.55, 1.25)
		velocity.x = 0.0
		velocity.z = 0.0
		shake = 0.9
		_spawn_impact_dust(impact)
		if not realistic_traversal:
			_vfx.spawn_ring(global_position + Vector3.UP * 0.05, Color(0.5, 0.72, 1.0))
		_rumble(0.42, 0.7, 0.2)
		_register_combo("HARD LANDING")
	elif impact > 17.0 and anim.has_animation("hard_land"):
		_play("hard_land", 0.08)
		shake = maxf(shake, 0.55)
		_spawn_impact_dust(impact)
	elif is_rolling:
		state = S.ROLL
		timer = 0.7
		shake = 0.8
		_play("roll_land" + ("" if tricks % 2 == 0 else "_left"), 0.2)
		_spawn_impact_dust(impact)
		if not realistic_traversal:
			_vfx.spawn_ring(global_position + Vector3.UP * 0.05, Color(0.5, 1.0, 0.94))
		_rumble(0.3, 0.55, 0.16)
		_register_combo("ROLL LANDING")
	elif LAND_AT.has(current):
		smooth.kick(0.14)
		anim.seek(float(LAND_AT[current]), true)
		shake = clampf(impact / 16.0, 0.0, 0.7)
		if impact > 5.0 and not realistic_traversal:
			_vfx.spawn_ring(global_position + Vector3.UP * 0.05, Color(0.5, 1.0, 0.94))
			_rumble(0.15, 0.25, 0.08)
	elif impact > 3.0 and anim.has_animation("land_soft"):
		_play("land_soft", 0.08)

	if impact > 17.0 and _health:
		var mit: float = 0.5 if (is_rolling or Input.is_action_pressed("pk_slide")) else 1.0
		var dmg: float = 100.0 if impact > 36.0 else clampf((impact - 17.0) * 4.5 * mit, 6.0, 95.0)
		apply_impact_damage(dmg, Vector3.ZERO, "HARD IMPACT -%d HP" % int(round(dmg)))
	elif impact > 10.0 and _health:
		var light_damage: float = clampf((impact - 10.0) * 1.2, 1.0, 7.0)
		_health.take_damage(light_damage)
		_regen_cd = 0.0
		damage_flash = maxf(damage_flash, 0.35)
		shake = maxf(shake, 0.18)
		_register_combo("ROUGH LANDING")
		if _health.is_dead:
			trigger_death_reload()


func _spawn_impact_dust(impact: float) -> void:
	if DisplayServer.get_name() == "headless" or not get_parent():
		return
	var dust := CPUParticles3D.new()
	dust.one_shot = true
	dust.emitting = true
	dust.amount = clampi(roundi(impact * 1.5), 8, 36)
	dust.lifetime = 0.65
	dust.explosiveness = 0.95
	dust.direction = Vector3.UP
	dust.spread = 65.0
	dust.initial_velocity_min = 0.7
	dust.initial_velocity_max = 2.5
	dust.gravity = Vector3(0.0, -3.0, 0.0)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.22
	var particle_mesh := SphereMesh.new()
	particle_mesh.radius = 0.07
	particle_mesh.height = 0.14
	var particle_material := StandardMaterial3D.new()
	particle_material.albedo_color = Color(0.52, 0.47, 0.40, 0.58)
	particle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	particle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_mesh.material = particle_material
	dust.mesh = particle_mesh
	get_parent().add_child(dust)
	dust.global_position = global_position + Vector3.UP * 0.05
	get_tree().create_timer(1.0).timeout.connect(dust.queue_free)


func apply_impact_damage(dmg: float, knock_vel: Vector3, combo_tag: String) -> void:
	if is_reloading or not _health or _health.is_dead:
		return
	_health.take_damage(dmg)
	_regen_cd = 0.0
	damage_flash = 1.0
	shake = maxf(shake, 0.85)
	_rumble(0.5, 0.9, 0.28)
	if knock_vel.length_squared() > 0.1:
		velocity += knock_vel
	if not combo_tag.is_empty():
		_register_combo(combo_tag)
	var parent_n := get_parent()
	if parent_n:
		var contracts := parent_n.find_child("FreeRoamContracts", true, false)
		if contracts and contracts.has_method("apply_cargo_shock"):
			contracts.call("apply_cargo_shock", dmg)
	if _health.is_dead:
		trigger_death_reload()


func take_vehicle_impact(vehicle_position: Vector3) -> void:
	if is_reloading or _vehicle_hit_cd > 0.0:
		return
	_vehicle_hit_cd = 1.0
	var knock_dir: Vector3 = global_position - vehicle_position
	knock_dir.y = 0.0
	if knock_dir.length_squared() < 0.001:
		knock_dir = facing
	knock_dir = knock_dir.normalized()
	var side: float = knock_dir.dot(facing.cross(Vector3.UP))
	var hit_clip: String = "hurt_light"
	if side > 0.35:
		hit_clip = "hurt_light_right"
	elif side < -0.35:
		hit_clip = "hurt_light_left"
	velocity = knock_dir * 4.0 + Vector3.UP * 2.6
	state = S.AIR
	timer = 0.45
	shake = maxf(shake, 0.65)
	_play(hit_clip if anim.has_animation(hit_clip) else "stumble_recover", 0.04)
	apply_impact_damage(8.0, Vector3.ZERO, "VEHICLE IMPACT")


func trigger_death_reload() -> void:
	if is_reloading:
		return
	if DisplayServer.get_name() == "headless":
		respawn()
		return
	is_reloading = true
	_reload_timer = 1.6
	Engine.time_scale = 1.0
	bt_intensity = 0.0
	manual_slowmo = false
	velocity = Vector3.ZERO
	var hud := get_node_or_null("PlayerHUD")
	if hud and hud.has_method("show_reload"):
		hud.show_reload(0.0)


func _trace_camera(from: Vector3, motion: Vector3) -> float:
	var world := get_world_3d()
	if not world or not _cam_sphere or motion.length_squared() < 0.0001:
		return 1.0
	var dss := world.direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _cam_sphere
	q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = motion
	q.collision_mask = 3
	q.exclude = [get_rid()]
	var best_t: float = 1.0
	var hit: PackedFloat32Array = dss.cast_motion(q)
	if hit.size() >= 1:
		best_t = clampf(hit[0], 0.0, 1.0)
	var rq := PhysicsRayQueryParameters3D.create(from, from + motion, 3, [get_rid()])
	var rhit: Dictionary = dss.intersect_ray(rq)
	if not rhit.is_empty():
		var hit_d: float = from.distance_to(rhit["position"] as Vector3)
		var m_len: float = motion.length()
		var ray_t: float = clampf((hit_d - 0.28) / maxf(m_len, 0.001), 0.0, 1.0)
		best_t = minf(best_t, ray_t)
	return best_t


func _juice(delta: float) -> void:
	var real_d: float = delta / maxf(Engine.time_scale, 0.05)
	var bt_ease: float = bt_intensity * bt_intensity * (3.0 - 2.0 * bt_intensity)
	var target_h: float = 1.36 if interior_camera_mode else 1.3
	var target := global_position + Vector3.UP * lerpf(target_h, 1.1, bt_ease)
	var cam_yaw: float = yaw + bt_ease * 2.15
	var base_dist: float = 2.65 if interior_camera_mode else 5.5
	var base_h: float = 0.42 if interior_camera_mode else 1.1
	var cam_dist: float = lerpf(base_dist, 4.0, bt_ease)
	var cam_h: float = lerpf(base_h, 0.72, bt_ease)
	var raw_off := Vector3(0.0, cam_h, cam_dist).rotated(Vector3.RIGHT, pitch).rotated(
		Vector3.UP, cam_yaw
	)
	var desired_len: float = raw_off.length()
	var dir_n: Vector3 = raw_off / maxf(desired_len, 0.001)
	var safe_t: float = _trace_camera(target, raw_off)
	var max_safe_len: float = maxf(desired_len * safe_t - 0.06, 0.28)
	if max_safe_len < _cam_cur_dist:
		_cam_cur_dist = max_safe_len
	else:
		_cam_cur_dist = minf(
			max_safe_len, lerpf(_cam_cur_dist, desired_len, 1.0 - exp(-8.0 * real_d))
		)
	var desired_pos: Vector3 = target + dir_n * _cam_cur_dist
	if safe_t < 0.99:
		cam.global_position = desired_pos
	else:
		cam.global_position = cam.global_position.lerp(
			desired_pos, 1.0 - exp(-14.0 * real_d)
		)
	cam.look_at(target)
	var gm := get_node_or_null("/root/GameManager")
	var base_fov_val: float = float(gm.base_fov) if gm else 70.0
	if interior_camera_mode:
		base_fov_val = minf(base_fov_val, 68.0)
	var kick: float = (
		18.0 if state == S.DASH else (8.0 if velocity.length() > 7.4 else 0.0)
	)
	kick -= bt_ease * 8.0
	cam.fov = lerpf(cam.fov, base_fov_val + kick + _tier_fov_punch, 1.0 - exp(-7.0 * real_d))
	shake = move_toward(shake, 0.0, real_d * 3.0)
	cam.h_offset = randf_range(-0.15, 0.15) * shake
	cam.v_offset = randf_range(-0.15, 0.15) * shake
	echo_t -= delta
	var flashy: bool = (
		state in [S.DASH, S.WALL, S.SLIDE, S.VAULT, S.CLIMB, S.MANTLE]
		or (current in ECHO_FLASH_CLIPS and state == S.AIR)
		or bt_intensity > 0.35
	)
	if echo_trails_enabled and flashy and echo_t <= 0.0:
		echo_t = 0.07
		_vfx.spawn_echo(smooth)
	var spd: float = velocity.length()
	var lines_on: bool = not realistic_traversal and (
		spd > 7.4 or state in [S.DASH, S.SLIDE, S.WALL] or bt_intensity > 0.3
	)
	var move_dir := velocity.normalized() if spd > 0.5 else facing
	_vfx.update_speed_lines(delta, lines_on, global_position, move_dir, spd)


func _check_clip_hits() -> void:
	if not anim or not anim.is_playing():
		_prev_clip_t = 0.0
		return
	var pos_t: float = anim.current_animation_position
	if HIT_TIMES.has(current):
		var hit_t: float = float(HIT_TIMES[current])
		if _prev_clip_t < hit_t and pos_t >= hit_t and not realistic_traversal:
			shake = maxf(shake, 0.55)
			_vfx.spawn_ring(global_position + Vector3.UP * 0.05, Color(0.5, 1.0, 0.94))
	_prev_clip_t = pos_t


func _slowmo(amount: float, seconds: float) -> void:
	if realistic_traversal:
		return
	slow_to = amount
	slow_t = seconds


func _process(delta: float) -> void:
	var paused: bool = get_tree() != null and get_tree().paused
	var real: float = delta / maxf(Engine.time_scale, 0.05)
	if not paused:
		slow_t -= real
		var in_bt_win: bool = false
		if state in [S.AIR, S.WALL] and anim and anim.is_playing() and BT_WINDOWS.has(current):
			var win: Vector2 = BT_WINDOWS[current]
			var pos_t: float = anim.current_animation_position
			in_bt_win = pos_t >= win.x and pos_t <= win.y
		var bt_target: float = 1.0 if (in_bt_win or manual_slowmo or slow_t > 0.0) else 0.0
		bt_intensity = lerpf(bt_intensity, bt_target, clampf(real * 8.0, 0.0, 1.0))

		var target_scale: float = 1.0
		if manual_slowmo:
			target_scale = 0.35
		elif slow_t > 0.0:
			target_scale = slow_to
		elif in_bt_win:
			target_scale = 0.40
		Engine.time_scale = move_toward(Engine.time_scale, target_scale, real * 3.5)

	if smooth:
		smooth.t = minf(1.0, smooth.t + delta / smooth.dur)


func _play(n: String, from: float = 0.0) -> void:
	if not anim or not anim.has_animation(n):
		return
	if current == n and n in LOOPS:
		return
	var at: float = from
	var blend_time: float = 0.12
	if not anim.is_playing():
		blend_time = 0.0
	elif n in ["roll_land", "roll_land_left", "mantle", "ledge_pullup"]:
		blend_time = 0.08
	elif current in LOOPS and n in LOOPS:
		blend_time = 0.18
	if current in LOOPS and n in LOOPS and anim.is_playing():
		var old_length: float = anim.get_animation(current).length
		var new_length: float = anim.get_animation(n).length
		if old_length > 0.001 and new_length > 0.001:
			var loop_phase: float = fposmod(anim.current_animation_position, old_length) / old_length
			at = loop_phase * new_length
	if smooth:
		smooth.kick(0.20 if n in LOOPS else 0.14)
	current = n
	_prev_clip_t = at
	anim.speed_scale = 1.0
	anim.play(n, blend_time)
	if at > 0.001:
		anim.seek(at, true)


func _loco(flat: Vector3, flow_override: String = "") -> void:
	if flat.length() < 1.0 and flow_override.is_empty():
		_play("idle")
		return
	var n: String = flow_override if not flow_override.is_empty() else "run"
	if (
		echo_tier >= EchoStateRigScript.Tier.MODERATE
		and sprinting
		and not strafing
		and flat.length() > 6.5
		and anim.has_animation("surge_sprint")
	):
		n = "surge_sprint"
	elif strafing and flat.length() >= 1.0:
		var f := flat.normalized()
		var fwd: float = f.dot(facing)
		if fwd < -0.6:
			n = "run_back"
		elif fwd < 0.6:
			n = "strafe_right" if f.dot(facing.cross(Vector3.UP)) > 0.0 else "strafe_left"
	_play(n)
	if n == "crouch_idle" or n == "idle" or n == "idle_relaxed":
		anim.speed_scale = 1.0
	else:
		anim.speed_scale = clampf(flat.length() / maxf(run_speed, 0.1), 0.55, 1.18)


func _height(h: float) -> void:
	shape.height = h
	col.position.y = h * 0.5


func _ray(from: Vector3, dir: Vector3) -> Dictionary:
	var world := get_world_3d()
	if not world:
		return {}
	var q := PhysicsRayQueryParameters3D.create(from, from + dir, collision_mask, [get_rid()])
	return world.direct_space_state.intersect_ray(q)


func _wall() -> Vector3:
	var right := facing.cross(Vector3.UP)
	var dirs: Array[Vector3] = [right, -right]
	if velocity.y < -0.5:
		dirs.append((right + facing).normalized())
		dirs.append((-right + facing).normalized())
	for side: Vector3 in dirs:
		var hit := _ray(global_position + Vector3.UP, side * 0.95)
		if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.28:
			return hit.normal as Vector3
	return Vector3.ZERO


func _try_vault() -> bool:
	var low_hit := _ray(global_position + Vector3.UP * 0.5, facing * 1.6)
	var high_hit := _ray(global_position + Vector3.UP * 1.4, facing * 2.2)
	if low_hit.is_empty() or not high_hit.is_empty():
		return false
	state = S.VAULT
	vault_time = clampf(3.0 / maxf(velocity.length(), 5.0), 0.4, 0.65)
	timer = vault_time
	vault_from = global_position
	col.disabled = true
	var clip: String = VAULT_CLIPS[tricks % 3]
	tricks += 1
	_play(clip, 0.1)
	anim.speed_scale = 0.8 / vault_time
	return true


func _try_mantle() -> bool:
	var from_climb: bool = state == S.CLIMB
	var chest_hit := _ray(global_position + Vector3.UP * 1.15, facing * 1.2)
	var roof_hit: Dictionary = {}
	var into := Vector3.ZERO
	if not chest_hit.is_empty():
		var wn: Vector3 = chest_hit.normal as Vector3
		into = Vector3(-wn.x, 0.0, -wn.z).normalized()
		var ok_face: bool = absf(wn.y) <= 0.35 and into.length() >= 0.1 and facing.dot(into) >= 0.45
		if ok_face and _ray(global_position + Vector3.UP * 2.65, into * 1.35).is_empty():
			var hp: Vector3 = chest_hit.position as Vector3
			var p_top := Vector3(hp.x + into.x * 0.48, global_position.y + 2.65, hp.z + into.z * 0.48)
			roof_hit = _ray(p_top, Vector3.DOWN * 1.7)
	var valid_roof: bool = not roof_hit.is_empty() and (roof_hit.normal as Vector3).y >= 0.7
	var roof_pt: Vector3 = roof_hit.position as Vector3 if valid_roof else Vector3.ZERO
	var dy: float = roof_pt.y - global_position.y
	if not valid_roof or dy < 0.95 or dy > 2.55:
		return false

	facing = into
	state = S.MANTLE
	mantle_from = global_position
	mantle_to = roof_pt + Vector3.UP * 0.05
	mantle_time = clampf(0.48 + dy * 0.12, 0.55, 0.8)
	timer = mantle_time
	col.disabled = true
	velocity = Vector3.ZERO
	_play("ledge_pullup" if from_climb else "mantle", 0.06)
	anim.speed_scale = 1.0 / mantle_time
	return true


func _try_climb(_wish: Vector3, _from_jump_press: bool) -> bool:
	# Vertical wall climbing intentionally removed; keep wall-run and ledge mantle only
	return false


func _poll_emote_index() -> int:
	for idx in EMOTE_CLIPS.size():
		if Input.is_action_just_pressed("pk_emote_" + str(idx + 1)):
			return idx
	if InputMap.has_action("pk_emote_cycle") and Input.is_action_just_pressed("pk_emote_cycle"):
		var cur_i: int = _emote_cycle_idx
		_emote_cycle_idx = (_emote_cycle_idx + 1) % EMOTE_CLIPS.size()
		return cur_i
	return -1


func _rumble(weak: float, strong: float, dur: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm and not gm.controller_vibration:
		return
	if not Input.get_connected_joypads().is_empty():
		Input.start_joy_vibration(0, weak, strong, dur)


func _start_emote(idx: int) -> void:
	if idx < 0 or idx >= EMOTE_CLIPS.size():
		return
	var clip: String = EMOTE_CLIPS[idx]
	state = S.EMOTE
	timer = 3.2
	_idle_still_t = 0.0
	_play(clip, 0.0)
	_register_combo(clip.to_upper().replace("_", " "))


func trigger_echo_pulse() -> void:
	if _echo_cd > 0.0 or is_reloading:
		return
	_echo_cd = 2.6
	if _vfx and _vfx.has_method("spawn_echo_sonar"):
		_vfx.call("spawn_echo_sonar", global_position)
	var sm := get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("play_sfx"):
		sm.call("play_sfx", "echo", -4.0)
	_register_combo("ECHO SENSE")
	var beacons: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"interactable"):
		if n is Node3D and global_position.distance_to((n as Node3D).global_position) < 55.0:
			beacons += 1
	var hud := get_node_or_null("PlayerHUD")
	if hud and hud.has_method("show_alert"):
		var txt := "ECHO PULSE ACTIVE — %d NEARBY SIGNALS DETECTED" % beacons
		hud.show_alert(txt, false, 2.0)


func _register_combo(title: String) -> void:
	combo_count += 1
	combo_label = title
	combo_timer = 4.0
	if _focus:
		_focus.call("reward_combo", title)
	var sm := get_node_or_null("/root/SoundManager")
	var hud := get_node_or_null("PlayerHUD")
	var word: String = ""
	var col := Color(1.0, 0.86, 0.14)
	if "GRAPPLE" in title:
		word = "THWIP!"
		col = Color(0.24, 0.94, 1.0)
		if sm:
			sm.call("play_sfx", "grapple", -4.0)
	elif "VAULT" in title:
		word = "VAULT!"
		if sm:
			sm.call("play_sfx", "vault", -5.0)
	elif "SLIDE" in title:
		word = "SWOOSH!"
		col = Color(0.24, 0.92, 1.0)
		if sm:
			sm.call("play_sfx", "slide", -5.0)
	elif "WALL" in title or "FLIP" in title or "LEAP" in title:
		word = "ZIP!"
		col = Color(0.24, 0.92, 1.0)
		if sm:
			sm.call("play_sfx", "jump", -5.0)
	elif "IMPACT" in title or "STRIKE" in title or "TRAFFIC" in title:
		word = "BAM!"
		col = Color(1.0, 0.34, 0.28)
		if sm:
			sm.call("play_sfx", "hit", -3.0)
	elif "ECHO" in title:
		word = "ECHO!"
		col = Color(0.28, 0.96, 1.0)
	elif "BEACON" in title or "DODGE" in title:
		word = "BOOM!"
		col = Color(1.0, 0.88, 0.22)
		if sm:
			sm.call("play_sfx", "beacon", -4.0)
	if not word.is_empty() and hud and hud.has_method("spawn_comic_callout"):
		hud.spawn_comic_callout(word, col)


func _poll_keyboard_look(delta: float) -> void:
	var gm := get_node_or_null("/root/GameManager")
	var inv: float = -1.0 if (gm and gm.invert_camera_y) else 1.0
	var key_lr: float = Input.get_axis("look_left", "look_right")
	var key_ud: float = Input.get_axis("look_up", "look_down")
	if not Input.get_connected_joypads().is_empty():
		var dz: float = float(gm.gamepad_deadzone) if gm else 0.15
		var rx: float = Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		var ry: float = Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
		var mag: float = Vector2(rx, ry).length()
		if mag > dz:
			var sc: float = pow(clampf((mag - dz) / maxf(1.0 - dz, 0.05), 0.0, 1.0), 1.45) / mag
			var gp_sens: float = float(gm.gamepad_sensitivity_scale) if gm else 1.4
			yaw -= rx * sc * 3.0 * gp_sens * delta
			pitch = clampf(pitch - ry * sc * 2.2 * gp_sens * inv * delta, -0.65, 0.80)
			return
	if absf(key_lr) > 0.01 or absf(key_ud) > 0.01:
		var sens: float = float(gm.mouse_sensitivity_scale) if gm else 1.0
		yaw -= key_lr * 2.4 * sens * delta
		pitch = clampf(pitch - key_ud * 1.8 * sens * inv * delta, -0.55, 0.75)


func _ensure_inputs() -> void:
	ParkourVfxScript.ensure_inputs()


func get_echo_tier_name() -> String:
	return str(EchoStateRigScript.get_spec(echo_tier)["name"])


func set_echo_tier(tier: int, announce: bool = true) -> void:
	var clamped: int = clampi(tier, 0, EchoStateRigScript.Tier.HYPER)
	var changed: bool = clamped != echo_tier
	echo_tier = clamped
	if changed and anim:
		var previous_clip := current
		EchoStateRigScript.activate_library(anim, clamped)
		current = ""
		_play(previous_clip if anim.has_animation(previous_clip) else "idle")
	EchoStateRigScript.apply_tier_visuals(
		clamped, _tier_meshes, toon_mat, outline_mat, self, announce
	)
	if not announce:
		return
	var spec: Dictionary = EchoStateRigScript.get_spec(clamped)
	if clamped == EchoStateRigScript.Tier.HYPER:
		resonance = 100.0
		if _echo_traversal:
			_echo_traversal.set("resonance", 100.0)
	_tier_fov_punch = float(spec["fov_punch"])
	shake = maxf(shake, 0.28 + 0.14 * float(clamped))
	_vfx.spawn_ring(global_position + Vector3.UP * 0.9, spec["ring"] as Color)
	if changed and clamped == EchoStateRigScript.Tier.HYPER:
		_slowmo(0.55, 0.16)
	var sm := get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("play_sfx"):
		sm.call("play_sfx", "echo", -6.0 + float(clamped) * 2.0)
	_register_combo(str(spec["name"]))


func _setup_character() -> void:
	toon_mat = ParkourVfxScript.make_shader(TOON)
	toon_mat.set_shader_parameter("use_albedo_tex", false)
	outline_mat = ParkourVfxScript.make_shader(OUTLINE)
	var rig := EchoStateRigScript.build_rig(self, toon_mat, outline_mat)
	model = rig["model"] as Node3D
	skel = rig["skel"] as Skeleton3D
	anim = rig["anim"] as AnimationPlayer
	_tier_meshes = rig["tier_meshes"] as Array
	model.rotation = Vector3(0.0, atan2(facing.x, facing.z), 0.0)
	smooth = InertialSmootherScript.new()
	smooth.name = "Smoother"
	skel.add_child(smooth)
	for n: String in LOOPS:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	set_echo_tier(EchoStateRigScript.Tier.NORMAL, false)
	_play("idle")


func _attach_courier_pack() -> void:
	if not skel or not COURIER_PACK_SCENE or DisplayServer.get_name() == "headless":
		return
	var spine_bone: String = ""
	for bi in skel.get_bone_count():
		var bn: String = skel.get_bone_name(bi)
		var low: String = bn.to_lower()
		if "upperchest" in low or "chest" in low or "spine2" in low or "spine1" in low:
			spine_bone = bn
			break
	if spine_bone.is_empty():
		return
	var attach := BoneAttachment3D.new()
	attach.name = "CourierPackAttachment"
	attach.bone_name = spine_bone
	skel.add_child(attach)
	var pack := COURIER_PACK_SCENE.instantiate() as Node3D
	if pack:
		pack.position = Vector3(0.0, -0.02, -0.15)
		pack.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		pack.scale = Vector3.ONE * 0.72
		attach.add_child(pack)
		CelLib.apply_sculta_cel(pack, Color.WHITE, 1.8)


func _spawn_standalone_course() -> void:
	ParkourVfxScript.spawn_standalone_course(self, get_parent())
