class_name KaiTierConfig
extends Resource
## Inspector settings for a power tier. The same character is used for every tier.

@export var speed_multiplier: float = 1.0
@export var jump_multiplier: float = 1.0
@export var gravity_multiplier: float = 1.0
@export_range(0.0, 2.0) var damage_multiplier: float = 1.0
@export_range(1.0, 2.0) var focus_speed_multiplier: float = 1.0
@export var allow_air_abilities: bool = false
@export var allow_hover: bool = false
@export var allow_slam: bool = false
@export var ambient_effects: bool = false
@export var trail_effects: bool = false
