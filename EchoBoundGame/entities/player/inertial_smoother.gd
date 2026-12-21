class_name InertialSmoother
extends SkeletonModifier3D
## Momentum-preserving dead-blending SkeletonModifier3D across all parkour and Flow clips.
## Retains shown_p/shown_q, t/dur, and kick() for VFX and runtime test compatibility.

const TAU_EXT: float = 0.07

var t: float = 1.0
var dur: float = 0.2
var base_dur: float = 0.2
var pending: bool = false
var shown_q: Array[Quaternion] = []
var shown_p: Array[Vector3] = []
var _tt: float = 99.0
var _wq: Array[Vector3] = []
var _wp: Array[Vector3] = []
var _sq: Array[Quaternion] = []
var _sp: Array[Vector3] = []
var _sw: Array[Vector3] = []
var _sv: Array[Vector3] = []
var _off: Array[Vector3] = []


func kick(d: float) -> void:
	pending = true
	base_dur = maxf(d, 0.01)
	dur = base_dur


static func _qlog(a: Quaternion) -> Vector3:
	var b: Quaternion = a if a.w >= 0.0 else Quaternion(-a.x, -a.y, -a.z, -a.w)
	var v := Vector3(b.x, b.y, b.z)
	var l: float = v.length()
	if l < 0.000001:
		return Vector3.ZERO
	return v / l * 2.0 * atan2(l, b.w)


static func _qexp(r: Vector3) -> Quaternion:
	var a: float = r.length()
	if a < 0.000001:
		return Quaternion.IDENTITY
	return Quaternion(r / a, a)


func _process_modification() -> void:
	var s := get_skeleton()
	if not s:
		return
	var n: int = s.get_bone_count()
	if n <= 0:
		return
	var dt: float = get_process_delta_time()
	if shown_q.size() != n:
		shown_q.resize(n)
		_sq.resize(n)
		shown_p.resize(n)
		_wq.resize(n)
		_wp.resize(n)
		_sp.resize(n)
		_sw.resize(n)
		_sv.resize(n)
		_off.resize(n)
		for b in n:
			shown_q[b] = s.get_bone_pose_rotation(b)
			_sq[b] = shown_q[b]
			shown_p[b] = s.get_bone_pose_position(b)
			_sp[b] = shown_p[b]
			_wq[b] = Vector3.ZERO
			_wp[b] = Vector3.ZERO
			_sw[b] = Vector3.ZERO
			_sv[b] = Vector3.ZERO
			_off[b] = Vector3.ZERO
		pending = false
		_tt = 99.0
		t = 1.0
		return
	if pending:
		pending = false
		var tot: float = 0.0
		for b in n:
			_sq[b] = shown_q[b]
			_sp[b] = shown_p[b]
			_sw[b] = _wq[b]
			_sv[b] = _wp[b]
			_off[b] = Vector3.ZERO
			tot += rad_to_deg(shown_q[b].angle_to(s.get_bone_pose_rotation(b)))
		dur = maxf(base_dur + clampf(tot / float(n) / 400.0, 0.0, 0.2), 0.01)
		_tt = 0.0
		t = 0.0
	var w: float = 1.0
	var ext: float = 0.0
	if _tt < dur:
		var u: float = clampf(_tt / dur, 0.0, 1.0)
		w = u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
		ext = TAU_EXT * (1.0 - exp(-_tt / TAU_EXT))
		t = u
	else:
		t = 1.0
	for b in n:
		var rq: Quaternion = s.get_bone_pose_rotation(b)
		var rp: Vector3 = s.get_bone_pose_position(b)
		var nq: Quaternion = rq
		var np: Vector3 = rp
		if w < 1.0:
			var d: Quaternion = (_qexp(_sw[b] * ext) * _sq[b]).normalized() * rq.inverse()
			var r: Vector3 = _qlog(d)
			var l: float = r.length()
			if l > 0.000001:
				var alt: Vector3 = r - r / l * TAU
				r = r if (r - _off[b]).length() <= (alt - _off[b]).length() else alt
			_off[b] = r
			nq = (_qexp(r * (1.0 - w)) * rq).normalized()
			np = (_sp[b] + _sv[b] * ext).lerp(rp, w)
		if dt > 0.0005:
			_wq[b] = (_qlog(nq * shown_q[b].inverse()) / dt).limit_length(40.0)
			_wp[b] = ((np - shown_p[b]) / dt).limit_length(20.0)
		shown_q[b] = nq
		shown_p[b] = np
		s.set_bone_pose_rotation(b, nq)
		s.set_bone_pose_position(b, np)
	_tt += dt
