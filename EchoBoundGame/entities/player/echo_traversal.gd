class_name EchoTraversal
extends Node
## Echo Layer attunement & Antigravity traversal component for Kai Vance.
## Left Ctrl (hold): Attune to Echo Layer so group "echo" geometry (layer 2) becomes solid.
## V / L2 inside low-G ("antigrav") fields: Zero-G Echo Pulse recoil burst (Space up, C down).

const DRAIN_PER_SEC: float = 12.0
const REGEN_PER_SEC: float = 8.0
const PULSE_COST: float = 25.0

var resonance: float = 100.0
var attuned: bool = false
var field_g: float = 1.0
var _player: CharacterBody3D
var _ready_ok: bool = false
var _pulse_cd: float = 0.0
var _trail_t: float = 0.0
var _glow: float = 0.0
var _prev_state: int = 0
var _prev_clip: String = ""
var _echo_mat: StandardMaterial3D
var _probe := CapsuleShape3D.new()
var _ball := SphereShape3D.new()


func setup(player: CharacterBody3D) -> void:
	_player = player
	_ensure_inputs()
	_echo_mat = StandardMaterial3D.new()
	_echo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_echo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_echo_mat.albedo_color = Color(0.18, 0.96, 0.92, 0.22)
	_echo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_probe.radius = 0.3
	_probe.height = 1.5
	_ball.radius = 0.22
	call_deferred("_style_world_echo_nodes")
	_ready_ok = true


func reset_state() -> void:
	attuned = false
	resonance = 100.0
	field_g = 1.0
	_pulse_cd = 0.0
	_glow = 0.0
	if is_instance_valid(_player):
		_player.collision_mask = 1
		_player.set("grav_scale", 1.0)
		_player.set("air_ctrl", 1.0)
		_player.set("fall_clip", "fall")
		_player.set("echo_attuned", false)
		_player.set("resonance", resonance)
		_player.set("field_g", 1.0)


func refresh_echo_nodes() -> void:
	_style_world_echo_nodes()


func _ensure_inputs() -> void:
	if not InputMap.has_action("pk_echo_layer"):
		InputMap.add_action("pk_echo_layer")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_CTRL
		InputMap.action_add_event("pk_echo_layer", key)
	if not InputMap.has_action("pk_pulse"):
		InputMap.add_action("pk_pulse")
		var pkey := InputEventKey.new()
		pkey.physical_keycode = KEY_V
		InputMap.action_add_event("pk_pulse", pkey)


func _style_world_echo_nodes() -> void:
	var tree := get_tree()
	if not tree:
		return
	for n: Node in tree.get_nodes_in_group(&"echo"):
		if n is CollisionObject3D:
			var co := n as CollisionObject3D
			co.collision_layer = 2
			co.collision_mask = 0
		if n is MeshInstance3D:
			(n as MeshInstance3D).material_override = _echo_mat
		for m: Node in n.find_children("*", "MeshInstance3D", true, false):
			if m is MeshInstance3D:
				(m as MeshInstance3D).material_override = _echo_mat


func _physics_process(delta: float) -> void:
	if not _ready_ok or not is_instance_valid(_player):
		return
	var s: int = int(_player.get("state"))
	var recover_state: int = Player.S.RECOVER
	var want_attune: bool = (
		Input.is_action_pressed("pk_echo_layer") and resonance > 0.0 and s != recover_state
	)
	if want_attune and not attuned:
		attuned = true
		_player.collision_mask = 3
		if s == Player.S.GROUND and float(_player.get("timer")) <= 0.0:
			var flat_len: float = Vector2(_player.velocity.x, _player.velocity.z).length()
			if flat_len < 1.0 and _player.anim and _player.anim.has_animation("echo_attune"):
				_player.call("_play", "echo_attune", 0.05)
				_player.set("timer", 0.5)
		var sm := get_node_or_null("/root/SoundManager")
		if sm and sm.has_method("play_sfx"):
			sm.call("play_sfx", "echo", -8.0)
	elif attuned and not want_attune and not _is_embedded():
		attuned = false
		_player.collision_mask = 1

	if attuned:
		resonance = maxf(0.0, resonance - DRAIN_PER_SEC * delta)
	elif s == Player.S.GROUND and not Input.is_action_pressed("pk_echo_layer"):
		resonance = minf(100.0, resonance + REGEN_PER_SEC * delta)

	# Refill Resonance on crisp parkour transitions
	var cur_clip: String = str(_player.get("current"))
	if _prev_state == Player.S.VAULT and s != Player.S.VAULT:
		_gain(12.0)
	if _prev_state == Player.S.MANTLE and s != Player.S.MANTLE:
		_gain(14.0)
	if s == Player.S.WALL and _prev_state != Player.S.WALL:
		_gain(6.0)
	if cur_clip != _prev_clip and (
		cur_clip.begins_with("wall_leap") or cur_clip.begins_with("skid_turn")
	):
		_gain(9.0)
	_prev_state = s
	_prev_clip = cur_clip

	# Detect Antigravity field zones (Area3D in group "antigrav")
	var g: float = 1.0
	var world := _player.get_world_3d()
	if world:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = _ball
		q.transform = Transform3D(Basis.IDENTITY, _player.global_position + Vector3.UP * 0.9)
		q.collide_with_areas = true
		q.collide_with_bodies = false
		for hit: Dictionary in world.direct_space_state.intersect_shape(q, 4):
			var area: Object = hit.get("collider")
			if area is Node and (area as Node).is_in_group(&"antigrav"):
				g = minf(g, float((area as Node).get_meta("g", 0.25)))

	field_g = move_toward(field_g, g, 4.0 * delta)
	_player.set("grav_scale", field_g)
	_player.set("air_ctrl", clampf(field_g, 0.35, 1.0))
	_player.set("fall_clip", "zerog_drift" if field_g < 0.6 else "fall")
	_player.set("echo_attuned", attuned)
	_player.set("resonance", resonance)
	_player.set("field_g", field_g)

	_pulse_cd = maxf(0.0, _pulse_cd - delta)
	var pulse_pressed: bool = Input.is_action_just_pressed("pk_pulse")
	if pulse_pressed and field_g < 0.6 and s == Player.S.AIR:
		if resonance >= PULSE_COST and _pulse_cd <= 0.0:
			_fire_zerog_pulse()

	_trail_t -= delta
	if attuned and _trail_t <= 0.0 and _player.velocity.length() > 3.2:
		_trail_t = 0.09
		var vfx: Node = _player.get("_vfx")
		if vfx and vfx.has_method("spawn_echo"):
			vfx.call("spawn_echo", _player.get("smooth"))

	_glow = move_toward(_glow, 1.0 if attuned else 0.0, 5.0 * delta)
	if _echo_mat:
		_echo_mat.albedo_color.a = move_toward(
			_echo_mat.albedo_color.a, 0.84 if attuned else 0.22, 4.0 * delta
		)
	var out_mat := _player.get("outline_mat") as ShaderMaterial
	if out_mat:
		var base_col := Vector3(0.015, 0.012, 0.028)
		var echo_col := Vector3(0.20, 1.0, 0.92)
		out_mat.set_shader_parameter("col", base_col.lerp(echo_col, _glow))
		out_mat.set_shader_parameter("w_bias", 0.008 * _glow)


