class_name HitboxComponent
extends Area3D

@export var damage: float = 10.0

func _init() -> void:
	collision_layer = 0
	collision_mask = 2 # Usually Hurtboxes are on layer 2
	
func _ready() -> void:
	area_entered.connect(_on_area_entered)

func _on_area_entered(area: Area3D) -> void:
	if area is HurtboxComponent:
		area.apply_damage(damage)
