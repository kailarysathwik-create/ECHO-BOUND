class_name Player
extends CharacterBody3D
## ═════════════════════════════════════════════════════════════════════════════
## ECHOBOUND – Kai Vance 3rd-Person Parkour Controller
## Modular host for MovementConfig, TraversalDetector, CameraRig, OSIK foot rig,
## baked AnimationLibrary, cel shaders, stair stepper, and FSM states.
## ═════════════════════════════════════════════════════════════════════════════

const CEL_SHADER := preload("res://shaders/cel_shaded.gdshader")
const OUTLINE_SHADER := preload("res://shaders/cel_outline.gdshader")
const KAI_SCENE := preload("res://entities/player/kai_refined.glb")
const BAKED_ANIM_LIB_PATH := "res://entities/player/kai_animations.res"

static var _runtime_anim_lib_cache: AnimationLibrary

# ── Exports ──────────────────────────────────────────────────────────────────
@export var config: MovementConfig

@export_category("Movement Overrides")
@export var walk_speed: float = 3.8
@export var sprint_speed: float = 8.2
@export var crouch_speed: float = 2.6
@export var max_momentum_speed: float = 14.0
@export var ground_acceleration: float = 16.0
@export var ground_deceleration: float = 20.0
@export var air_acceleration: float = 6.8
@export var air_deceleration: float = 0.9
@export var turn_speed: float = 16.0
@export var jump_velocity: float = 7.6
@export var jump_cut_multiplier: float = 0.50
@export var gravity_multiplier: float = 1.85
@export var coyote_time: float = 0.14
@export var jump_buffer_time: float = 0.14
@export var ground_snap_length: float = 0.30
@export var max_step_height: float = 0.48
@export var min_step_height: float = 0.06
@export var hard_landing_speed: float = 4.5
@export var respawn_fall_y: float = -25.0

@export_category("Parkour Overrides")
@export var slide_speed: float = 10.6
@export var slide_duration: float = 0.95
@export var slide_jump_boost: float = 1.8
@export var wall_run_speed: float = 9.0
@export var wall_run_duration: float = 1.75
@export var wall_run_gravity_start: float = 0.08
@export var wall_run_gravity_end: float = 0.50
@export var wall_jump_up_force: float = 7.1
@export var wall_jump_away_force: float = 7.6
@export var wall_jump_forward_force: float = 4.0
@export var wall_regrab_cooldown: float = 0.28
@export var vertical_wall_run_height: float = 3.8
@export var vertical_wall_run_duration: float = 0.85
@export var vault_min_height: float = 0.40
@export var vault_max_height: float = 1.35
@export var vault_probe_distance: float = 1.20
@export var vault_exit_speed: float = 6.8
@export var max_parkour_stamina: float = 100.0
@export var wall_stamina_drain: float = 24.0
@export var stamina_regen_rate: float = 44.0
@export var require_designated_wall_surface: bool = true
@export_flags_3d_physics var traversal_collision_mask: int = 3

@export_category("Camera & IK")
@export var mouse_sensitivity: float = 0.0026
@export var controller_look_sensitivity: float = 2.4
@export var min_pitch: float = -48.0
@export var max_pitch: float = 64.0
@export var base_fov: float = 75.0
@export var sprint_fov: float = 90.0
@export var parkour_fov: float = 96.0
@export var enable_foot_ik: bool = false
@export var foot_ik_ray_length: float = 0.65
@export var foot_ik_height_offset: float = 0.08
@export var foot_ik_blend_speed: float = 14.0

# ── Public Runtime State ───────────────────────────────────────────────────
var current_speed: float = 0.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var parkour_stamina: float = 100.0
var anim_player: AnimationPlayer
var anim_tree: AnimationTree
var pending_vault: Dictionary = {}
var pending_ledge: Dictionary = {}
var pending_wall: Dictionary = {}
var ledge_regrab_timer: float = 0.0

