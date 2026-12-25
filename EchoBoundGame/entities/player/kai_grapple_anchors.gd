extends RefCounted
## Select visible anchors near the camera reticle, then fall back to a solid surface.

const MAX_DISTANCE := 38.0
const MIN_DISTANCE := 3.0

static func select(player: CharacterBody3D, camera: Camera3D) -> Dictionary:
	var origin := camera.global_position
	var forward := -camera.global_basis.z
	var best: Dictionary = {}
	var best_score := -INF
	for node: Node in player.get_tree().get_nodes_in_group(&"grapple"):
		if not node is Node3D or node.is_in_group(&"grapple_forbidden"):
			continue
		var anchor := node as Node3D
		var offset := anchor.global_position - origin
		var distance := offset.length()
		if distance < MIN_DISTANCE or distance > MAX_DISTANCE:
			continue
		var alignment := forward.dot(offset / distance)
		if alignment < 0.88:
			continue
		var obstruction: Dictionary = player.call("_ray", origin, offset)
		if not obstruction.is_empty():
			var collider: Object = obstruction.get("collider")
			if collider != anchor and not (collider is Node and (collider as Node).is_ancestor_of(anchor)):
				continue
		var score := alignment * 10.0 - distance / MAX_DISTANCE
		if score > best_score:
			best_score = score
			best = {"position": anchor.global_position, "collider": anchor}
	if not best.is_empty():
		return best
	var hit: Dictionary = player.call("_ray", origin, forward * MAX_DISTANCE)
	if hit.is_empty():
		return {}
	var body: Object = hit.get("collider")
	if not body is StaticBody3D or body.is_in_group(&"grapple_forbidden"):
		return {}
	var distance := (hit.position as Vector3).distance_to(player.global_position + Vector3.UP * 0.85)
	if (hit.normal as Vector3).y > 0.62 or distance < MIN_DISTANCE or distance > MAX_DISTANCE:
		return {}
	return hit
