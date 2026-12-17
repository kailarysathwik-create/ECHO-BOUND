class_name KaiFlowAnimator
extends SkeletonModifier3D

## Real-time procedural water-flow secondary animation layer running after AnimationTree.
## Adds turn banking, acceleration/braking weight shift, landing spring squash, gaze tracking,
## airborne velocity articulation, and terrain slope adaptation with zero physics lag.

const MAX_BANK_RAD := 0.28
const MAX_ACCEL_PITCH_RAD := 0.16
const MAX_GAZE_YAW_RAD := 0.62
const MAX_GAZE_PITCH_RAD := 0.36
const SPRING_OMEGA := 20.0
const SPRING_DAMPING := 0.86

var _player: Node3D
var _bones_cached: bool = false
var _hips_idx: int = -1
var _spine_idx: int = -1
var _spine1_idx: int = -1
var _spine2_idx: int = -1
var _neck_idx: int = -1
var _head_idx: int = -1

var _prev_facing: Vector3 = Vector3.FORWARD
var _prev_horiz_vel: Vector3 = Vector3.ZERO
var _was_on_floor: bool = true
var _peak_fall_speed: float = 0.0

var _bank_rad: float = 0.0
var _pitch_rad: float = 0.0
var _gaze_yaw_rad: float = 0.0
var _gaze_pitch_rad: float = 0.0
var _squash_y: float = 0.0
var _squash_vel: float = 0.0


## Binds this modifier explicitly to the owning Player controller node.
func setup_flow(p_player: Node3D) -> void:
	_player = p_player
	if _player:
		var facing: Vector3 = _player.get("velocity") as Vector3
		if facing.length_squared() < 0.001:
			_prev_facing = -_player.global_transform.basis.z
			_prev_facing.y = 0.0
			if _prev_facing.length_squared() > 0.0001:
				_prev_facing = _prev_facing.normalized()
			else:
				_prev_facing = Vector3.FORWARD


## Triggers a critically damped vertical torso squash impulse on landing impacts.
func trigger_land_impact(fall_speed: float) -> void:
	var strength: float = clampf(fall_speed / 15.0, 0.18, 1.0)
	_squash_vel -= 2.45 * strength
	_pitch_rad += 0.22 * strength


func _process_modification_with_delta(delta: float) -> void:
	var skel: Skeleton3D = get_skeleton()
	if not skel or not _player or not is_instance_valid(_player):
		return
	if not _bones_cached:
		_cache_bones(skel)
	if _hips_idx == -1:
		return

	var dt: float = clampf(delta, 0.001, 0.05)
	_step_dynamics(dt)
	_apply_procedural_pose(skel)


func _cache_bones(skel: Skeleton3D) -> void:
	_hips_idx = skel.find_bone("Hips")
	_spine_idx = skel.find_bone("Spine")
	_spine1_idx = skel.find_bone("Spine1")
	_spine2_idx = skel.find_bone("Spine2")
	_neck_idx = skel.find_bone("Neck")
	_head_idx = skel.find_bone("Head")
	_bones_cached = true