# ── Private State & IK Rig ───────────────────────────────────────────────────
var _kai_node: Node3D
var _skeleton: Skeleton3D
var _root_bone_name: String = ""
var _spawn_position: Vector3 = Vector3.ZERO
var _facing_direction: Vector3 = Vector3.FORWARD
var _facing_yaw: float = 0.0
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _wall_regrab_timer: float = 0.0
var _last_wall_normal: Vector3 = Vector3.ZERO
var _standing_height: float = 1.8
var _crouch_height: float = 0.88
var _slide_height: float = 0.74
var _kai_base_y: float = 0.0
var _visual_y_offset: float = 0.0
var _step_visual_offset_y: float = 0.0
var _visual_pitch_rad: float = 0.0
var _locomotion_speed_filtered: float = 0.0
var _post_land_action_timer: float = 0.0
var _active_action_slot: String = "action_a"
var _current_action_anim: String = ""
var _in_locomotion_mode: bool = true
var _action_a_node: AnimationNodeAnimation
var _action_b_node: AnimationNodeAnimation
var _state_blend_node: AnimationNodeTransition
var _left_foot_ik: OSIK
var _right_foot_ik: OSIK
var _left_foot_target: Marker3D
var _right_foot_target: Marker3D
var _left_foot_pole: Marker3D
var _right_foot_pole: Marker3D
var _foot_ik_weight: float = 0.0
var _kai_flow: KaiFlowAnimator

# ── Child Nodes ──────────────────────────────────────────────────────────────
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var state_machine: StateMachine = $StateMachine
@onready var visuals: Node3D = $Visuals
@onready var traversal_sensors: Node3D = $TraversalSensors
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var wall_ray_left: RayCast3D = $TraversalSensors/WallRayLeft
@onready var wall_ray_right: RayCast3D = $TraversalSensors/WallRayRight
@onready var forward_wall_ray: RayCast3D = $TraversalSensors/ForwardWallRay
@onready var ceiling_cast: ShapeCast3D = $TraversalSensors/CeilingCast
@onready var ground_shape_cast: ShapeCast3D = $TraversalSensors/GroundShapeCast
@onready var traversal_detector: TraversalDetector = $TraversalDetector
@onready var camera_rig: CameraRig = $CameraRig
@onready var ability_manager: AbilityManager = $AbilityManager
@onready var health_component: HealthComponent = $HealthComponent
@onready var health_bar: ProgressBar = $PlayerHUD/HealthBar


func _ready() -> void:
	_spawn_position = global_position
	_ensure_config()
	current_speed = config.walk_speed
	parkour_stamina = config.max_parkour_stamina

	if DisplayServer.get_name() != "headless":
		call_deferred("_capture_mouse")

	traversal_detector.setup(self, traversal_sensors, config)
	camera_rig.setup(self, camera_pivot, spring_arm, camera, config)
	_setup_kai()
	reset_physics_interpolation()

	if health_component and health_bar:
		health_bar.max_value = health_component.max_health
		health_bar.value = health_component.current_health
		health_component.health_changed.connect(
			func(curr: float, _max_h: float) -> void: health_bar.value = curr
		)


func _input(event: InputEvent) -> void:
	var pause_menu := get_node_or_null("PlayerHUD/PauseMenu") as CanvasLayer
	if get_tree().paused or (pause_menu and pause_menu.visible):
		return

	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var is_captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		var is_dragging: bool = (
			(motion.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)) != 0
		)
		if is_captured or is_dragging:
			camera_rig.apply_mouse_motion(motion.relative)
	elif event is InputEventMouseButton and DisplayServer.get_name() != "headless":
		var mb := event as InputEventMouseButton
		if mb.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			var hovered := get_viewport().gui_get_hovered_control()
			if hovered == null or hovered.mouse_filter == Control.MOUSE_FILTER_IGNORE:
				_capture_mouse()
	elif event.is_action_pressed("respawn"):
		respawn()


func _capture_mouse() -> void:
	if DisplayServer.get_name() != "headless" and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	# CameraRig updates safely at render rate since CameraPivot is top_level without interp.
	camera_rig.process_frame(delta, is_on_floor(), velocity)


func _physics_process(delta: float) -> void:
	if global_position.y < config.respawn_fall_y:
		respawn()
		return
	if _post_land_action_timer > 0.0:
		_post_land_action_timer = maxf(0.0, _post_land_action_timer - delta)
	_step_visual_offset_y = lerpf(_step_visual_offset_y, 0.0, 1.0 - exp(-18.0 * delta))
	if _kai_node:
		var vis_alpha: float = 1.0 - exp(-18.0 * delta)
		var target_y: float = _kai_base_y + _visual_y_offset + _step_visual_offset_y
		_kai_node.position.y = lerpf(_kai_node.position.y, target_y, vis_alpha)
		_kai_node.rotation.x = lerpf(_kai_node.rotation.x, _visual_pitch_rad, vis_alpha)
	_tick_timers_and_ik(delta)


func respawn() -> void:
	global_position = _spawn_position
	velocity = Vector3.ZERO
	parkour_stamina = config.max_parkour_stamina
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_wall_regrab_timer = 0.0
	ledge_regrab_timer = 0.0
	set_collision_stance("stand")
	camera_rig.snap_to_player()
	reset_physics_interpolation()
	if state_machine:
		state_machine.change_state("idle")


