class_name HurtboxComponent
extends Area3D

@export var health_component: HealthComponent

func _init() -> void:
	collision_layer = 2 # Hurtboxes exist on layer 2
	collision_mask = 0

func apply_damage(amount: float) -> void:
	if health_component:
		health_component.take_damage(amount)
