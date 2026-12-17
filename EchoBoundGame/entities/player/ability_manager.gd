class_name AbilityManager
extends Node

## Modular container for Kai's Echo powers and traversal abilities.
## Interacts with Player strictly via apply_external_impulse() and request_state_override().

signal ability_started(ability_name: String)
signal ability_cooldown_updated(ability_name: String, remaining: float, total: float)
signal ability_ready(ability_name: String)

var player: Player


func _ready() -> void:
	if owner and not owner.is_node_ready():
		await owner.ready
	player = owner as Player


func apply_impulse_to_player(impulse: Vector3) -> void:
	if player:
		player.apply_external_impulse(impulse)


func override_player_state(state_name: String) -> void:
	if player:
		player.request_state_override(state_name)