func mark_wall_jumped(wall_normal: Vector3) -> void:
	_last_wall_normal = Vector3(wall_normal.x, 0.0, wall_normal.z).normalized()
	_wall_regrab_timer = config.wall_regrab_cooldown


func has_coyote_time() -> bool:
	return is_on_floor() or _coyote_timer > 0.0


func has_jump_buffer() -> bool:
	return _jump_buffer_timer > 0.0


func consume_jump_triggers() -> void:
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0


func get_movement_input() -> Vector3:
	var raw: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if raw.length_squared() < 0.0001:
		return Vector3.ZERO

	var shaped := Vector3(
		raw.x * sqrt(maxf(0.0, 1.0 - raw.y * raw.y * 0.5)),
		0.0,
		raw.y * sqrt(maxf(0.0, 1.0 - raw.x * raw.x * 0.5))
	)
	var cam_basis := Basis(Vector3.UP, camera_rig.get_yaw())
	var world_dir: Vector3 = cam_basis * shaped
	world_dir.y = 0.0
	return world_dir.normalized()


func get_facing_direction() -> Vector3:
	return _facing_direction


func set_facing_direction(dir: Vector3, delta: float, instant: bool = false) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.0001:
		return
	_facing_direction = flat.normalized()
	var target_yaw: float = atan2(-_facing_direction.x, -_facing_direction.z)
	if instant:
		_facing_yaw = target_yaw
	else:
		_facing_yaw = lerp_angle(_facing_yaw, target_yaw, 1.0 - exp(-config.turn_speed * delta))

	visuals.rotation.y = _facing_yaw
	traversal_sensors.rotation.y = _facing_yaw


func apply_ground_movement(direction: Vector3, target_speed: float, delta: float) -> void:
	var accel: float = config.ground_acceleration
	var decel: float = config.ground_deceleration
	var rate: float = accel if direction != Vector3.ZERO else decel
	var alpha: float = 1.0 - exp(-rate * delta)
	velocity.x = lerpf(velocity.x, direction.x * target_speed, alpha)
	velocity.z = lerpf(velocity.z, direction.z * target_speed, alpha)

	if direction != Vector3.ZERO:
		set_facing_direction(direction, delta)
		_apply_stair_step(direction)


func apply_air_movement(direction: Vector3, target_speed: float, delta: float) -> void:
	var clamped_speed: float = minf(target_speed, config.max_momentum_speed)
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	if direction == Vector3.ZERO:
		var decel_alpha: float = 1.0 - exp(-config.air_deceleration * delta)
		velocity.x = lerpf(velocity.x, 0.0, decel_alpha)
		velocity.z = lerpf(velocity.z, 0.0, decel_alpha)
		return

	var wish_dir: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()
	var prev_speed: float = horiz_vel.length()
	var rate: float = config.air_acceleration
	if absf(velocity.y) < config.apex_velocity_threshold:
		rate *= config.apex_air_accel_boost

	# Preserve momentum along perpendicular headings while allowing full air braking & strafe steer.
	var current_along_wish: float = horiz_vel.dot(wish_dir)
	var add_speed: float = clamped_speed - current_along_wish
	if add_speed > 0.0:
		var accel_step: float = minf(add_speed, clamped_speed * rate * delta)
		horiz_vel += wish_dir * accel_step

	var speed_ceiling: float = minf(maxf(prev_speed, clamped_speed), config.max_momentum_speed)
	if horiz_vel.length() > speed_ceiling:
		horiz_vel = horiz_vel.normalized() * speed_ceiling

	velocity.x = horiz_vel.x
	velocity.z = horiz_vel.z
	set_facing_direction(direction, delta)


func apply_gravity(delta: float, scale: float = 1.0) -> void:
	if not is_on_floor():
		var mult: float = config.gravity_multiplier * scale
		if is_equal_approx(scale, 1.0) and absf(velocity.y) < config.apex_velocity_threshold:
			mult *= config.apex_gravity_multiplier
		velocity.y -= gravity * mult * delta


func apply_external_impulse(impulse: Vector3) -> void:
	velocity += impulse


func request_state_override(state_name: String) -> void:
	if state_machine:
		state_machine.change_state(state_name)


func detect_horizontal_wall() -> Dictionary:
	return traversal_detector.detect_horizontal_wall(
		_facing_direction, parkour_stamina, _wall_regrab_timer, _last_wall_normal
	)