func _step_dynamics(dt: float) -> void:
	var vel: Vector3 = _player.get("velocity") as Vector3
	var horiz_vel := Vector3(vel.x, 0.0, vel.z)
	var speed: float = horiz_vel.length()
	var on_floor: bool = _player.call("is_on_floor") as bool
	var state_name: String = ""
	var sm: Node = _player.get("state_machine") as Node
	if sm and sm.has_method("get_current_state_name"):
		state_name = sm.call("get_current_state_name") as String

	var facing: Vector3 = Vector3.FORWARD
	if _player.has_method("get_facing_direction"):
		facing = _player.call("get_facing_direction") as Vector3
	if facing.length_squared() < 0.0001:
		facing = Vector3.FORWARD

	# Track falling impact & trigger spring absorption smoothly on floor contact
	if not on_floor:
		if vel.y < 0.0:
			_peak_fall_speed = maxf(_peak_fall_speed, -vel.y)
	elif not _was_on_floor and _peak_fall_speed > 2.2:
		trigger_land_impact(_peak_fall_speed)
		_peak_fall_speed = 0.0
	else:
		_peak_fall_speed = 0.0
	_was_on_floor = on_floor

	# Critically damped spring integration for Hip landing compression (m)
	var force_y: float = -SPRING_OMEGA * SPRING_OMEGA * _squash_y
	force_y -= 2.0 * SPRING_DAMPING * SPRING_OMEGA * _squash_vel
	_squash_vel += force_y * dt
	_squash_y = clampf(_squash_y + _squash_vel * dt, -0.22, 0.04)
	if absf(_squash_y) < 0.0005 and absf(_squash_vel) < 0.001:
		_squash_y = 0.0
		_squash_vel = 0.0

	# Turn-rate centrifugal bank + Slide slope/carve lean + Accel/Braking & Air pitch
	var cross_y: float = _prev_facing.cross(facing).y
	var dot_f: float = clampf(_prev_facing.dot(facing), -1.0, 1.0)
	var yaw_rate: float = clampf(atan2(cross_y, dot_f) / dt, -7.0, 7.0)
	var speed_gain: float = clampf(speed / 6.5, 0.0, 1.15)
	var target_bank: float = clampf(-yaw_rate * 0.048 * speed_gain, -MAX_BANK_RAD, MAX_BANK_RAD)

	var dv: Vector3 = (horiz_vel - _prev_horiz_vel) / dt
	var fwd_accel: float = clampf(dv.dot(facing), -24.0, 24.0)
	var target_pitch: float = clampf(fwd_accel * 0.007, -0.10, MAX_ACCEL_PITCH_RAD)

	if state_name == "Slide" and on_floor:
		var fnorm: Vector3 = _player.call("get_floor_normal") as Vector3
		var slope_pitch: float = clampf(asin(clampf(-fnorm.dot(facing), -0.6, 0.6)), -0.35, 0.42)
		target_pitch += slope_pitch * 0.65
		target_bank *= 1.35
	elif not on_floor and state_name != "LedgeGrab" and state_name != "VerticalWallRun":
		if vel.y > 1.2:
			target_pitch -= clampf(vel.y * 0.015, 0.0, 0.11)
		elif vel.y < -2.0:
			target_pitch += clampf((-vel.y - 2.0) * 0.016, 0.0, 0.22)
		else:
			target_pitch += 0.08

	target_pitch += clampf(-_squash_y * 1.45, 0.0, 0.26)
	var alpha: float = 1.0 - exp(-12.0 * dt)
	_bank_rad = lerpf(_bank_rad, target_bank, alpha)
	_pitch_rad = lerpf(_pitch_rad, target_pitch, alpha)

	# Smooth camera gaze look-at relative to Kai's facing (+Y yaw, +X pitch in Skeleton space)
	var cam_fwd: Vector3 = facing
	var cam_pitch_world: float = 0.0
	var vp: Viewport = _player.get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp else null
	if cam:
		var raw_fwd: Vector3 = -cam.global_transform.basis.z
		cam_pitch_world = clampf(asin(clampf(raw_fwd.y, -0.8, 0.8)), -0.45, 0.45)
		raw_fwd.y = 0.0
		if raw_fwd.length_squared() > 0.001:
			cam_fwd = raw_fwd.normalized()

	var g_cross: float = facing.cross(cam_fwd).y
	var g_dot: float = clampf(facing.dot(cam_fwd), -1.0, 1.0)
	var gaze_gain: float = 0.85 if speed < 3.5 else 0.55
	var raw_yaw: float = atan2(g_cross, g_dot) * gaze_gain
	var t_yaw: float = clampf(raw_yaw, -MAX_GAZE_YAW_RAD, MAX_GAZE_YAW_RAD)
	var raw_pitch: float = -cam_pitch_world * 0.65
	var t_pitch: float = clampf(raw_pitch, -MAX_GAZE_PITCH_RAD, MAX_GAZE_PITCH_RAD)
	var gaze_alpha: float = 1.0 - exp(-9.5 * dt)
	_gaze_yaw_rad = lerpf(_gaze_yaw_rad, t_yaw, gaze_alpha)
	_gaze_pitch_rad = lerpf(_gaze_pitch_rad, t_pitch, gaze_alpha)

	_prev_facing = facing
	_prev_horiz_vel = horiz_vel


