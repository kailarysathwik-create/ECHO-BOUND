class_name ParkourVfx
extends Node
## Stylized VFX manager for ECHOBOUND parkour: cyan skeleton ghosts, shockwave rings, speed lines.

const MAX_ACTIVE_ECHOES: int = 10
const MAX_ACTIVE_RINGS: int = 6
const SPEED_LINE_COUNT: int = 24

var _player: CharacterBody3D
var _skel: Skeleton3D
var _active_echoes: int = 0
var _active_rings: int = 0
var _speed_lines_root: Node3D
var _speed_lines: Array[MeshInstance3D] = []
var _speed_line_mat: StandardMaterial3D
var _speed_line_mesh: BoxMesh
var _ring_mesh: TorusMesh


func setup(player: CharacterBody3D, skel: Skeleton3D) -> void:
	_player = player
	_skel = skel
	if DisplayServer.get_name() == "headless":
		return
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.78
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 24
	_ring_mesh.ring_segments = 8

	_speed_lines_root = Node3D.new()
	_speed_lines_root.name = "SpeedLines"
	_speed_lines_root.top_level = true
	player.add_child(_speed_lines_root)

	_speed_line_mesh = BoxMesh.new()
	_speed_line_mesh.size = Vector3(0.022, 0.022, 1.35)
	_speed_line_mat = StandardMaterial3D.new()
	_speed_line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_speed_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_speed_line_mat.albedo_color = Color(0.92, 0.98, 1.0, 0.55)

	for _k in SPEED_LINE_COUNT:
		var line := MeshInstance3D.new()
		line.mesh = _speed_line_mesh
		line.material_override = _speed_line_mat
		var side_sign: float = -1.0 if randf() < 0.5 else 1.0
		line.position = Vector3(
			side_sign * (1.2 + randf() * 2.6),
			0.3 + randf() * 2.8,
			randf_range(-7.5, 7.5),
		)
		_speed_lines_root.add_child(line)
		_speed_lines.append(line)


func spawn_echo(smooth: Node) -> void:
	if DisplayServer.get_name() == "headless" or not _skel or not _player:
		return
	if _active_echoes >= MAX_ACTIVE_ECHOES:
		return
	var host := _player.get_parent()
	if not host:
		return
	var g: Skeleton3D = _skel.duplicate() as Skeleton3D
	for c in g.get_children():
		if c is SkeletonModifier3D:
			c.free()
	g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	host.add_child(g)
	g.global_transform = _skel.global_transform
	var bone_count: int = _skel.get_bone_count()
	var use_smooth: bool = smooth != null and smooth.get("shown_p").size() == bone_count
	for b in bone_count:
		var pos: Vector3 = (
			smooth.shown_p[b] if use_smooth else _skel.get_bone_pose_position(b)
		)
		var rot: Quaternion = (
			smooth.shown_q[b] if use_smooth else _skel.get_bone_pose_rotation(b)
		)
		g.set_bone_pose_position(b, pos)
		g.set_bone_pose_rotation(b, rot)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.25, 0.9, 0.82, 0.3)
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		if mi is MeshInstance3D:
			(mi as MeshInstance3D).material_override = m
	_active_echoes += 1
	var tw := g.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(func() -> void:
		_active_echoes = maxi(0, _active_echoes - 1)
		if is_instance_valid(g):
			g.queue_free()
	)


func spawn_ring(pos: Vector3, color: Color = Color(0.5, 1.0, 0.94)) -> void:
	if DisplayServer.get_name() == "headless" or _active_rings >= MAX_ACTIVE_RINGS:
		return
	if not _player or not _ring_mesh:
		return
	var host := _player.get_parent()
	if not host:
		return
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh
	ring.top_level = true
	ring.position = pos
	ring.scale = Vector3(0.55, 0.35, 0.55)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r, color.g, color.b, 0.85)
	ring.material_override = mat
	host.add_child(ring)
	_active_rings += 1
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(3.6, 0.35, 3.6), 0.38).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.38)
	tw.chain().tween_callback(func() -> void:
		_active_rings = maxi(0, _active_rings - 1)
		if is_instance_valid(ring):
			ring.queue_free()
	)