func detect_vertical_wall() -> Dictionary:
	return traversal_detector.detect_vertical_wall(
		_facing_direction, parkour_stamina, _wall_regrab_timer, _last_wall_normal
	)


func check_vault_target() -> Dictionary:
	return traversal_detector.detect_vault_target(_facing_direction)


func can_stand_up() -> bool:
	return traversal_detector.can_stand_up()


func set_collision_stance(stance: String) -> void:
	var capsule := collision_shape.shape as CapsuleShape3D
	if not capsule:
		return
	match stance:
		"slide":
			capsule.height = _slide_height
			collision_shape.position.y = _slide_height * 0.5
			camera_rig.set_stance_offset(-0.60)
			_visual_y_offset = -0.04
			_visual_pitch_rad = 0.0
		"crouch":
			capsule.height = _crouch_height
			collision_shape.position.y = _crouch_height * 0.5
			camera_rig.set_stance_offset(-0.48)
			_visual_y_offset = -0.05
			_visual_pitch_rad = 0.0
		_:
			capsule.height = _standing_height
			collision_shape.position.y = _standing_height * 0.5
			camera_rig.set_stance_offset(0.0)
			_visual_y_offset = 0.0
			_visual_pitch_rad = 0.0


func play_locomotion(horiz_speed: float, delta: float) -> void:
	if _post_land_action_timer > 0.0:
		return
	var alpha: float = 1.0 - exp(-12.0 * delta) if delta > 0.0 else 1.0
	_locomotion_speed_filtered = lerpf(_locomotion_speed_filtered, maxf(0.0, horiz_speed), alpha)
	if anim_tree and anim_tree.active:
		var spd: float = _locomotion_speed_filtered
		var nat_gait: float = _natural_gait_speed(spd)
		var rate: float = 1.0 if spd < 0.16 else clampf(spd / nat_gait, 0.55, 1.38)
		anim_tree.set("parameters/Locomotion/blend_position", clampf(spd, 0.0, 9.0))
		anim_tree.set("parameters/LocoScale/scale", rate)
		if not _in_locomotion_mode:
			if _state_blend_node:
				_state_blend_node.xfade_time = 0.10
			anim_tree.set("parameters/StateBlend/transition_request", "locomotion")
			_in_locomotion_mode = true
			_current_action_anim = ""
		return

	if _locomotion_speed_filtered < 0.35:
		play_anim("idle", 0.2, 1.0)
	elif _locomotion_speed_filtered < config.walk_speed * 1.15:
		play_anim("walk", 0.18, clampf(_locomotion_speed_filtered / 1.67, 0.7, 1.45))
	elif _locomotion_speed_filtered < config.sprint_speed * 0.82:
		play_anim("run", 0.16, clampf(_locomotion_speed_filtered / 5.21, 0.75, 1.35))
	else:
		play_anim("sprint", 0.14, clampf(_locomotion_speed_filtered / 6.41, 0.85, 1.4))


func play_anim(
	anim_name: String, blend: float = 0.16, speed_scale: float = 1.0, hold_sec: float = 0.0
) -> void:
	if not anim_player or not anim_player.has_animation(anim_name):
		return
	_post_land_action_timer = hold_sec

	if anim_tree and anim_tree.active:
		if anim_name in ["idle", "walk", "run", "sprint"]:
			var target_spd: float = 0.0
			if anim_name == "walk":
				target_spd = config.walk_speed
			elif anim_name == "run":
				target_spd = 5.21
			elif anim_name == "sprint":
				target_spd = config.sprint_speed
			_locomotion_speed_filtered = target_spd
			anim_tree.set("parameters/Locomotion/blend_position", target_spd)
			anim_tree.set("parameters/LocoScale/scale", speed_scale)
			if not _in_locomotion_mode:
				if _state_blend_node:
					_state_blend_node.xfade_time = maxf(0.05, blend)
				anim_tree.set("parameters/StateBlend/transition_request", "locomotion")
				_in_locomotion_mode = true
				_current_action_anim = ""
			return

		if not _in_locomotion_mode and _current_action_anim == anim_name:
			var cur_scale_param := (
				"parameters/ActionAScale/scale"
				if _active_action_slot == "action_a"
				else "parameters/ActionBScale/scale"
			)
			anim_tree.set(cur_scale_param, speed_scale)
			return

		_active_action_slot = "action_b" if _active_action_slot == "action_a" else "action_a"
		_in_locomotion_mode = false
		_current_action_anim = anim_name
		if _active_action_slot == "action_a":
			if _action_a_node:
				_action_a_node.animation = StringName(anim_name)
			anim_tree.set("parameters/ActionAScale/scale", speed_scale)
		else:
			if _action_b_node:
				_action_b_node.animation = StringName(anim_name)
			anim_tree.set("parameters/ActionBScale/scale", speed_scale)
		if _state_blend_node:
			_state_blend_node.xfade_time = maxf(0.05, blend)
		anim_tree.set("parameters/StateBlend/transition_request", _active_action_slot)
		return

	anim_player.speed_scale = speed_scale
	if anim_player.current_animation != anim_name:
		anim_player.play(anim_name, blend)


