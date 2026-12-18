extends CharacterBody3D
## Attach to a CharacterBody3D (no collider needed) and add parkour_moves.glb as its child.
## Q/E side flip, Tab lock-on strafe.
## WASD move, Space jump/vault/flip (hold to float), C slide, Shift air dash, right-drag camera.

@export var spawn_test_course := true
@export var run_speed := 8.0
@export var jump_force := 8.0
@export var gravity := 22.0
@export var roll_impact := 12.5

enum S { GROUND, AIR, WALL, SLIDE, VAULT, ROLL, DASH }
const LOOPS := ["idle", "run", "wall_run", "wall_run_left", "antigrav_float", "run_back", "strafe_left", "strafe_right"]
const LAND_AT := {"jump": 0.84, "antigrav_flip": 0.96, "corkscrew": 1.0, "wall_kick": 0.9, "air_dash": 1.0, "jump_left": 0.84, "corkscrew_left": 1.0, "wall_kick_left": 0.9, "side_flip_left": 0.86, "side_flip_right": 0.86, "back_flip": 0.92, "dash_left": 0.65, "dash_right": 0.65}
const TOON := "shader_type spatial; render_mode specular_disabled; void fragment(){ALBEDO=COLOR.rgb;} void light(){float n=dot(NORMAL,LIGHT); float b=n>0.55?1.0:(n>0.05?0.6:0.25); DIFFUSE_LIGHT+=LIGHT_COLOR*b*ATTENUATION/PI;}"
const OUTLINE := "shader_type spatial; render_mode unshaded, cull_front; void vertex(){VERTEX+=NORMAL*0.012;} void fragment(){ALBEDO=vec3(0.02,0.02,0.06);}"

var state := S.GROUND
var model: Node3D
var anim: AnimationPlayer
var skel: Skeleton3D
var cam := Camera3D.new()
var col := CollisionShape3D.new()
var shape := CapsuleShape3D.new()
var facing := Vector3.FORWARD
var current := ""
var flips := 0
var tricks := 0
var can_dash := true
var timer := 0.0
var wall_cd := 0.0
var shake := 0.0
var echo_t := 0.0
var yaw := 0.0
var wall_n := Vector3.ZERO
var vault_from := Vector3.ZERO
var vault_time := 0.6
var dash_dir := Vector3.ZERO
var strafing := false
var wall_right := true
var slow_t := 0.0
var slow_to := 1.0
var smooth := Smoother.new()

# Inertialization: on every clip change, the old pose offset eases out to zero.
class Smoother extends SkeletonModifier3D:
	var t := 1.0
	var dur := 0.2
	var pending := false
	var shown_q: Array[Quaternion] = []
	var shown_p: Array[Vector3] = []
	var off_q: Array[Quaternion] = []
	var off_p: Array[Vector3] = []

	func kick(d: float) -> void:
		pending = true
		dur = d

	func _process_modification() -> void:
		var s := get_skeleton()
		var n := s.get_bone_count()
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
		var w := 1.0 - t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
		for b in n:
			shown_q[b] = (Quaternion.IDENTITY.slerp(off_q[b], w) * s.get_bone_pose_rotation(b)).normalized()
			shown_p[b] = s.get_bone_pose_position(b) + off_p[b] * w
			s.set_bone_pose_rotation(b, shown_q[b])
			s.set_bone_pose_position(b, shown_p[b])

