class_name CityNPC
extends CharacterBody3D

## Helios City citizen NPC driven by LimboAI Brain + NavigationAgent3D + articulated cel rig.

const CelLib := preload("res://materials/cel_material_library.gd")
const OUTFIT_COLORS: Array[Color] = [
	Color(0.16, 0.72, 0.84),
	Color(0.90, 0.54, 0.18),
	Color(0.76, 0.28, 0.48),
	Color(0.32, 0.48, 0.88),
	Color(0.24, 0.78, 0.58),
]

@export var wander_speed: float = 2.4
@export var turn_speed: float = 8.0
@export var gravity_multiplier: float = 1.5

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var home_position: Vector3 = Vector3.ZERO
var behavior_mode: String = "IDLE"

var _desired_horizontal_vel: Vector3 = Vector3.ZERO
var _anim_t: float = 0.0
var _npc_cel_mat: ShaderMaterial
var _meshes: Dictionary = {}
var _body_pivot: Node3D
var _head_pivot: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var bt_player: BTPlayer = $BTPlayer


func _ready() -> void:
	add_to_group(&"city_npc")
	home_position = global_position
	_build_citizen_rig()
	if bt_player and bt_player.blackboard:
		bt_player.blackboard.set_var(&"speed", wander_speed)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * gravity_multiplier * delta

	var alpha: float = 1.0 - exp(-10.0 * delta)
	velocity.x = lerpf(velocity.x, _desired_horizontal_vel.x, alpha)
	velocity.z = lerpf(velocity.z, _desired_horizontal_vel.z, alpha)
	move_and_slide()
	_animate_rig(delta)


func move_along(direction: Vector3, speed: float, delta: float) -> void:
	_desired_horizontal_vel = direction * speed
	if direction.length_squared() > 0.01:
		var target_yaw: float = atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))


func look_toward(world_pos: Vector3, delta: float) -> void:
	var dir: Vector3 = world_pos - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.01:
		var target_yaw: float = atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))


func stop_horizontal() -> void:
	_desired_horizontal_vel = Vector3.ZERO


func set_behavior_mode(mode: String) -> void:
	behavior_mode = mode


func _animate_rig(delta: float) -> void:
	if not _body_pivot:
		return
	var horiz: float = Vector2(velocity.x, velocity.z).length()
	_anim_t += delta * (maxf(horiz, 0.5) * 3.2 if horiz > 0.2 else 2.2)

	if horiz > 0.25:
		var swing: float = sin(_anim_t) * clampf(horiz / 3.0, 0.4, 0.85)
		_leg_l.rotation.x = swing * 0.75
		_leg_r.rotation.x = -swing * 0.75
		_arm_l.rotation.x = -swing * 0.6
		_arm_r.rotation.x = swing * 0.6
		_arm_r.rotation.z = -0.08
		_body_pivot.position.y = absf(cos(_anim_t)) * 0.04
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, 0.0, delta * 6.0)
	elif behavior_mode == "WAVE" or behavior_mode == "CHEER":
		var wave_spd: float = 9.0 if behavior_mode == "CHEER" else 5.5
		var amp: float = 0.35 if behavior_mode == "CHEER" else 0.22
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, delta * 8.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, delta * 8.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.55, delta * 10.0)
		_arm_r.rotation.z = -0.35 + sin(_anim_t * wave_spd * 0.25) * amp
		_arm_l.rotation.x = lerpf(
			_arm_l.rotation.x, -0.3 if behavior_mode == "CHEER" else 0.0, delta * 8.0
		)
		_body_pivot.position.y = (
			absf(sin(_anim_t * 2.2)) * (0.08 if behavior_mode == "CHEER" else 0.02)
		)
	elif behavior_mode == "INSPECT":
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, delta * 8.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, delta * 8.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -0.85, delta * 8.0)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -0.45, delta * 8.0)
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, 0.15, delta * 8.0)
		_head_pivot.rotation.y = sin(_anim_t * 0.65) * 0.28
		_body_pivot.position.y = sin(_anim_t) * 0.015
	else:
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, delta * 8.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, delta * 8.0)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.0, delta * 8.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.0, delta * 8.0)
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.05, delta * 8.0)
		_head_pivot.rotation.y = sin(_anim_t * 0.5) * 0.32
		_body_pivot.position.y = sin(_anim_t) * 0.015


func _build_citizen_rig() -> void:
	_npc_cel_mat = CelLib.prop_outlined()

	var palette_idx: int = abs(int(home_position.x * 3.0 + home_position.z)) % OUTFIT_COLORS.size()
	var jacket: Color = OUTFIT_COLORS[palette_idx]
	var skin := Color(0.78, 0.64, 0.54)
	var pants := Color(0.14, 0.16, 0.24)
	var visor := Color(0.22, 0.94, 0.92)

	_body_pivot = Node3D.new()
	_body_pivot.name = "VisualRig"
	add_child(_body_pivot)

	_add_limb("Torso", Vector3(0.42, 0.58, 0.24), Vector3(0.0, 1.12, 0.0), jacket, _body_pivot)

	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0.0, 1.44, 0.0)
	_body_pivot.add_child(_head_pivot)
	_add_limb("Head", Vector3(0.26, 0.28, 0.26), Vector3(0.0, 0.16, 0.0), skin, _head_pivot)
	_add_limb(
		"Hair",
		Vector3(0.28, 0.10, 0.28),
		Vector3(0.0, 0.29, 0.0),
		Color(0.12, 0.12, 0.18),
		_head_pivot,
	)
	_add_limb("Visor", Vector3(0.24, 0.07, 0.06), Vector3(0.0, 0.18, -0.14), visor, _head_pivot, 1.4)

	_arm_l = Node3D.new()
	_arm_l.position = Vector3(-0.29, 1.36, 0.0)
	_body_pivot.add_child(_arm_l)
	_add_limb(
		"ArmMeshL",
		Vector3(0.13, 0.52, 0.13),
		Vector3(0.0, -0.24, 0.0),
		jacket.darkened(0.15),
		_arm_l,
	)

	_arm_r = Node3D.new()
	_arm_r.position = Vector3(0.29, 1.36, 0.0)
	_body_pivot.add_child(_arm_r)
	_add_limb(
		"ArmMeshR",
		Vector3(0.13, 0.52, 0.13),
		Vector3(0.0, -0.24, 0.0),
		jacket.darkened(0.15),
		_arm_r,
	)

	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.11, 0.84, 0.0)
	_body_pivot.add_child(_leg_l)
	_add_limb("LegMeshL", Vector3(0.16, 0.78, 0.17), Vector3(0.0, -0.40, 0.0), pants, _leg_l)

	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.11, 0.84, 0.0)
	_body_pivot.add_child(_leg_r)
	_add_limb("LegMeshR", Vector3(0.16, 0.78, 0.17), Vector3(0.0, -0.40, 0.0), pants, _leg_r)


func _add_limb(
	part_name: String,
	size: Vector3,
	pos: Vector3,
	color: Color,
	parent: Node3D,
	emit: float = 0.0,
) -> void:
	var key := "%.2f_%.2f_%.2f" % [size.x, size.y, size.z]
	if not _meshes.has(key):
		var bm := BoxMesh.new()
		bm.size = size
		_meshes[key] = bm
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = _meshes[key]
	mi.position = pos
	mi.material_override = _npc_cel_mat
	parent.add_child(mi)
	if DisplayServer.get_name() != "headless":
		mi.set_instance_shader_parameter("instance_tint", color)
		mi.set_instance_shader_parameter("instance_emission", emit)