func _natural_gait_speed(spd: float) -> float:
	if spd <= 0.15:
		return 1.0
	if spd <= 1.67:
		return 1.67
	if spd <= 5.21:
		return spd
	var t: float = clampf((spd - 5.21) / maxf(config.sprint_speed - 5.21, 0.5), 0.0, 1.0)
	return lerpf(5.21, 6.41, t)


func _ensure_config() -> void:
	if config == null:
		config = MovementConfig.new()
	config.walk_speed = walk_speed
	config.sprint_speed = sprint_speed
	config.crouch_speed = crouch_speed
	config.max_momentum_speed = max_momentum_speed
	config.ground_acceleration = ground_acceleration
	config.ground_deceleration = ground_deceleration
	config.air_acceleration = air_acceleration
	config.air_deceleration = air_deceleration
	config.turn_speed = turn_speed
	config.jump_velocity = jump_velocity
	config.jump_cut_multiplier = jump_cut_multiplier
	config.gravity_multiplier = gravity_multiplier
	config.coyote_time = coyote_time
	config.jump_buffer_time = jump_buffer_time
	config.ground_snap_length = ground_snap_length
	config.max_step_height = max_step_height
	config.min_step_height = min_step_height
	config.hard_landing_speed = hard_landing_speed
	config.respawn_fall_y = respawn_fall_y
	config.slide_base_speed = slide_speed
	config.slide_duration = slide_duration
	config.slide_jump_boost = slide_jump_boost
	config.wall_run_speed = wall_run_speed
	config.wall_run_duration = wall_run_duration
	config.wall_run_gravity_start = wall_run_gravity_start
	config.wall_run_gravity_end = wall_run_gravity_end
	config.wall_jump_up_force = wall_jump_up_force
	config.wall_jump_away_force = wall_jump_away_force
	config.wall_jump_forward_force = wall_jump_forward_force
	config.wall_regrab_cooldown = wall_regrab_cooldown
	config.vertical_wall_run_height = vertical_wall_run_height
	config.vertical_wall_run_duration = vertical_wall_run_duration
	config.vault_min_height = vault_min_height
	config.vault_max_height = vault_max_height
	config.vault_probe_distance = vault_probe_distance
	config.vault_exit_speed = vault_exit_speed
	config.max_parkour_stamina = max_parkour_stamina
	config.wall_stamina_drain = wall_stamina_drain
	config.stamina_regen_rate = stamina_regen_rate
	config.require_designated_wall_surface = require_designated_wall_surface
	config.mouse_sensitivity = mouse_sensitivity
	config.controller_look_sensitivity = controller_look_sensitivity
	config.min_pitch = min_pitch
	config.max_pitch = max_pitch
	config.base_fov = base_fov
	config.sprint_fov = sprint_fov
	config.parkour_fov = parkour_fov


func _setup_kai() -> void:
	var old: Node = visuals.get_node_or_null("MeshInstance3D")
	if old:
		old.queue_free()

	_kai_node = KAI_SCENE.instantiate() as Node3D
	if not _kai_node:
		push_error("PLAYER: Cannot instantiate KAI.fbx!")
		return
	visuals.add_child(_kai_node)
	_kai_node.rotation_degrees.y = 180.0

	_skeleton = _find_child_of_class(_kai_node, "Skeleton3D") as Skeleton3D
	if not _skeleton:
		push_error("PLAYER: No Skeleton3D in KAI.fbx!")
		return

	for i in _skeleton.get_bone_count():
		if _skeleton.get_bone_parent(i) == -1:
			_root_bone_name = _skeleton.get_bone_name(i)
			break

	_kai_node.scale = Vector3.ONE
	_kai_base_y = 0.0
	_kai_node.position.y = 0.0

	_apply_cel_material_recursive(_kai_node)
	anim_player = _find_child_of_class(_kai_node, "AnimationPlayer") as AnimationPlayer
	if anim_player:
		_install_kai_animations()
		_setup_kai_animation_tree()
	else:
		push_error("PLAYER: No AnimationPlayer in kai_refined.glb!")
	_kai_flow = KaiFlowAnimator.new()
	_kai_flow.name = "KaiFlowAnimator"
	_skeleton.add_child(_kai_flow)
	_kai_flow.setup_flow(self)
	_setup_osik_feet()