func update_speed_lines(
	delta: float, active: bool, origin: Vector3, move_dir: Vector3, speed: float
) -> void:
	if DisplayServer.get_name() == "headless" or not _speed_lines_root:
		return
	_speed_lines_root.visible = active
	if not active:
		return
	_speed_lines_root.global_position = origin + Vector3.UP * 0.4
	_speed_lines_root.rotation.y = atan2(move_dir.x, move_dir.z)
	var streak_v: float = maxf(speed, 10.0) * 2.6
	for line: MeshInstance3D in _speed_lines:
		line.position.z -= delta * streak_v
		if line.position.z < -7.5:
			line.position.z += 15.0


static func add_block(host: Node, pos: Vector3, size: Vector3, color: Color) -> void:
	if not host:
		return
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
	host.add_child.call_deferred(body)


static func spawn_standalone_course(player: Node3D, host: Node) -> void:
	add_block(
		host, Vector3(0.0, -0.5, -20.0), Vector3(60.0, 1.0, 80.0), Color(0.2, 0.22, 0.38)
	)
	add_block(host, Vector3(0.0, 0.45, -7.0), Vector3(3.0, 0.9, 0.5), Color(0.95, 0.72, 0.3))
	add_block(host, Vector3(4.0, 2.5, -20.0), Vector3(0.5, 5.0, 18.0), Color(0.48, 0.42, 0.66))
	add_block(host, Vector3(-6.0, 0.75, -3.0), Vector3(3.0, 1.5, 3.0), Color(0.25, 0.75, 0.7))
	add_block(host, Vector3(-6.0, 2.0, -7.0), Vector3(3.0, 4.0, 3.0), Color(0.25, 0.75, 0.7))
	if host and host.find_children("*", "DirectionalLight3D", true, false).is_empty():
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
		sun.shadow_enabled = true
		player.add_child(sun)
		sun.top_level = true


