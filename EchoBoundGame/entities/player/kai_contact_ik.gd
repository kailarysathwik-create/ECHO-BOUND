extends Node
## World-space stance locks and contextual hand targets using Godot's TwoBoneIK3D.

const CHAINS := [
	["LeftUpLeg", "LeftLeg", "LeftFoot"], ["RightUpLeg", "RightLeg", "RightFoot"],
	["LeftArm", "LeftForeArm", "LeftHand"], ["RightArm", "RightForeArm", "RightHand"],
]
const ANKLE_HEIGHT: float = 0.075

var _player: CharacterBody3D
var _skeleton: Skeleton3D
var _ik: TwoBoneIK3D
var _targets: Array[Node3D] = []
var _poles: Array[Node3D] = []
var _bones: Array[Vector3i] = []
var _locks: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _influences: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])


func setup(player: CharacterBody3D, skeleton: Skeleton3D) -> void:
	_player = player
	_skeleton = skeleton
	_ik = TwoBoneIK3D.new()
	_ik.name = "KaiContactIK"
	skeleton.add_child(_ik)
	_ik.setting_count = CHAINS.size()
	for i in CHAINS.size():
		var chain: Array = CHAINS[i]
		var indices := Vector3i(
			skeleton.find_bone(chain[0]), skeleton.find_bone(chain[1]), skeleton.find_bone(chain[2])
		)
		_bones.append(indices)
		var target := _marker("ContactTarget%d" % i)
		var pole := _marker("ContactPole%d" % i)
		_targets.append(target)
		_poles.append(pole)
		_ik.set_root_bone_name(i, chain[0])
		_ik.set_middle_bone_name(i, chain[1])
		_ik.set_end_bone_name(i, chain[2])
		_ik.set_target_node(i, _ik.get_path_to(target))
		_ik.set_pole_node(i, _ik.get_path_to(pole))
	_ik.set_influence(0.0)


func _marker(label: String) -> Node3D:
	var marker := Node3D.new()
	marker.name = label
	add_child(marker)
	marker.top_level = true
	return marker


func _bone_world(index: int) -> Vector3:
	return _skeleton.to_global(_skeleton.get_bone_global_pose(index).origin)


func update_contacts() -> void:
	if not _skeleton or _bones.size() != 4:
		return
	var state: int = int(_player.get("state"))
	var facing: Vector3 = _player.get("facing") as Vector3
	var delta: float = get_physics_process_delta_time()
	var smooth_k: float = 1.0 - exp(-14.0 * delta)
	var max_influence: float = 0.0
	for i in 4:
		var bones: Vector3i = _bones[i]
		if bones.x < 0 or bones.y < 0 or bones.z < 0:
			continue
		var root_pos: Vector3 = _bone_world(bones.x)
		var middle: Vector3 = _bone_world(bones.y)
		var end: Vector3 = _bone_world(bones.z)
		_targets[i].global_position = end
		_poles[i].global_position = middle
		var active: float = 0.0
		if i < 2:
			active = _update_foot(i, state, facing, root_pos, middle, end)
		else:
			active = _update_hand(i, state, facing, root_pos)
		_influences[i] = lerpf(_influences[i], active, smooth_k)
		_targets[i].global_position = end.lerp(_targets[i].global_position, _influences[i])
		_poles[i].global_position = middle.lerp(_poles[i].global_position, _influences[i])
		max_influence = maxf(max_influence, _influences[i])
	_ik.set_influence(max_influence)


func _update_foot(
	i: int, state: int, facing: Vector3, root_pos: Vector3, middle: Vector3, end: Vector3
) -> float:
	if state != Player.S.GROUND:
		_locks[i] = Vector3.INF
		return 0.0
	var flat_speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	if flat_speed > 5.8:
		_locks[i] = Vector3.INF
		return 0.0
	var hit: Dictionary = _player.call("_ray", end + Vector3.UP * 0.18, Vector3.DOWN * 0.58)
	var contact: bool = not hit.is_empty() and (hit.normal as Vector3).y > 0.65
	if not contact:
		_locks[i] = Vector3.INF
		return 0.0
	var ground: Vector3 = hit.position as Vector3
	var length: float = root_pos.distance_to(middle) + middle.distance_to(end)
	if _locks[i] != Vector3.INF:
		if end.y - ground.y > 0.22 or root_pos.distance_to(_locks[i]) > length * 0.99:
			_locks[i] = Vector3.INF
	if _locks[i] == Vector3.INF and end.y - ground.y < 0.16:
		_locks[i] = ground + Vector3.UP * ANKLE_HEIGHT
	if _locks[i] != Vector3.INF:
		_targets[i].global_position = _locks[i]
		_poles[i].global_position = root_pos + facing * 0.8
		return 0.85 if flat_speed < 0.8 else 0.45
	return 0.0


func _update_hand(i: int, state: int, facing: Vector3, root_pos: Vector3) -> float:
	var target: Vector3 = Vector3.INF
	var weight: float = 0.0
	if state == Player.S.HANG:
		var side: Vector3 = facing.cross(Vector3.UP) * (-0.22 if i == 2 else 0.22)
		target = _player.global_position + facing * 0.40 + side
		target.y = float(_player.get("hang_top_y"))
		weight = 0.72
	elif state == Player.S.VAULT or str(_player.get("current")) == "front_handspring":
		var hit: Dictionary = _player.call("_ray", root_pos, facing * 0.9)
		if not hit.is_empty():
			target = hit.position as Vector3
			weight = 0.42
	else:
		var flow: Node = _player.get_node_or_null("FlowExtras")
		if flow and flow.has_method("get_grapple_anchor"):
			var anchor: Vector3 = flow.call("get_grapple_anchor") as Vector3
			if anchor != Vector3.INF:
				target = root_pos + root_pos.direction_to(anchor) * 0.58
				weight = 0.55
	if target != Vector3.INF:
		_targets[i].global_position = target
		_poles[i].global_position = root_pos - Vector3.UP * 0.6 + facing * 0.2
		return weight
	return 0.0