func _ready() -> void:
	var keys := {"left": KEY_A, "right": KEY_D, "fwd": KEY_W, "back": KEY_S, "jump": KEY_SPACE, "slide": KEY_C, "dash": KEY_SHIFT, "dodge_l": KEY_Q, "dodge_r": KEY_E, "lock": KEY_TAB}
	for k in keys:
		if not InputMap.has_action("pk_" + k):
			InputMap.add_action("pk_" + k)
			var e := InputEventKey.new()
			e.physical_keycode = keys[k]
			InputMap.action_add_event("pk_" + k, e)
	col.shape = shape
	shape.radius = 0.35
	_height(1.8)
	add_child(col)
	anim = find_children("*", "AnimationPlayer", true, false)[0]
	model = anim.get_parent()
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	skel.add_child(smooth)
	get_tree().physics_interpolation = true
	for n in LOOPS:
		anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var toon := _shader(TOON)
	toon.next_pass = _shader(OUTLINE)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = toon
	cam.top_level = true
	add_child(cam)
	cam.make_current()
	cam.global_position = global_position + Vector3(0, 2.4, 5.5)
	if spawn_test_course:
		_block(Vector3(0, -0.5, -20), Vector3(60, 1, 80), Color(0.2, 0.22, 0.38))
		_block(Vector3(0, 0.45, -7), Vector3(3, 0.9, 0.5), Color(0.95, 0.72, 0.3))
		_block(Vector3(4, 2.5, -20), Vector3(0.5, 5, 18), Color(0.48, 0.42, 0.66))
		_block(Vector3(-6, 0.75, -3), Vector3(3, 1.5, 3), Color(0.25, 0.75, 0.7))
		_block(Vector3(-6, 2, -7), Vector3(3, 4, 3), Color(0.25, 0.75, 0.7))
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, 30, 0)
		sun.shadow_enabled = true
		add_child(sun)
		sun.top_level = true

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		yaw -= e.relative.x * 0.005