static func ensure_inputs() -> void:
	var keys: Dictionary = {
		"left": KEY_A, "right": KEY_D, "fwd": KEY_W, "back": KEY_S,
		"jump": KEY_SPACE, "slide": KEY_C, "dash": KEY_SHIFT, "air_dash": KEY_F,
		"dodge_l": KEY_Q, "dodge_r": KEY_E, "lock": KEY_TAB, "slowmo": KEY_V,
		"controls": KEY_H, "time_skip": KEY_T, "interact": KEY_G, "echo": KEY_B,
		"emote_1": KEY_1, "emote_2": KEY_2, "emote_3": KEY_3, "emote_4": KEY_4, "emote_5": KEY_5,
	}
	for k: String in keys:
		var action_name: String = "pk_" + k
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
			var e := InputEventKey.new()
			e.physical_keycode = keys[k]
			InputMap.action_add_event(action_name, e)
	if not InputMap.has_action("pk_grapple"):
		InputMap.add_action("pk_grapple")
	var grapple_has_mouse: bool = InputMap.action_get_events("pk_grapple").any(
		func(event: InputEvent) -> bool:
			return event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE
	)
	if not grapple_has_mouse:
		var grapple_mouse := InputEventMouseButton.new()
		grapple_mouse.button_index = MOUSE_BUTTON_MIDDLE
		InputMap.action_add_event("pk_grapple", grapple_mouse)
	var grapple_has_pad: bool = InputMap.action_get_events("pk_grapple").any(
		func(event: InputEvent) -> bool:
			return event is InputEventJoypadButton and event.button_index == JOY_BUTTON_DPAD_RIGHT
	)
	if not grapple_has_pad:
		var grapple_pad := InputEventJoypadButton.new()
		grapple_pad.button_index = JOY_BUTTON_DPAD_RIGHT
		grapple_pad.pressed = true
		InputMap.action_add_event("pk_grapple", grapple_pad)
	var joy_btns: Dictionary = {
		"pk_jump": JOY_BUTTON_A, "pk_slide": JOY_BUTTON_B, "pk_air_dash": JOY_BUTTON_X,
		"pk_emote_cycle": JOY_BUTTON_Y, "pk_dash": JOY_BUTTON_LEFT_STICK,
		"pk_dodge_l": JOY_BUTTON_LEFT_SHOULDER, "pk_dodge_r": JOY_BUTTON_RIGHT_SHOULDER,
		"pk_lock": JOY_BUTTON_RIGHT_STICK, "pk_controls": JOY_BUTTON_BACK,
		"pk_time_skip": JOY_BUTTON_DPAD_UP, "respawn": JOY_BUTTON_DPAD_DOWN,
		"pk_interact": JOY_BUTTON_X, "pk_echo": JOY_BUTTON_DPAD_LEFT, "ui_cancel": JOY_BUTTON_START,
	}
	for act: String in joy_btns:
		if not InputMap.has_action(act):
			InputMap.add_action(act)
		var b_idx: JoyButton = joy_btns[act]
		var has_btn := InputMap.action_get_events(act).any(
			func(ev: InputEvent) -> bool:
				return ev is InputEventJoypadButton and ev.button_index == b_idx
		)
		if not has_btn:
			var jb := InputEventJoypadButton.new()
			jb.button_index = b_idx
			jb.pressed = true
			InputMap.action_add_event(act, jb)
	for trig: Array in [["pk_dash", JOY_AXIS_TRIGGER_RIGHT], ["pk_slowmo", JOY_AXIS_TRIGGER_LEFT]]:
		var t_act: String = trig[0]
		var t_ax: JoyAxis = trig[1]
		var has_ax := InputMap.action_get_events(t_act).any(
			func(ev: InputEvent) -> bool:
				return ev is InputEventJoypadMotion and ev.axis == t_ax
		)
		if not has_ax:
			var jm := InputEventJoypadMotion.new()
			jm.axis = t_ax
			jm.axis_value = 1.0
			InputMap.action_add_event(t_act, jm)
	var tier_keys: Dictionary = {
		"echo_normal": KEY_N,
		"echo_moderate": KEY_M,
		"echo_hyper": KEY_K,
	}
	for t_name: String in tier_keys:
		if not InputMap.has_action(t_name):
			InputMap.add_action(t_name)
			var tk := InputEventKey.new()
			tk.physical_keycode = tier_keys[t_name]
			InputMap.action_add_event(t_name, tk)


func spawn_echo_sonar(origin: Vector3) -> void:
	if DisplayServer.get_name() == "headless" or not _player or not _ring_mesh:
		return
	var host := _player.get_parent()
	if not host:
		return
	var wave := MeshInstance3D.new()
	wave.mesh = _ring_mesh
	wave.top_level = true
	wave.position = origin + Vector3.UP * 0.85
	wave.scale = Vector3(0.4, 0.25, 0.4)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.18, 0.96, 1.0, 0.92)
	wave.material_override = mat
	host.add_child(wave)
	var tw := wave.create_tween()
	tw.set_parallel(true)
	tw.tween_property(wave, "scale", Vector3(26.0, 0.4, 26.0), 0.72).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.72)
	tw.chain().tween_callback(wave.queue_free)


static func make_shader(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m


static func setup_camera(p_owner: Node3D, cam: Camera3D) -> void:
	cam.name = "Camera3D"
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p_owner.add_child(cam)
	cam.make_current()
	cam.global_position = p_owner.global_position + Vector3(0.0, 2.4, 5.5)
	cam.look_at(p_owner.global_position + Vector3.UP * 1.3)


static func setup_collider(
	p_owner: Node3D, col: CollisionShape3D, shape: CapsuleShape3D
) -> CollisionShape3D:
	var out_col: CollisionShape3D = col
	var existing := p_owner.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if existing:
		out_col = existing
		if not (out_col.shape is CapsuleShape3D):
			out_col.shape = shape
	else:
		out_col.name = "CollisionShape3D"
		out_col.shape = shape
		p_owner.add_child(out_col)
	var cap := out_col.shape as CapsuleShape3D
	cap.radius = 0.35
	cap.height = 1.8
	out_col.position.y = 0.9
	return out_col