func _apply_procedural_pose(skel: Skeleton3D) -> void:
	# Skeleton3D local space under _kai_node (rotated 180Y):
	# +X = Kai Left, +Y = Up, +Z = Kai Forward.
	# Right-hand +X rotates +Y->+Z (pitch forward); +Z rotates +Y->-X (bank right).
	if _hips_idx != -1:
		var h_pose: Transform3D = skel.get_bone_global_pose(_hips_idx)
		h_pose.origin.y += _squash_y
		var q_hips := Quaternion(Vector3(0.0, 0.0, 1.0), _bank_rad * 0.35)
		h_pose.basis = Basis(q_hips) * h_pose.basis
		skel.set_bone_global_pose(_hips_idx, h_pose)

	if _spine_idx != -1:
		var q_sp := Quaternion(Vector3(1.0, 0.0, 0.0), _pitch_rad * 0.35)
		q_sp = q_sp * Quaternion(Vector3(0.0, 0.0, 1.0), _bank_rad * 0.35)
		_rotate_bone_global(skel, _spine_idx, q_sp)

	if _spine1_idx != -1:
		var q_sp1 := Quaternion(Vector3(1.0, 0.0, 0.0), _pitch_rad * 0.40)
		q_sp1 = q_sp1 * Quaternion(Vector3(0.0, 0.0, 1.0), _bank_rad * 0.30)
		q_sp1 = q_sp1 * Quaternion(Vector3.UP, _gaze_yaw_rad * 0.18)
		_rotate_bone_global(skel, _spine1_idx, q_sp1)

	if _spine2_idx != -1:
		var q_sp2 := Quaternion(Vector3(1.0, 0.0, 0.0), _pitch_rad * 0.25)
		q_sp2 = q_sp2 * Quaternion(Vector3.UP, _gaze_yaw_rad * 0.17)
		_rotate_bone_global(skel, _spine2_idx, q_sp2)

	if _neck_idx != -1:
		var nk_pitch: float = _gaze_pitch_rad * 0.35 - _pitch_rad * 0.22
		var q_nk := Quaternion(Vector3.UP, _gaze_yaw_rad * 0.25)
		q_nk = q_nk * Quaternion(Vector3(1.0, 0.0, 0.0), nk_pitch)
		q_nk = q_nk * Quaternion(Vector3(0.0, 0.0, 1.0), -_bank_rad * 0.30)
		_rotate_bone_global(skel, _neck_idx, q_nk)

	if _head_idx != -1:
		var hd_pitch: float = _gaze_pitch_rad * 0.65 - _pitch_rad * 0.40
		var q_hd := Quaternion(Vector3.UP, _gaze_yaw_rad * 0.40)
		q_hd = q_hd * Quaternion(Vector3(1.0, 0.0, 0.0), hd_pitch)
		q_hd = q_hd * Quaternion(Vector3(0.0, 0.0, 1.0), -_bank_rad * 0.45)
		_rotate_bone_global(skel, _head_idx, q_hd)


func _rotate_bone_global(skel: Skeleton3D, bone_idx: int, q_delta: Quaternion) -> void:
	if q_delta.is_equal_approx(Quaternion.IDENTITY):
		return
	var g_pose: Transform3D = skel.get_bone_global_pose(bone_idx)
	g_pose.basis = Basis(q_delta.normalized()) * g_pose.basis
	skel.set_bone_global_pose(bone_idx, g_pose)