func _physics_process(delta: float) -> void:
	var i := Input.get_vector("pk_left", "pk_right", "pk_fwd", "pk_back")
	var wish := Vector3(i.x, 0, i.y).rotated(Vector3.UP, yaw)
	var flat := Vector3(velocity.x, 0, velocity.z)
	var jump := Input.is_action_just_pressed("pk_jump")
	timer -= delta
	wall_cd -= delta
	if Input.is_action_just_pressed("pk_lock"):
		strafing = not strafing
	var aim := Vector3.FORWARD.rotated(Vector3.UP, yaw) if strafing else wish
	var turn := 0.0
	if aim.length() > 0.1 and state in [S.GROUND, S.AIR]:
		var rate := (14.0 if state == S.GROUND else 4.0) * delta
		turn = clampf(facing.signed_angle_to(aim.normalized(), Vector3.UP), -rate, rate)
		facing = facing.rotated(Vector3.UP, turn).normalized()
	var lean := clampf(-turn / delta * 0.03, -0.22, 0.22) * clampf(flat.length() / run_speed, 0, 1)
	model.rotation.z = lerpf(model.rotation.z, lean, 1 - exp(-8 * delta))
	var right := facing.cross(Vector3.UP)
	var side := wish.dot(right)
	var dodge := int(Input.is_action_just_pressed("pk_dodge_r")) - int(Input.is_action_just_pressed("pk_dodge_l"))
	var lead := "" if not anim.is_playing() or anim.current_animation_position < 0.25 else "_left"
	match state:
		S.GROUND:
			flat = flat.move_toward(wish * run_speed, 45 * delta)
			velocity = Vector3(flat.x, -1, flat.z)
			if dodge != 0:
				velocity = right * dodge * 9 + Vector3.UP * 5.5
				state = S.AIR
				_play("side_flip_right" if dodge > 0 else "side_flip_left", 0.12)
			elif jump:
				if not _try_vault():
					velocity.y = jump_force
					state = S.AIR
					_play("jump" + lead, 0.16)
			elif Input.is_action_just_pressed("pk_slide") and flat.length() > 4:
				state = S.SLIDE
				timer = 0.75
				_height(0.9)
				_play("slide" + lead, 0.14)
			elif timer <= 0 and (wish.length() > 0.1 or current in LOOPS or not anim.is_playing()):
				_loco(flat)
		S.AIR:
			if wish:
				flat = flat.move_toward(wish * run_speed, (40.0 if flat.length() > run_speed else 14.0) * delta)
			velocity.x = flat.x
			velocity.z = flat.z
			var floating := Input.is_action_pressed("pk_jump") and velocity.y < -2
			velocity.y -= gravity * (0.2 if floating else 1.0) * delta
			if floating:
				velocity.y = move_toward(velocity.y, -2.5, 30 * delta) if velocity.y < -2.5 else velocity.y
				_play("antigrav_float")
			var n := _wall()
			if (jump or dodge != 0) and flips < 1:
				flips += 1
				var trick: String = ["antigrav_flip", "corkscrew", "corkscrew_left"][tricks % 3]
				tricks += 1
				if dodge != 0 or absf(side) > 0.5:
					trick = "side_flip_right" if (dodge if dodge != 0 else side) > 0 else "side_flip_left"
					velocity += right * dodge * 6
				elif wish.dot(facing) < -0.5:
					trick = "back_flip"
				velocity.y = jump_force
				_play(trick, 0.18)
				_slowmo(0.55, 0.25)
			elif Input.is_action_just_pressed("pk_dash") and can_dash:
				can_dash = false
				state = S.DASH
				timer = 0.45
				shake = 0.4
				dash_dir = wish.normalized() if wish else facing
				_play("dash_right" if side > 0.6 else ("dash_left" if side < -0.6 else "air_dash"), 0.1)
			elif n != Vector3.ZERO and wall_cd <= 0 and flat.length() > 3:
				state = S.WALL
				wall_n = n
				timer = 1.4
				velocity.y = 2
			elif LAND_AT.has(current) and anim.is_playing():
				anim.speed_scale = clampf((LAND_AT[current] - 0.06 - anim.current_animation_position) / 0.2, 0.0, 1.0)
		S.WALL:
			var along := wall_n.cross(Vector3.UP)
			if along.dot(facing) < 0:
				along = -along
			facing = facing.slerp(along, 1 - exp(-14 * delta)).normalized()
			var vy := maxf(velocity.y - 5 * delta, -2)
			velocity = along * run_speed - wall_n
			velocity.y = vy
			wall_right = (-wall_n).dot(right) > 0
			_play("wall_run" if wall_right else "wall_run_left")
			if jump:
				velocity = wall_n * 7 + along * run_speed * 0.6 + Vector3.UP * jump_force
				state = S.AIR
				wall_cd = 0.25
				shake = 0.3
				_play("wall_kick" if wall_right else "wall_kick_left", 0.18)
			elif timer <= 0 or _wall() == Vector3.ZERO:
				state = S.AIR
				wall_cd = 0.4
		S.SLIDE:
			velocity = facing * 10
			velocity.y = -1
			if timer <= 0 and _ray(global_position + Vector3.UP * 0.2, Vector3.UP * 1.7).is_empty():
				state = S.GROUND
				_height(1.8)
		S.ROLL:
			velocity = facing * run_speed
			velocity.y = -1
			if timer <= 0:
				state = S.GROUND
		S.DASH:
			velocity = dash_dir * 20
			if timer <= 0:
				state = S.AIR
		S.VAULT:
			var k := clampf(1.0 - timer / vault_time, 0, 1)
			global_position = vault_from + facing * 3.0 * k + Vector3.UP * sin(PI * k) * 0.9
			if timer <= 0:
				col.disabled = false
				state = S.AIR
				velocity = facing * run_speed
	if state != S.VAULT:
		var impact := -velocity.y
		move_and_slide()
		if state == S.AIR and is_on_floor():
			_land(impact)
	model.rotation.y = lerp_angle(model.rotation.y, atan2(facing.x, facing.z), 1 - exp(-15 * delta))
	_juice(delta)

func _land(impact: float) -> void:
	state = S.GROUND
	flips = 0
	can_dash = true
	anim.speed_scale = 1
	timer = 0.18
	if impact > roll_impact:
		state = S.ROLL
		timer = 0.7
		shake = 0.8
		_play("roll_land" + ("" if tricks % 2 == 0 else "_left"), 0.2)
	elif LAND_AT.has(current):
		smooth.kick(0.14)
		anim.seek(LAND_AT[current], true)
		shake = clampf(impact / 16, 0, 0.7)