func _install_kai_animations() -> void:
	if _runtime_anim_lib_cache == null and ResourceLoader.exists(BAKED_ANIM_LIB_PATH):
		_runtime_anim_lib_cache = load(BAKED_ANIM_LIB_PATH) as AnimationLibrary

	if _runtime_anim_lib_cache != null:
		if anim_player.has_animation_library(""):
			anim_player.remove_animation_library("")
		anim_player.add_animation_library("", _runtime_anim_lib_cache.duplicate(false))


func _setup_kai_animation_tree() -> void:
	if not anim_player:
		return
	var tree := AnimationTree.new()
	tree.name = "KaiAnimTree"
	_kai_node.add_child(tree)
	tree.root_node = tree.get_path_to(anim_player.get_node(anim_player.root_node))
	tree.anim_player = tree.get_path_to(anim_player)
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE

	var bt := AnimationNodeBlendTree.new()
	var bs := AnimationNodeBlendSpace1D.new()
	bs.blend_mode = AnimationNodeBlendSpace1D.BLEND_MODE_INTERPOLATED
	bs.min_space = 0.0
	bs.max_space = 9.0
	_add_bs_point(bs, 0.0, "idle")
	_add_bs_point(bs, 1.67, "walk")
	_add_bs_point(bs, 5.21, "run")
	_add_bs_point(bs, 8.20, "sprint")

	var loco_scale := AnimationNodeTimeScale.new()
	_action_a_node = AnimationNodeAnimation.new()
	_action_a_node.animation = &"idle"
	var act_a_scale := AnimationNodeTimeScale.new()
	_action_b_node = AnimationNodeAnimation.new()
	_action_b_node.animation = &"idle"
	var act_b_scale := AnimationNodeTimeScale.new()

	_state_blend_node = AnimationNodeTransition.new()
	_state_blend_node.xfade_time = 0.10
	_state_blend_node.input_count = 3
	_state_blend_node.set_input_name(0, "locomotion")
	_state_blend_node.set_input_name(1, "action_a")
	_state_blend_node.set_input_name(2, "action_b")
	_state_blend_node.set_input_reset(0, false)
	_state_blend_node.set_input_reset(1, true)
	_state_blend_node.set_input_reset(2, true)

	bt.add_node(&"Locomotion", bs, Vector2(-420, -120))
	bt.add_node(&"LocoScale", loco_scale, Vector2(-180, -120))
	bt.add_node(&"ActionA", _action_a_node, Vector2(-420, 80))
	bt.add_node(&"ActionAScale", act_a_scale, Vector2(-180, 80))
	bt.add_node(&"ActionB", _action_b_node, Vector2(-420, 240))
	bt.add_node(&"ActionBScale", act_b_scale, Vector2(-180, 240))
	bt.add_node(&"StateBlend", _state_blend_node, Vector2(60, 0))

	bt.connect_node(&"LocoScale", 0, &"Locomotion")
	bt.connect_node(&"ActionAScale", 0, &"ActionA")
	bt.connect_node(&"ActionBScale", 0, &"ActionB")
	bt.connect_node(&"StateBlend", 0, &"LocoScale")
	bt.connect_node(&"StateBlend", 1, &"ActionAScale")
	bt.connect_node(&"StateBlend", 2, &"ActionBScale")
	bt.connect_node(&"output", 0, &"StateBlend")

	tree.tree_root = bt
	tree.active = true
	anim_tree = tree
	_in_locomotion_mode = true
	tree.set("parameters/Locomotion/blend_position", 0.0)
	tree.set("parameters/LocoScale/scale", 1.0)


func _add_bs_point(bs: AnimationNodeBlendSpace1D, pos: float, anim_name: String) -> void:
	if anim_player and anim_player.has_animation(anim_name):
		var node := AnimationNodeAnimation.new()
		node.animation = StringName(anim_name)
		bs.add_blend_point(node, pos)


func _apply_cel_material_recursive(node: Node) -> void:
	var outline_pass := ShaderMaterial.new()
	outline_pass.shader = OUTLINE_SHADER
	outline_pass.set_shader_parameter("outline_color", Color(0.03, 0.03, 0.06, 1.0))
	outline_pass.set_shader_parameter("outline_width", 0.0020)
	outline_pass.set_shader_parameter("distance_scale", 0.0004)
	outline_pass.set_shader_parameter("max_width", 0.0075)
	_apply_cel_material_node(node, outline_pass)


