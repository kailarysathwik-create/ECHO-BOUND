class_name InertialSmoother
extends SkeletonModifier3D
## Quintic inertialization SkeletonModifier3D smoothing pose transitions across all 39 clips.

var t: float = 1.0
var dur: float = 0.2
var pending: bool = false
var shown_q: Array[Quaternion] = []
var shown_p: Array[Vector3] = []
var off_q: Array[Quaternion] = []
var off_p: Array[Vector3] = []


func kick(d: float) -> void:
	pending = true
	dur = maxf(d, 0.01)


func _process_modification() -> void:
	var s := get_skeleton()
	if not s:
		return
	var n: int = s.get_bone_count()
	if n <= 0:
		return
	if shown_q.size() != n:
		for a in [shown_q, shown_p, off_q, off_p]:
			a.resize(n)
		off_q.fill(Quaternion.IDENTITY)
		off_p.fill(Vector3.ZERO)
		pending = false
	elif pending:
		for b in n:
			off_q[b] = (shown_q[b] * s.get_bone_pose_rotation(b).inverse()).normalized()
			off_p[b] = shown_p[b] - s.get_bone_pose_position(b)
		t = 0.0
		pending = false
	var w: float = 1.0 - t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
	for b in n:
		var oq: Quaternion = off_q[b]
		if oq.w < 0.0:
			oq = -oq
		var next_q: Quaternion = (
			Quaternion.IDENTITY.slerp(oq, w) * s.get_bone_pose_rotation(b)
		).normalized()
		shown_q[b] = next_q
		shown_p[b] = s.get_bone_pose_position(b) + off_p[b] * w
		s.set_bone_pose_rotation(b, shown_q[b])
		s.set_bone_pose_position(b, shown_p[b])
