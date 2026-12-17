class_name PlayerState
extends FSMState

## Typed Player state base class with shared camera, floor-snap, and handoff helpers.

var player: Player


func _ready() -> void:
	if owner and not owner.is_node_ready():
		await owner.ready
	player = owner as Player
	assert(player != null, "PlayerState must be a child of the Player node.")


func set_ground_snap(enabled: bool) -> void:
	if player and player.config:
		player.floor_snap_length = player.config.ground_snap_length if enabled else 0.0


func set_camera_fov(
	fov_value: float,
	roll_degrees: float = 0.0,
	spring_len: float = -1.0,
	shoulder_side: int = 1
) -> void:
	if player and player.camera_rig:
		player.camera_rig.set_camera_fov(fov_value, roll_degrees, spring_len, shoulder_side)


func take_pending_vault() -> Dictionary:
	var data: Dictionary = player.pending_vault
	player.pending_vault = {}
	return data


func take_pending_wall() -> Dictionary:
	var data: Dictionary = player.pending_wall
	player.pending_wall = {}
	return data


func take_pending_ledge() -> Dictionary:
	var data: Dictionary = player.pending_ledge
	player.pending_ledge = {}
	return data
