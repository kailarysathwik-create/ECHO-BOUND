class_name CityNPC
extends CharacterBody3D

## Helios civilian NPC driven by LimboAI BTPlayer + NavigationAgent3D.

@export var wander_speed: float = 2.4
@export var turn_speed: float = 8.0
@export var gravity_multiplier: float = 1.5

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var bt_player: BTPlayer = $BTPlayer

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var home_position: Vector3 = Vector3.ZERO
var _desired_horizontal_vel: Vector3 = Vector3.ZERO


func _ready() -> void:
	home_position = global_position
	if bt_player and bt_player.blackboard:
		bt_player.blackboard.set_var(&"speed", wander_speed)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * gravity_multiplier * delta

	var alpha: float = 1.0 - exp(-10.0 * delta)
	velocity.x = lerpf(velocity.x, _desired_horizontal_vel.x, alpha)
	velocity.z = lerpf(velocity.z, _desired_horizontal_vel.z, alpha)
	move_and_slide()


func move_along(direction: Vector3, speed: float, delta: float) -> void:
	_desired_horizontal_vel = direction * speed
	if direction.length_squared() > 0.01:
		var target_yaw: float = atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))


func stop_horizontal() -> void:
	_desired_horizontal_vel = Vector3.ZERO