func _juice(delta: float) -> void:
	var target := global_position + Vector3.UP * 1.3
	cam.global_position = cam.global_position.lerp(target + Vector3(0, 1.1, 5.5).rotated(Vector3.UP, yaw), 1 - exp(-10 * delta))
	cam.look_at(target)
	var kick := 18.0 if state == S.DASH else (8.0 if velocity.length() > 6 else 0.0)
	cam.fov = lerpf(cam.fov, 70 + kick, 1 - exp(-6 * delta))
	shake = move_toward(shake, 0, delta * 3)
	cam.h_offset = randf_range(-0.15, 0.15) * shake
	cam.v_offset = randf_range(-0.15, 0.15) * shake
	echo_t -= delta
	var flashy := state in [S.DASH, S.WALL, S.SLIDE, S.VAULT] or current in ["antigrav_flip", "corkscrew", "corkscrew_left", "back_flip", "side_flip_left", "side_flip_right"] and state == S.AIR
	if flashy and echo_t <= 0:
		echo_t = 0.07
		_echo()

func _echo() -> void:
	var g: Skeleton3D = skel.duplicate()
	for c in g.get_children():
		if c is SkeletonModifier3D:
			c.free()
	g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_parent().add_child(g)
	g.global_transform = skel.global_transform
	for b in skel.get_bone_count():
		g.set_bone_pose_position(b, smooth.shown_p[b])
		g.set_bone_pose_rotation(b, smooth.shown_q[b])
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.25, 0.9, 0.82, 0.3)
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m
	var tw := g.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(g.queue_free)

func _slowmo(amount: float, seconds: float) -> void:
	slow_to = amount
	slow_t = seconds

func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	slow_t -= real
	Engine.time_scale = move_toward(Engine.time_scale, slow_to if slow_t > 0 else 1.0, real * 3)
	smooth.t = minf(1.0, smooth.t + delta / smooth.dur)

func _play(n: String, from := 0.0) -> void:
	if current == n and n in LOOPS:
		return
	var keep := current in LOOPS and n in LOOPS and anim.is_playing()
	var at := anim.current_animation_position if keep else from
	smooth.kick(0.25 if n in LOOPS else 0.16)
	current = n
	anim.speed_scale = 1.0
	anim.play(n, 0.0)
	anim.seek(at, true)

func _loco(flat: Vector3) -> void:
	if flat.length() < 1:
		_play("idle")
		return
	var n := "run"
	if strafing:
		var f := flat.normalized()
		var fwd := f.dot(facing)
		if fwd < -0.6:
			n = "run_back"
		elif fwd < 0.6:
			n = "strafe_right" if f.dot(facing.cross(Vector3.UP)) > 0 else "strafe_left"
	_play(n)
	anim.speed_scale = clampf(flat.length() / run_speed, 0.55, 1.15)

func _height(h: float) -> void:
	shape.height = h
	col.position.y = h / 2

func _ray(from: Vector3, dir: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir, collision_mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)

func _wall() -> Vector3:
	var right := facing.cross(Vector3.UP)
	for side in [right, -right]:
		var hit := _ray(global_position + Vector3.UP, side * 0.85)
		if hit and absf(hit.normal.y) < 0.2:
			return hit.normal
	return Vector3.ZERO

func _try_vault() -> bool:
	if _ray(global_position + Vector3.UP * 0.5, facing * 1.6).is_empty() or not _ray(global_position + Vector3.UP * 1.4, facing * 2.2).is_empty():
		return false
	state = S.VAULT
	vault_time = clampf(3.0 / maxf(velocity.length(), 5.0), 0.4, 0.65)
	timer = vault_time
	vault_from = global_position
	col.disabled = true
	var clip: String = ["vault", "side_vault_right", "side_vault_left"][tricks % 3]
	tricks += 1
	_play(clip, 0.1)
	anim.speed_scale = 0.8 / vault_time
	return true

func _shader(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m

func _block(pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	var c := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	mat.albedo_color = color
	box.size = size
	box.material = mat
	mesh.mesh = box
	bs.size = size
	c.shape = bs
	body.add_child(mesh)
	body.add_child(c)
	body.position = pos
	get_parent().add_child.call_deferred(body)