func _apply_cel_material_node(node: Node, outline_pass: ShaderMaterial) -> void:
	if node is MeshInstance3D:
		var mesh_inst := node as MeshInstance3D
		if mesh_inst.mesh:
			for i in mesh_inst.mesh.get_surface_count():
				var src_mat: Material = mesh_inst.get_surface_override_material(i)
				if not src_mat:
					src_mat = mesh_inst.mesh.surface_get_material(i)
				mesh_inst.set_surface_override_material(
					i, _build_kai_cel_material(src_mat, outline_pass)
				)
	for child in node.get_children():
		_apply_cel_material_node(child, outline_pass)


func _build_kai_cel_material(src_mat: Material, outline_pass: ShaderMaterial) -> ShaderMaterial:
	var cel_mat := ShaderMaterial.new()
	cel_mat.shader = CEL_SHADER
	cel_mat.set_shader_parameter("use_box_edge_lines", false)
	cel_mat.set_shader_parameter("shadow_tint", Color(0.58, 0.59, 0.72, 1.0))
	cel_mat.set_shader_parameter("shadow_threshold", -0.04)
	cel_mat.set_shader_parameter("highlight_threshold", 0.88)
	cel_mat.set_shader_parameter("band_softness", 0.08)
	cel_mat.set_shader_parameter("rim_color", Color(0.24, 0.86, 1.0, 1.0))
	cel_mat.set_shader_parameter("rim_strength", 0.11)
	cel_mat.set_shader_parameter("rim_power", 4.0)
	cel_mat.set_shader_parameter("specular_strength", 0.05)
	cel_mat.next_pass = outline_pass
	if src_mat is StandardMaterial3D:
		var std := src_mat as StandardMaterial3D
		cel_mat.set_shader_parameter("base_color", std.albedo_color)
		if std.albedo_texture:
			cel_mat.set_shader_parameter("albedo_texture", std.albedo_texture)
			cel_mat.set_shader_parameter("has_albedo_texture", true)
		if std.emission_enabled:
			cel_mat.set_shader_parameter("emission_color", std.emission)
			cel_mat.set_shader_parameter("emission_energy", std.emission_energy_multiplier)
	else:
		cel_mat.set_shader_parameter("base_color", Color(0.8, 0.82, 0.86, 1.0))
	return cel_mat


func _setup_osik_feet() -> void:
	if not enable_foot_ik or not _skeleton:
		return
	var left_name: String = _resolve_bone_name("LeftFoot", "mixamorig_LeftFoot")
	var right_name: String = _resolve_bone_name("RightFoot", "mixamorig_RightFoot")
	var has_feet := (
		_skeleton.find_bone(left_name) != -1 and _skeleton.find_bone(right_name) != -1
	)
	if not has_feet:
		return

	_left_foot_target = _make_ik_marker("LeftFootIKTarget", Vector3.ZERO)
	_right_foot_target = _make_ik_marker("RightFootIKTarget", Vector3.ZERO)
	_left_foot_pole = _make_ik_marker("LeftFootIKPole", Vector3(-0.18, 0.55, -0.8))
	_right_foot_pole = _make_ik_marker("RightFootIKPole", Vector3(0.18, 0.55, -0.8))
	_left_foot_ik = _create_foot_ik_node("LeftFootOSIK", left_name, _left_foot_target, _left_foot_pole)
	_right_foot_ik = _create_foot_ik_node(
		"RightFootOSIK", right_name, _right_foot_target, _right_foot_pole
	)