func _gain(amount: float) -> void:
	resonance = minf(100.0, resonance + amount)


func _is_embedded() -> bool:
	var world := _player.get_world_3d()
	if not world:
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis.IDENTITY, _player.global_position + Vector3.UP * 0.9)
	q.collision_mask = 2
	q.exclude = [_player.get_rid()]
	return not world.direct_space_state.intersect_shape(q, 1).is_empty()


func _fire_zerog_pulse() -> void:
	var i := Input.get_vector("pk_left", "pk_right", "pk_fwd", "pk_back")
	var yaw: float = float(_player.get("yaw"))
	var dir := Vector3(i.x, 0.0, i.y).rotated(Vector3.UP, yaw)
	if dir.length() < 0.1:
		dir = _player.get("facing") as Vector3
	dir = dir.normalized()
	if Input.is_action_pressed("pk_jump"):
		dir = (dir * 0.5 + Vector3.UP * 0.9).normalized()
	elif Input.is_action_pressed("pk_slide"):
		dir = (dir * 0.5 + Vector3.DOWN * 0.9).normalized()
	_player.velocity = (_player.velocity + dir * 7.5).limit_length(14.5)
	if Vector2(dir.x, dir.z).length() > 0.2:
		_player.set("facing", Vector3(dir.x, 0.0, dir.z).normalized())
	resonance = maxf(0.0, resonance - PULSE_COST)
	_pulse_cd = 0.55
	_player.set("shake", 0.35)
	var pulse_clip: String = _pulse_clip(dir)
	if _player.anim and _player.anim.has_animation(pulse_clip):
		_player.call("_play", pulse_clip, 0.05)
	var sm := get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("play_sfx"):
		sm.call("play_sfx", "echo", -3.0)
	_player.call("_register_combo", "ZERO-G PULSE")
	if DisplayServer.get_name() != "headless" and _player.get_parent():
		_spawn_pulse_ring(dir)


func _pulse_clip(dir: Vector3) -> String:
	var facing: Vector3 = _player.get("facing") as Vector3
	var side: float = dir.dot(facing.cross(Vector3.UP))
	if dir.y > 0.6:
		return "zerog_pulse_up"
	if dir.y < -0.6:
		return "zerog_pulse_down"
	if dir.dot(facing) < -0.5:
		return "zerog_pulse_back"
	if side > 0.5:
		return "zerog_pulse_right"
	if side < -0.5:
		return "zerog_pulse_left"
	return "zerog_pulse"


func _spawn_pulse_ring(dir: Vector3) -> void:
	var r := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.42
	t.outer_radius = 0.54
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.28, 1.0, 0.92, 0.85)
	t.material = m
	r.mesh = t
	_player.get_parent().add_child(r)
	r.global_position = _player.global_position + Vector3.UP
	var up_ref: Vector3 = Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
	r.look_at(r.global_position + dir, up_ref)
	r.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var tw := r.create_tween()
	tw.set_parallel(true)
	tw.tween_property(r, "scale", Vector3.ONE * 3.8, 0.35)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(r.queue_free)