func _make_ik_marker(node_name: String, pos: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	marker.name = node_name
	marker.position = pos
	visuals.add_child(marker)
	return marker


func _create_foot_ik_node(
	node_name: String, bone_name: String, target: Marker3D, pole: Marker3D
) -> OSIK:
	var ik := OSIK.new()
	ik.name = node_name
	ik.active = false
	ik.influence = 0.0
	_skeleton.add_child(ik)
	ik.IKLength = 3
	ik.targetBone = bone_name
	ik.targetNode = target
	ik.poleNode = pole
	ik.useSlerp = true
	ik.slerpSpeed = 20.0
	ik.LockToRestRoll = true
	return ik


func _tick_timers_and_ik(delta: float) -> void:
	if is_on_floor():
		_coyote_timer = config.coyote_time
		_wall_regrab_timer = 0.0
		ledge_regrab_timer = 0.0
		_last_wall_normal = Vector3.ZERO
		parkour_stamina = minf(
			config.max_parkour_stamina, parkour_stamina + config.stamina_regen_rate * delta
		)
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		_wall_regrab_timer = maxf(0.0, _wall_regrab_timer - delta)
		ledge_regrab_timer = maxf(0.0, ledge_regrab_timer - delta)

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = config.jump_buffer_time
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	_update_foot_ik(delta)


func _apply_stair_step(direction: Vector3) -> void:
	if not is_on_floor() or direction.length_squared() < 0.01:
		return

	var horiz_dir := Vector3(direction.x, 0.0, direction.z).normalized()
	var forward_motion := horiz_dir * 0.38
	if not test_move(global_transform, forward_motion):
		return

	var up_transform := global_transform.translated(Vector3.UP * config.max_step_height)
	if test_move(up_transform, forward_motion):
		return

	var space_state := get_world_3d().direct_space_state
	var max_step_h: float = config.max_step_height
	var ray_origin: Vector3 = global_position + forward_motion + Vector3.UP * (max_step_h + 0.05)
	var ray_end: Vector3 = global_position + forward_motion - Vector3.UP * 0.05
	var query := PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_end,
		config.world_collision_mask | config.wall_run_collision_mask,
		[get_rid()]
	)
	query.collide_with_areas = false
	var hit := space_state.intersect_ray(query)
	if not hit.is_empty() and (hit["normal"] as Vector3).dot(Vector3.UP) >= 0.85:
		var step_delta: float = (hit["position"] as Vector3).y - global_position.y
		if step_delta >= config.min_step_height and step_delta <= max_step_h:
			global_position.y += step_delta + 0.01
			_step_visual_offset_y = clampf(
				_step_visual_offset_y - step_delta, -max_step_h, 0.0
			)


func _update_foot_ik(delta: float) -> void:
	if not _left_foot_ik or not _right_foot_ik or not _skeleton:
		return

	var use_ik := enable_foot_ik and is_on_floor() and state_machine != null and (
		state_machine.is_in_state("Idle")
		or state_machine.is_in_state("Walk")
		or state_machine.is_in_state("Crouch")
	)
	var target_weight: float = 0.72 if use_ik else 0.0
	var blend_alpha: float = 1.0 - exp(-foot_ik_blend_speed * delta)
	_foot_ik_weight = lerpf(_foot_ik_weight, target_weight, blend_alpha)

	if _foot_ik_weight <= 0.02:
		_left_foot_ik.active = false
		_right_foot_ik.active = false
		_left_foot_ik.influence = 0.0
		_right_foot_ik.influence = 0.0
		return

	var space_state := get_world_3d().direct_space_state
	var left_foot: String = _resolve_bone_name("LeftFoot", "mixamorig_LeftFoot")
	var right_foot: String = _resolve_bone_name("RightFoot", "mixamorig_RightFoot")
	_place_foot_target(left_foot, _left_foot_target, _left_foot_ik, space_state)
	_place_foot_target(right_foot, _right_foot_target, _right_foot_ik, space_state)


func _resolve_bone_name(preferred: String, legacy: String) -> String:
	return preferred if _skeleton and _skeleton.find_bone(preferred) != -1 else legacy


func _place_foot_target(
	bone_name: String, target: Marker3D, ik: OSIK, space_state: PhysicsDirectSpaceState3D
) -> void:
	var bone_idx := _skeleton.find_bone(bone_name)
	if bone_idx == -1:
		ik.active = false
		return

	var bone_world: Vector3 = (
		_skeleton.global_transform * _skeleton.get_bone_global_pose(bone_idx)
	).origin
	var ray_start := Vector3(bone_world.x, global_position.y + 0.45, bone_world.z)
	var ray_end := Vector3(bone_world.x, global_position.y - foot_ik_ray_length, bone_world.z)
	var query := PhysicsRayQueryParameters3D.create(
		ray_start,
		ray_end,
		config.world_collision_mask | config.wall_run_collision_mask,
		[get_rid()]
	)
	query.collide_with_areas = false
	var hit := space_state.intersect_ray(query)
	if hit.is_empty():
		ik.active = false
		ik.influence = 0.0
		return

	var planted_y: float = maxf((hit["position"] as Vector3).y + foot_ik_height_offset, bone_world.y)
	target.global_position = Vector3(bone_world.x, planted_y, bone_world.z)
	ik.active = true
	ik.influence = _foot_ik_weight


func _find_child_of_class(root: Node, class_name_str: String) -> Node:
	for child in root.get_children():
		if child.get_class() == class_name_str:
			return child
		var found := _find_child_of_class(child, class_name_str)
		if found:
			return found
	return null
