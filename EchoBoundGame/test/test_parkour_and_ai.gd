# gdlint: disable=max-file-lines
extends SceneTree

## Comprehensive verification test for ECHOBOUND:
## - Shared Runner rig with 39 parkour clips and 33 Flow clips (TOON/OUTLINE shaders, Smoother)
## - Strict parkour_controller mechanics (Vault, WallRun, Slide, LAND_AT, Roll, RMB Cam, Respawn)
## - Levels (MovementTestCourse, VerticalSliceLevel), PlayerHUD, MainMenu, and LimboAI NPCs

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	_test_addon_and_shader_resources()
	await _test_runner_rig_and_animations()
	await _test_parkour_physics_and_probes()
	await _test_npc_limboai()
	await _test_level_and_perf_optimizations()

	if _failures.is_empty():
		print("TEST_SUMMARY: ALL PASSED")
		quit(0)
	else:
		for f: String in _failures:
			push_error("TEST_FAIL: " + f)
		print("TEST_SUMMARY: FAILED (", _failures.size(), ")")
		quit(1)


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)


func _load_player_scene() -> PackedScene:
	return load("res://entities/player/Player.tscn") as PackedScene


func _make_static_box(size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.position = pos
	body.add_child(col)
	return body


func _test_addon_and_shader_resources() -> void:
	_assert(ClassDB.class_exists(&"BTPlayer"), "LimboAI BTPlayer class missing")
	_assert(ClassDB.class_exists(&"BehaviorTree"), "LimboAI BehaviorTree class missing")
	_assert(ClassDB.class_exists(&"BTAction"), "LimboAI BTAction class missing")
	_assert(
		FileAccess.file_exists("res://addons/csg_blockout/plugin.cfg"),
		"CSG_Blockout plugin.cfg missing"
	)
	_assert(
		load("res://addons/csg_blockout/csg_blockout.gd") != null,
		"CSG_Blockout failed to compile"
	)
	_assert(load("res://addons/OSIK/OS_IK.gd") != null, "OSIK failed to compile")
	_assert(
		load("res://addons/character-controller/core/character_controller_3d.gd") != null,
		"ExpressoBits character-controller failed to compile"
	)
	_assert(
		ResourceLoader.exists("res://entities/player/parkour_moves.glb"),
		"Uploaded parkour_moves.glb missing"
	)
	_assert(
		ResourceLoader.exists("res://entities/player/flow_moves.glb"),
		"Flow movement GLB missing"
	)

	for shader_path: String in [
		"res://shaders/cel_shaded.gdshader",
		"res://shaders/cel_outline.gdshader",
		"res://shaders/cel_water.gdshader",
	]:
		var sh: Shader = load(shader_path) as Shader
		_assert(sh != null and not sh.code.is_empty(), "Shader missing/empty: " + shader_path)
	for mat_path: String in [
		"res://materials/cel_outline_pass.tres",
		"res://materials/cel_architecture.tres",
		"res://materials/cel_prop_outlined.tres",
		"res://materials/cel_parkour_surface.tres",
		"res://materials/cel_character_vertex.tres",
		"res://materials/cel_water.tres",
	]:
		var mat: ShaderMaterial = load(mat_path) as ShaderMaterial
		_assert(mat != null and mat.shader != null, "Phase A material invalid: " + mat_path)


func _test_runner_rig_and_animations() -> void:
	var player_scene: PackedScene = _load_player_scene()
	_assert(player_scene != null, "Failed to load Player.tscn")
	if not player_scene:
		return

	var host := Node3D.new()
	root.add_child(host)
	host.add_child(_make_static_box(Vector3(30.0, 1.0, 30.0), Vector3(0.0, -0.5, 0.0)))

	var player: Player = player_scene.instantiate() as Player
	_assert(player != null, "Player instantiation failed")
	_assert(
		not player.realistic_traversal,
		"Player should default to full traversal with double jump, air dash, and flips"
	)
	host.add_child(player)

	await physics_frame
	await physics_frame

	_assert(player.model != null, "Runner model missing on Player")
	_assert(player.anim != null, "parkour_moves AnimationPlayer missing")
	_assert(player.skel != null and player.skel.get_bone_count() == 41, "KaiArmature invalid")
	_assert(
		player.smooth != null and player.smooth.active,
		"Smoother inertialization SkeletonModifier3D missing or inactive"
	)
	var runner_mesh := player.find_child("Runner", true, false) as MeshInstance3D
	_assert(
		runner_mesh != null and runner_mesh.material_override is ShaderMaterial,
		"Runner MeshInstance3D missing TOON ShaderMaterial override"
	)

	var expected_anims: Array[String] = [
		"idle", "idle_relaxed", "run", "jump", "antigrav_flip", "corkscrew", "wall_kick",
		"air_dash", "antigrav_float", "vault", "wall_run", "wall_run_left", "wall_climb",
		"slide", "roll_land", "run_back", "strafe_right", "side_flip_right",
		"back_flip", "dash_right", "side_vault_right", "strafe_left",
		"side_flip_left", "dash_left", "side_vault_left", "jump_left",
		"slide_left", "wall_kick_left", "corkscrew_left", "roll_land_left",
		"mantle", "wall_leap_left", "wall_leap_right", "wall_leap_back",
		"emote_wave", "emote_stretch", "emote_look", "emote_box", "emote_dance",
		"sprint", "sprint_start", "skid_stop", "turn_180_left", "turn_180_right",
		"crouch_walk", "crouch_idle", "balance_walk", "ledge_hang",
		"ledge_shimmy_right", "ledge_shimmy_left", "ledge_pullup", "bar_swing",
		"swing_release", "wall_slide", "tic_tac", "tic_tac_left", "cat_leap",
		"front_handspring", "butterfly_twist", "kip_up", "stumble_recover",
		"skid_turn_left", "skid_turn_right", "land_soft", "hard_land", "heavy_land",
		"lie_dazed", "get_up_slow", "hurt_light", "hurt_light_left", "hurt_light_right", "fall",
		"echo_attune", "zerog_drift", "zerog_pulse",
	]
	if player.anim:
		for anim_name: String in expected_anims:
			_assert(player.anim.has_animation(anim_name), "Missing clip: " + anim_name)
		_assert(
			player.anim.get_animation_list().size() >= 93,
			"Expected >= 93 animations across Kai Normal/Moderate/Hyper + Flow/Echo sets"
		)
		for tier_clip: String in ["surge_sprint", "hover", "slam_dive", "slam_land"]:
			_assert(
				player.anim.has_animation("hyper/" + tier_clip),
				"Missing Echo tier animation clip: %s" % tier_clip
			)
		for tier_act: String in ["echo_normal", "echo_moderate", "echo_hyper"]:
			_assert(
				InputMap.has_action(tier_act),
				"Missing Echo tier input action: %s" % tier_act
			)
		player.call("set_echo_tier", 1, false)
		_assert(int(player.get("echo_tier")) == 1, "Failed to switch to Moderate [M] Echo tier")
		player.call("set_echo_tier", 2, false)
		_assert(int(player.get("echo_tier")) == 2, "Failed to switch to Hyper [K] Echo tier")
		player.call("set_echo_tier", 0, false)
		_assert(int(player.get("echo_tier")) == 0, "Failed to switch back to Normal [N] Echo tier")
		for loop_name: String in player.LOOPS:
			if not player.anim.has_animation(loop_name):
				_assert(player.anim.has_animation("hyper/" + loop_name), "Missing loop: " + loop_name)
				continue
			var a: Animation = player.anim.get_animation(loop_name)
			_assert(
				a != null and a.loop_mode == Animation.LOOP_LINEAR,
				"Loop clip missing LOOP_LINEAR: " + loop_name
			)
		for loop_name: String in ["fall", "lie_dazed"]:
			var flow_loop: Animation = player.anim.get_animation(loop_name)
			_assert(
				flow_loop != null and flow_loop.loop_mode == Animation.LOOP_LINEAR,
				"Flow recovery loop missing LOOP_LINEAR: " + loop_name
			)
		var run_clip: Animation = player.anim.get_animation("run")
		var sprint_clip: Animation = player.anim.get_animation("sprint")
		player.anim.play("run", 0.0)
		player.anim.seek(run_clip.length * 0.6, true)
		player.current = "run"
		player._play("sprint")
		_assert(
			player.current == "sprint"
			and absf(player.anim.current_animation_position - sprint_clip.length * 0.6) < 0.02,
			"Run-to-sprint crossfade did not preserve the normalized loop phase"
		)
		for clip_key: String in player.LAND_AT:
			var catch_sec: float = float(player.LAND_AT[clip_key])
			var anim_res: Animation = player.anim.get_animation(clip_key)
			_assert(
				anim_res != null and catch_sec > 0.5 and catch_sec <= anim_res.length + 0.01,
				"LAND_AT out of bounds for clip: " + clip_key
			)

	# Moderate permits double jump and air dash. Ground side flips remain contextual.
	player.set_echo_tier(1, false)
	player.state = Player.S.AIR
	player.coyote_t = 0.0
	player.flips = 0
	player.velocity = Vector3(0.0, 2.0, -7.0)
	player._step_air(0.016, Vector3.FORWARD, Vector3(0.0, 0.0, -7.0), true, Vector3.RIGHT, 0.0, 0)
	_assert(
		player.flips == 1 and player.velocity.y >= player.jump_force - 0.1,
		"Moderate traversal failed to trigger double jump flip"
	)
	# Verify brief/basic wall run cap (not full marathon wall run)
	host.add_child(_make_static_box(Vector3(0.4, 5.0, 12.0), Vector3(-0.7, 2.5, 10.0)))
	await physics_frame
	player.global_position = Vector3(0.0, 1.2, 10.0)
	player.facing = Vector3.FORWARD
	player.wall_cd = 0.0
	player.state = Player.S.AIR
	player.velocity = Vector3(0.0, 0.5, -10.5)
	player._step_air(0.016, Vector3.FORWARD, Vector3(0.0, 0.0, -10.5), false, Vector3.RIGHT, 0.0, 0)
	_assert(
		player.state == Player.S.WALL and player.timer <= 0.65 and player.wall_entry_spd <= 7.0,
		"Wall run should be a brief basic stride (<=0.65s, <=7.0 m/s)"
	)
	# Verify ledge hang -> shimmy -> pull-up
	host.add_child(_make_static_box(Vector3(6.0, 2.3, 3.0), Vector3(0.0, 1.15, -10.0)))
	await physics_frame
	player.global_position = Vector3(0.0, 0.05, -7.8)
	player.facing = Vector3.FORWARD
	player.hang_cd = 0.0
	player.velocity = Vector3(0.0, 1.0, -2.0)
	var hung: bool = player._try_ledge_hang()
	_assert(
		hung and player.state == Player.S.HANG and player.current == "ledge_grab",
		"Jumping near a 2.3m ledge did not catch into ledge_grab"
	)
	if hung:
		player._step_hang(0.35, Vector3.ZERO, false)
		_assert(
			player.current == "ledge_hang",
			"ledge_grab did not settle into ledge_hang after catch"
		)
		player._step_hang(0.016, Vector3.RIGHT, false)
		_assert(
			player.current == "ledge_shimmy_right",
			"Holding right during ledge_hang did not play ledge_shimmy_right"
		)
		player._step_hang(0.016, Vector3.ZERO, true)
		_assert(
			player.state == Player.S.MANTLE and player.current == "ledge_pullup",
			"Pressing jump during ledge_hang did not trigger ledge_pullup mantle"
		)
		player.col.disabled = false
	player.global_position = Vector3(0.0, 5.0, 0.0)
	player.state = Player.S.AIR
	player.can_dash = true
	player.flips = 1
	player.velocity = Vector3(0.0, 2.0, -7.0)
	Input.action_press("pk_air_dash")
	await physics_frame
	await physics_frame
	_assert(player.state == Player.S.DASH, "Moderate traversal failed to trigger air dash")
	Input.action_release("pk_air_dash")
	player.global_position = Vector3.ZERO
	await physics_frame
	player.state = Player.S.GROUND
	player.velocity = Vector3.ZERO
	player._step_ground(0.016, Vector3.ZERO, Vector3.ZERO, false, Vector3.RIGHT, 1, "")
	_assert(
		player.state == Player.S.AIR and player.current == "side_flip_right",
		"Default traversal failed to trigger ground side flip on dodge right"
	)

	# Verify optional realistic profile and heavy impact recovery sequence.
	player.realistic_traversal = true
	player.state = Player.S.AIR
	player.coyote_t = 0.0
	player.climb_cd = 1.0
	player.flips = 0
	player.velocity = Vector3(0.0, 2.5, 0.0)
	player._step_air(0.016, Vector3.ZERO, Vector3.ZERO, true, Vector3.RIGHT, 0.0, 0)
	_assert(
		player.flips == 0 and player.state != Player.S.DASH,
		"Realistic traversal allowed a mid-air double jump or air dash"
	)
	player.state = Player.S.AIR
	player.can_dash = true
	Input.action_press("pk_air_dash")
	player._step_air(0.016, Vector3.ZERO, Vector3.ZERO, false, Vector3.RIGHT, 0.0, 0)
	Input.action_release("pk_air_dash")
	_assert(player.state != Player.S.DASH, "Realistic traversal allowed a mid-air dash input")
	player.slow_t = 0.0
	player._slowmo(0.4, 0.3)
	_assert(player.slow_t == 0.0, "Realistic traversal should not enter slow motion")
	player._health.take_damage(60.0)
	player._land(30.0)
	_assert(
		player.state == Player.S.RECOVER and player.current == "heavy_land",
		"Heavy landing did not lock control and play heavy_land"
	)
	player.timer = 0.0
	player._step_state(0.016, Vector3.ZERO, Vector3.ZERO, true, Vector3.RIGHT, 0.0, 0, "")
	_assert(player.current == "lie_dazed", "Heavy landing did not enter the dazed recovery phase")
	player.timer = 0.0
	player._step_state(0.016, Vector3.ZERO, Vector3.ZERO, true, Vector3.RIGHT, 0.0, 0, "")
	_assert(player.current == "get_up_slow", "Low-health recovery did not use get_up_slow")
	player.timer = 0.0
	player._step_state(0.016, Vector3.ZERO, Vector3.ZERO, true, Vector3.RIGHT, 0.0, 0, "")
	_assert(player.state == Player.S.GROUND, "Heavy landing recovery never returned control")
	player.realistic_traversal = false

	# Verify grounded animations (no floating / no XZ root teleport)
	player.velocity = Vector3.ZERO
	player.global_position = Vector3.ZERO
	player.set_physics_process(false)
	if player.anim and player.skel:
		var l_foot: int = player.skel.find_bone("LeftFoot")
		var r_foot: int = player.skel.find_bone("RightFoot")
		var hips_idx: int = player.skel.find_bone("Hips")
		_assert(
			l_foot != -1 and r_foot != -1 and hips_idx != -1,
			"Runner Hips/LeftFoot/RightFoot bone missing"
		)
		var inv_root: Transform3D = player.global_transform.affine_inverse()
		for anim_name: String in ["idle", "run", "run_back", "strafe_left", "strafe_right"]:
			player.anim.play(anim_name, 0.0)
			player.anim.advance(0.25)
			await process_frame
			var skel_local: Transform3D = inv_root * player.skel.global_transform
			var ly: float = (skel_local * player.skel.get_bone_global_pose(l_foot)).origin.y
			var ry: float = (skel_local * player.skel.get_bone_global_pose(r_foot)).origin.y
			var support_y: float = minf(ly, ry)
			var hips_pos: Vector3 = (
				skel_local * player.skel.get_bone_global_pose(hips_idx)
			).origin
			_assert(
				support_y < 0.35,
				"Animation '%s' floating off ground (foot_y=%.2f)" % [anim_name, support_y]
			)
			_assert(
				Vector2(hips_pos.x, hips_pos.z).length() < 0.05,
				"Animation '%s' has XZ root drift" % anim_name
			)
	player.set_physics_process(true)

	# 1. Free mouse look (captured mode, no button held) & right-drag camera orbit
	var before_yaw: float = player.yaw
	var before_pitch: float = player.pitch
	var prev_mode := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var free_motion := InputEventMouseMotion.new()
	free_motion.relative = Vector2(90.0, -30.0)
	root.push_input(free_motion)
	await process_frame
	_assert(
		absf(player.yaw - before_yaw) > 0.1 and absf(player.pitch - before_pitch) > 0.05,
		"Free mouse motion in captured mode failed to rotate camera yaw/pitch"
	)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var drag_yaw: float = player.yaw
	var drag_motion := InputEventMouseMotion.new()
	drag_motion.relative = Vector2(-60.0, 15.0)
	drag_motion.button_mask = MOUSE_BUTTON_MASK_RIGHT
	root.push_input(drag_motion)
	await process_frame
	Input.mouse_mode = prev_mode
	_assert(absf(player.yaw - drag_yaw) > 0.1, "Right-drag fallback failed to rotate camera yaw")

	for overlay_name: String in [
		"PlayerHUD/HealthBar",
		"PlayerHUD/StaminaBar",
		"PlayerHUD/MovementDebugPanel",
		"PlayerHUD/Reticle",
		"PlayerHUD/BulletTimeVignette",
		"PlayerHUD/DamageVignette",
		"PlayerHUD/FlowComboLabel",
	]:
		var ctrl := player.get_node_or_null(overlay_name) as Control
		_assert(
			ctrl != null and ctrl.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"HUD overlay must use MOUSE_FILTER_IGNORE: " + overlay_name
		)

	var minimap_vp: SubViewport = (
		player.get_node_or_null("PlayerHUD/MinimapContainer/SubViewport") as SubViewport
	)
	_assert(minimap_vp != null, "Minimap SubViewport missing")
	if minimap_vp:
		_assert(minimap_vp.positional_shadow_atlas_size == 0, "Minimap shadow atlas should be 0")
		_assert(minimap_vp.msaa_3d == Viewport.MSAA_DISABLED, "Minimap MSAA should be disabled")

	for action: String in ["flow_sprint", "flow_crouch"]:
		_assert(InputMap.has_action(action), "Missing Flow action: " + action)
	for action: String in [
		"flow_reel", "flow_bar_swing", "flow_tic_tac", "flow_tic_tac_left",
		"flow_cat_leap", "flow_front_handspring", "flow_butterfly_twist",
		"flow_kip_up", "flow_stumble_recover",
	]:
		_assert(
			not InputMap.has_action(action),
			"Flow move should be contextual, not a hotkey: " + action
		)

	player.state = Player.S.GROUND
	player.timer = 0.0
	player.velocity = Vector3.ZERO
	Input.action_press("pk_fwd")
	Input.action_press("flow_sprint")
	await physics_frame
	await physics_frame
	Input.action_release("pk_fwd")
	Input.action_release("flow_sprint")
	_assert(
		player.sprinting and is_equal_approx(player.run_speed, 11.5),
		"Flow sprint input failed"
	)

	player.state = Player.S.GROUND
	player.timer = 0.0
	player.velocity = Vector3.ZERO
	Input.action_press("flow_crouch")
	await physics_frame
	await physics_frame
	Input.action_release("flow_crouch")
	_assert(is_equal_approx(player.shape.height, 1.1), "Flow crouch input failed")
	_assert(player.current == "crouch_idle", "Flow crouch did not select crouch_idle")
	Input.action_press("flow_crouch")
	await physics_frame
	await physics_frame
	Input.action_release("flow_crouch")
	_assert(is_equal_approx(player.shape.height, 1.8), "Flow crouch could not stand back up")

	var flow_extras: Node = player.get_node("FlowExtras")
	var facing_right: Vector3 = player.facing.cross(Vector3.UP).normalized()
	_assert(
		flow_extras.call("select_jump_clip", Vector3(8, 0, 0), player.facing, facing_right)
		== "front_handspring",
		"A fast forward jump did not select front_handspring automatically"
	)
	_assert(
		flow_extras.call("select_jump_clip", Vector3(5, 0, 0), player.facing, facing_right)
		== "cat_leap",
		"A running jump did not select cat_leap automatically"
	)
	_assert(
		flow_extras.call(
			"select_jump_clip", Vector3(8, 0, 0), (player.facing + facing_right).normalized(), facing_right
		) == "butterfly_twist",
		"A fast diagonal jump did not select butterfly_twist automatically"
	)

	_assert(player.get_node_or_null("EchoTraversal") != null, "Player missing EchoTraversal node")
	Input.action_press("pk_echo_layer")
	await physics_frame
	await physics_frame
	_assert(
		bool(player.get("echo_attuned")) and (player.collision_mask & 2) != 0,
		"Holding Left Ctrl (pk_echo_layer) did not attune Kai to Echo layer 2"
	)
	Input.action_release("pk_echo_layer")
	await physics_frame
	await physics_frame
	_assert(
		not bool(player.get("echo_attuned")) and player.collision_mask == 1,
		"Releasing pk_echo_layer outside Echo geometry did not return to real layer 1"
	)

	var auto_bar := _make_static_box(Vector3(3.0, 0.2, 0.2), Vector3.ZERO)
	auto_bar.position = Vector3(0.0, 3.0, 0.0)
	host.add_child(auto_bar)
	player.global_position = Vector3.ZERO
	player.state = Player.S.GROUND
	player.timer = 0.0
	player.velocity = Vector3.ZERO
	Input.action_press("pk_jump")
	await physics_frame
	await physics_frame
	Input.action_release("pk_jump")
	_assert(player.current == "bar_swing", "Jumping under a handhold did not auto-play bar_swing")
	Input.action_press("pk_jump")
	await physics_frame
	await physics_frame
	Input.action_release("pk_jump")
	_assert(player.current == "swing_release", "Jump did not release the bar swing")
	auto_bar.queue_free()

	host.queue_free()
	await physics_frame


func _test_parkour_physics_and_probes() -> void:
	var player_scene: PackedScene = _load_player_scene()
	if not player_scene:
		return

	var host := Node3D.new()
	root.add_child(host)
	var ground_builder_script := load("res://levels/vertical_slice/city_generator.gd") as GDScript
	var ground_builder: Node3D = ground_builder_script.new() as Node3D
	ground_builder.call("_build_ground", host)
	ground_builder.free()
	# Hurdle at z=-1.1 (0.9m high) for _try_vault test
	host.add_child(_make_static_box(Vector3(4.0, 0.9, 0.5), Vector3(0.0, 0.45, -1.1)))
	# Wall at x=-0.7, z=10.0 for _wall test
	host.add_child(_make_static_box(Vector3(0.4, 5.0, 12.0), Vector3(-0.7, 2.5, 10.0)))
	# Low ceiling at x=-8.0, y=1.35 for slide ceiling lock
	host.add_child(_make_static_box(Vector3(4.0, 0.5, 4.0), Vector3(-8.0, 1.6, 0.0)))

	var player: Player = player_scene.instantiate() as Player
	player.realistic_traversal = false
	host.add_child(player)
	await physics_frame
	await physics_frame
	_assert(player.is_on_floor(), "Player did not stand on the generated solid city ground")

	# 1. Locomotion & strafe clip selection
	player.facing = Vector3.FORWARD
	player.strafing = true
	player._loco(Vector3(0.0, 0.0, 6.0))
	_assert(player.current == "run_back", "Strafe lock backward should play run_back")
	player._loco(Vector3(-6.0, 0.0, 0.0))
	_assert(player.current == "strafe_left", "Strafe lock left should play strafe_left")
	player.strafing = false

	# 2. Hurdle vault detection & execution
	player.global_position = Vector3(0.0, 0.0, 0.0)
	player.velocity = Vector3(0.0, 0.0, -8.0)
	player.facing = Vector3.FORWARD
	var vaulted: bool = player._try_vault()
	_assert(vaulted and player.state == Player.S.VAULT, "_try_vault failed on 0.9m hurdle")
	for _i in 45:
		await physics_frame
	_assert(player.global_position.z < -2.0, "Vault arc did not clear 0.9m hurdle")
	_assert(not player.col.disabled, "Collider stayed disabled after vault")

	# 3. Wall-run detection
	player.global_position = Vector3(0.0, 1.2, 10.0)
	player.facing = Vector3.FORWARD
	var wall_n: Vector3 = player._wall()
	_assert(wall_n.x > 0.8, "_wall failed to detect left vertical wall")
	player.state = Player.S.WALL
	player.wall_n = wall_n
	player.timer = 1.0
	player._step_wall(0.016, Vector3.ZERO, false, Vector3.RIGHT, 0)
	_assert(player.current == "wall_slide", "Idle wall contact should play wall_slide")
	player.state = Player.S.WALL
	player.wall_n = wall_n
	player.timer = 1.0
	player._step_wall(0.016, Vector3.ZERO, true, Vector3.RIGHT, 0)
	_assert(
		player.current in ["tic_tac", "tic_tac_left"],
		"Wall jump did not select a Flow tic-tac automatically"
	)

	# 4. Slide ceiling clearance
	player.global_position = Vector3(-8.0, 0.0, 0.0)
	player.state = Player.S.SLIDE
	player.timer = 0.0
	player._height(0.9)
	await physics_frame
	_assert(player.state == Player.S.SLIDE, "Slide should remain active under low 1.35m ceiling")
	player.global_position = Vector3(5.0, 0.0, 0.0)
	await physics_frame
	_assert(player.state == Player.S.GROUND and player.shape.height > 1.7, "Slide did not stand up")

	# 5. LAND_AT catch pose & high-impact roll landing
	player.state = Player.S.AIR
	player.current = "antigrav_flip"
	player._land(6.0)
	_assert(
		player.anim.current_animation_position >= 0.9,
		"LAND_AT did not seek antigrav_flip catch pose"
	)
	player.state = Player.S.AIR
	player._land(14.0)
	_assert(player.state == Player.S.ROLL, "High impact did not enter S.ROLL")
	player.timer = 0.0
	player._step_state(0.016, Vector3.ZERO, Vector3.ZERO, false, Vector3.RIGHT, 0.0, 0, "")
	_assert(
		player.state == Player.S.GROUND and player.current == "kip_up",
		"Roll recovery did not select kip_up automatically"
	)

	# 6. Ledge mantle (2.0m block), vertical climb & wall_leap_back, parallel wall leap, emote
	host.add_child(_make_static_box(Vector3(3.0, 2.0, 3.0), Vector3(16.0, 1.0, -5.0)))
	host.add_child(_make_static_box(Vector3(4.0, 8.0, 1.0), Vector3(-16.0, 4.0, -5.0)))
	player.state = Player.S.GROUND
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(16.0, 0.0, -2.9)
	player.facing = Vector3.FORWARD
	var mantled: bool = player._try_mantle()
	_assert(mantled and player.state == Player.S.MANTLE, "_try_mantle failed on 2.0m ledge")
	for _mi in 48:
		await physics_frame
	_assert(player.global_position.y > 1.85, "Mantle did not climb onto 2.0m ledge")
	_assert(not player.col.disabled, "Collider stayed disabled after mantle")
	player.state = Player.S.GROUND
	player.global_position = Vector3(-16.0, 0.0, -3.8)
	player.facing = Vector3.FORWARD
	var climbed: bool = player._try_climb(Vector3.FORWARD, true)
	_assert(
		not climbed and player.state != Player.S.CLIMB,
		"Vertical wall climb must remain disabled on 8m tall wall"
	)
	player.state = Player.S.CLIMB
	player._step_climb(0.016, Vector3.ZERO, false)
	_assert(
		player.state == Player.S.AIR,
		"_step_climb should cleanly drop to S.AIR while vertical wall climb is removed"
	)
	var fm_unit: Node = player.get_node_or_null("FocusManager")
	_assert(fm_unit != null, "Player missing FocusManager during Phase 1 checks")
	if fm_unit:
		var before_f: float = float(fm_unit.get("current_focus"))
		player._register_combo("VAULT")
		_assert(
			float(fm_unit.get("current_focus")) > before_f,
			"FocusManager failed to reward VAULT"
		)

	player.state = Player.S.GROUND
	player._start_emote(3)
	_assert(
		player.state == Player.S.EMOTE and player.current == "emote_box",
		"Emote 4 should play emote_box"
	)

	# 7. Sprint vs Walk default, no antigrav_float, special-only slow-mo, ControlsSheet
	_assert(not player.BT_WINDOWS.has("jump"), "Frequent jump must NOT trigger slow-mo BT")
	_assert(not player.echo_trails_enabled, "Cyan character echo trails should default OFF")
	_assert(player.BT_WINDOWS.has("corkscrew"), "Special corkscrew must keep slow-mo BT window")
	_assert(player.walk_speed < player.run_speed, "walk_speed should be slower than Shift run_speed")
	var flat_walk := Vector3.ZERO
	player.state = Player.S.GROUND
	player.sprinting = false
	player._step_ground(0.5, Vector3.FORWARD, flat_walk, false, Vector3.RIGHT, 0, "")
	_assert(
		player.velocity.length() <= player.walk_speed + 0.5,
		"Default WASD without Shift should use walk_speed, not sprint"
	)
	_assert(
		InputMap.has_action("sprint") and not InputMap.action_get_events("sprint").is_empty(),
		"Shift sprint binding must remain intact after KaiInputMap.configure()"
	)
	for clip_req: String in [
		"slide_left", "ledge_grab", "grapple_reach", "grapple_catch", "grapple_swing",
		"grapple_release", "grapple_land", "echo_pulse", "transform",
		"zerog_pulse_back", "zerog_pulse_left", "zerog_pulse_right",
		"zerog_pulse_up", "zerog_pulse_down",
	]:
		_assert(player.anim.has_animation(clip_req), "Missing wired Kai clip: " + clip_req)
	var echo_node := player.get_node_or_null("EchoTraversal")
	if echo_node:
		_assert(
			str(echo_node.call("_pulse_clip", Vector3.UP)) == "zerog_pulse_up"
			and str(echo_node.call("_pulse_clip", Vector3.DOWN)) == "zerog_pulse_down",
			"Directional zero-G pulse clips failed to map"
		)
	var powers_node := player.get_node_or_null("KaiPowers")
	if powers_node:
		player.state = Player.S.GROUND
		powers_node.call("trigger_transform_sequence", 1)
		_assert(
			player.state == Player.S.EMOTE and player.current == "transform"
			and int(player.get("echo_tier")) == 1,
			"Transform sequence should switch tier and enter S.EMOTE (not S.MANTLE)"
		)
		player.set_echo_tier(0, false)
		player.state = Player.S.GROUND
		player.timer = 0.0
	player.velocity = Vector3.ZERO
	player._echo_cd = 0.0
	player.trigger_echo_pulse()
	_assert(player.current == "echo_pulse", "Grounded idle echo pulse should play echo_pulse clip")
	player._echo_cd = 0.0
	player.timer = 0.0
	player.state = Player.S.GROUND
	Input.action_press("pk_jump")
	player.state = Player.S.AIR
	player.velocity = Vector3(0.0, -4.0, 0.0)
	player.current = "jump"
	player._step_air(0.016, Vector3.ZERO, Vector3.ZERO, false, Vector3.RIGHT, 0.0, 0)
	Input.action_release("pk_jump")
	_assert(
		player.current != "antigrav_float",
		"Holding Space while falling must NOT trigger disabled antigrav_float"
	)
	player.bt_intensity = 1.0
	player._juice(0.5)
	_assert(
		player.cam.global_position.distance_to(player.global_position + Vector3.UP * 1.1) < 5.0,
		"Bullet-time slow-mo camera should sweep closer toward the Runner front"
	)
	player.bt_intensity = 0.0
	var controls_sheet := player.get_node_or_null("PlayerHUD/ControlsSheet") as PanelContainer
	_assert(controls_sheet != null and not controls_sheet.visible, "ControlsSheet should start hidden")
	if player.get_node_or_null("PlayerHUD"):
		player.get_node("PlayerHUD")._toggle_controls_sheet()
		_assert(controls_sheet.visible, "ControlsSheet toggle failed to open")
		player.get_node("PlayerHUD")._toggle_controls_sheet()

	# 7b. Double-jump while sprinting + holding WASD & Health impact fall damage & Gamepad config
	player.set_echo_tier(1, false)
	player.state = Player.S.AIR
	player.flips = 0
	player.climb_cd = 0.0
	player.coyote_t = 0.0
	player.velocity = Vector3(0.0, 2.5, -player.run_speed)
	player._step_air(0.016, Vector3.FORWARD, Vector3(0.0, 0.0, -9.0), true, Vector3.RIGHT, 0.0, 0)
	_assert(
		player.flips == 1 and player.velocity.y >= player.jump_force - 0.1,
		"Sprint+WASD double jump in mid-air failed to trigger flip!"
	)
	var hp_node: Node = player.get_node_or_null("HealthComponent")
	_assert(hp_node != null, "Player HealthComponent missing")
	if hp_node:
		player.state = Player.S.AIR
		player._land(22.0)
		_assert(
			float(hp_node.current_health) < float(hp_node.max_health),
			"Hard fall landing (>17 m/s) should reduce HealthComponent HP"
		)
	var gp_actions: Array[String] = [
		"pk_jump", "pk_slide", "pk_air_dash", "pk_dodge_l", "pk_dodge_r", "pk_slowmo",
	]
	for gp_act: String in gp_actions:
		var has_gp: bool = false
		for ev: InputEvent in InputMap.action_get_events(gp_act):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				has_gp = true
				break
		_assert(has_gp, "Controller Joypad binding missing on: " + gp_act)

	# 8. Safe fall respawn & time_scale recovery
	Engine.time_scale = 0.6
	player.global_position = Vector3(5.0, -30.0, 5.0)
	await physics_frame
	_assert(player.global_position.y > -5.0, "Player failed to respawn below -25m")
	_assert(is_equal_approx(Engine.time_scale, 1.0), "Respawn failed to reset Engine.time_scale")

	host.queue_free()
	await physics_frame


func _test_npc_limboai() -> void:
	var npc_scene: PackedScene = load("res://entities/npc/NPC.tscn") as PackedScene
	_assert(npc_scene != null, "Failed to load NPC.tscn")
	if not npc_scene:
		return

	var host := Node3D.new()
	root.add_child(host)
	var npc: CityNPC = npc_scene.instantiate() as CityNPC
	_assert(npc != null, "NPC failed to instantiate as CityNPC")
	if npc:
		host.add_child(npc)
		await physics_frame
		await physics_frame
		_assert(npc.get_node_or_null("VisualRig") != null, "NPC articulated VisualRig missing")
		npc.set_behavior_mode("WAVE")
		_assert(npc.behavior_mode == "WAVE", "NPC set_behavior_mode failed")
		_assert(npc.bt_player != null, "NPC BTPlayer missing")
		if npc.bt_player:
			_assert(npc.bt_player.behavior_tree != null, "NPC BehaviorTree missing")
			_assert(npc.bt_player.active, "NPC BTPlayer is not active")

	host.queue_free()
	await physics_frame


func _test_level_and_perf_optimizations() -> void:
	var menu_scene: PackedScene = load("res://ui/MainMenu.tscn") as PackedScene
	_assert(menu_scene != null, "MainMenu.tscn failed to load")
	if menu_scene:
		var menu: Control = menu_scene.instantiate() as Control
		root.add_child(menu)
		await physics_frame
		for b_name: String in [
			"BtnContinue", "BtnNewGame", "BtnLoadGame",
			"BtnSettings", "BtnExtras", "BtnQuit",
		]:
			_assert(
				menu.get_node_or_null("VBoxContainer/" + b_name) != null,
				"MainMenu missing nav button %s" % b_name
			)
		_assert(
			menu.get_node_or_null("LoadGamePanel/Margin/VBox/BtnMovementCourse") != null
			and menu.get_node_or_null("LoadGamePanel/Margin/VBox/BtnPhaseEFacility") != null,
			"MainMenu LoadGamePanel missing chapter buttons"
		)
		_assert(menu.get_node_or_null("Backdrop3D") != null, "MainMenu missing Backdrop3D")
		_assert(menu.get_node_or_null("SettingsPanel") != null, "MainMenu missing SettingsPanel")
		_assert(menu.get_node_or_null("ExtrasPanel") != null, "MainMenu missing ExtrasPanel")
		menu.queue_free()
		await physics_frame

	var cin_scene: PackedScene = (
		load("res://levels/cinematics/OpeningCinematic.tscn") as PackedScene
	)
	_assert(cin_scene != null, "OpeningCinematic.tscn failed to load")
	if cin_scene:
		var cin: Node = cin_scene.instantiate()
		root.add_child(cin)
		await physics_frame
		await process_frame
		_assert(cin.get_node_or_null("KaiCinematicActor") != null, "OpeningCinematic missing Kai")
		_assert(
			cin.get_node_or_null("CinematicOverlay/SubtitlePanel") != null,
			"OpeningCinematic missing SubtitlePanel"
		)
		_assert(
			float(cin.get("_elapsed")) >= 0.0,
			"OpeningCinematic timeline did not initialize"
		)
		cin.queue_free()
		await physics_frame

	var gym_scene: PackedScene = (
		load("res://levels/movement_gym/MovementTestCourse.tscn") as PackedScene
	)
	_assert(gym_scene != null, "MovementTestCourse.tscn failed to load")
	if gym_scene:
		var gym: Node = gym_scene.instantiate()
		root.add_child(gym)
		await physics_frame
		var gym_player: Player = gym.get_node_or_null("Player") as Player
		_assert(gym_player != null, "MovementTestCourse missing Player")
		if gym_player:
			_assert(
				gym_player.get_node_or_null("PlayerHUD/MovementDebugPanel") != null,
				"PlayerHUD missing MovementDebugPanel"
			)
			_assert(
				gym_player.smooth != null and gym_player.smooth.active,
				"Runner Skeleton3D missing active Smoother layer"
			)
			var gm: Node = gym_player.get_node_or_null("/root/GameManager")
			_assert(
				gm == null or gm.get("debug_movement_overlay") == false,
				"Debug overlay should default OFF until F3"
			)
		var designated_count: int = gym.get_tree().get_nodes_in_group(&"wall_run_surface").size()
		_assert(designated_count >= 2, "MovementTestCourse missing designated wall_run_surface walls")
		_assert(
			gym.get_node_or_null("Station7_ClimbAndWallLeapBack/ClimbTowerWall") != null,
			"MovementTestCourse missing Station7 ClimbTowerWall"
		)
		_assert(
			gym.get_node_or_null("Station8_SkyDropAndBulletTime/SkyDropDeck") != null,
			"MovementTestCourse missing Station8 SkyDropDeck"
		)
		_assert(
			gym.get_node_or_null("Station9_EchoAndFlow/EchoLayerBridge") != null
			and gym.get_node_or_null("Station9_EchoAndFlow/AntigravField") != null
			and gym.get_node_or_null("Station9_EchoAndFlow/BalanceBeam") != null,
			"MovementTestCourse missing Station9 Echo/Antigrav/Balance fixtures"
		)
		gym.queue_free()
		await physics_frame

	var level_scene: PackedScene = (
		load("res://levels/vertical_slice/VerticalSliceLevel.tscn") as PackedScene
	)
	_assert(level_scene != null, "VerticalSliceLevel.tscn failed to load")
	if not level_scene:
		return

	var level: Node = level_scene.instantiate()
	root.add_child(level)
	for _frame in 4:
		await physics_frame
	var city: Node = level.get_node_or_null("CityGenerator")
	var level_player: Player = level.get_node_or_null("Player") as Player
	_assert(level_player != null, "VerticalSliceLevel missing Player")
	_assert(city != null, "VerticalSliceLevel missing CityGenerator")
	if level_player:
		var spawn_position: Vector3 = level_player.global_position
		_assert(
			level_player.is_on_floor(),
			"Vertical slice spawn is not supported by a solid rooftop surface"
		)
		level_player.global_position = Vector3(2.0, 1.0, 2.0)
		level_player.velocity = Vector3.ZERO
		level_player.state = Player.S.AIR
		for _road_frame in 48:
			await physics_frame
		_assert(level_player.is_on_floor(), "Player fell through the generated city road")

		level_player.global_position = Vector3(-4.0, 5.8, -34.0)
		level_player.velocity = Vector3.ZERO
		level_player.state = Player.S.AIR
		for _roof_frame in 48:
			await physics_frame
		_assert(
			level_player.is_on_floor() and level_player.global_position.y > 4.0,
			"Player fell through the Safehouse roof collision"
		)

		level_player.global_position = Vector3(0.0, -26.0, 0.0)
		await physics_frame
		for _respawn_frame in 4:
			await physics_frame
		_assert(
			level_player.is_on_floor()
			and level_player.global_position.distance_to(spawn_position) < 0.3,
			"Player respawn did not return to a stable rooftop spawn"
		)
	if city:
		var city_bodies: Array[Node] = city.find_children("*", "StaticBody3D", true, false)
		_assert(not city_bodies.is_empty(), "CityGenerator has no solid environment bodies")
		for body_node: Node in city_bodies:
			var body: StaticBody3D = body_node as StaticBody3D
			var has_active_shape: bool = false
			for shape_node: Node in body.find_children("*", "CollisionShape3D", true, false):
				var shape: CollisionShape3D = shape_node as CollisionShape3D
				if shape.shape != null and not shape.disabled:
					has_active_shape = true
			var collision_summary := (
				"City surface is not player-solid and climbable: "
				+ "%s [layer=%d group=%s active_shape=%s]"
				% [
					body.get_path(),
					body.collision_layer,
					body.is_in_group(&"climbable_surface"),
					has_active_shape
				]
			)
			var is_echo_layer: bool = (
				body.is_in_group(&"echo") and (body.collision_layer & 2) != 0
			)
			var is_real_solid: bool = (
				(body.collision_layer & 1) != 0 and body.is_in_group(&"climbable_surface")
			)
			_assert(
				(is_real_solid or is_echo_layer) and has_active_shape,
				collision_summary
			)
		_assert(_count_csg_nodes(city) == 0, "CityGenerator should not spawn runtime CSGShape3D nodes")
		_assert(
			city.get_node_or_null("ParkourElements/FlowBalanceBeam") == null
			and city.get_node_or_null("ParkourElements/FlowSwingBar") == null,
			"City added a separate Flow fixture instead of using existing geometry"
		)
		_assert(city.get_node_or_null("Ocean") != null, "CityGenerator missing Ocean")
		_assert(
			city.get_node_or_null("ParkourElements/RooftopClimbTower") != null,
			"CityGenerator missing RooftopClimbTower"
		)
		_assert(
			city.get_node_or_null("CityFurniture/StreetLamp_0") != null,
			"CityGenerator missing CityFurniture StreetLamps"
		)
		_assert(
			city.get_node_or_null("CityBoundaries/NorthWall") != null,
			"Phase B CityBoundaries perimeter walls missing"
		)
		_assert(
			city.get_node_or_null("CityBoundaries/MaglevTrain") != null,
			"Phase B MaglevTrain transit corridor missing"
		)
		_assert(
			city.get_tree().get_nodes_in_group(&"city_poi").size() >= 8,
			"CityGenerator missing city_poi landmarks for NPCs"
		)
		_assert(
			city.get_node_or_null("CityBoundaries/BayIsland1") != null,
			"Environment missing BayIsland1 coastal landmark"
		)
		var north_gate := city.get_node_or_null("CityBoundaries/SectorGate_North_Top") as Node3D
		_assert(
			north_gate != null and north_gate.position.z < -42.0,
			"SectorGate_North must sit north of Kai's Den roof so its beam never clips the loft"
		)
		for dist_path: String in [
			"HeliosOuterDistricts/ResidentialHeights/ResBalanceBeam",
			"HeliosOuterDistricts/ResidentialHeights/ResAccessRamp",
			"HeliosOuterDistricts/ResidentialHeights/ResPenthouse_0",
			"HeliosOuterDistricts/ResidentialHeights/ResAwning_0",
			"HeliosOuterDistricts/CorporateTowers/CorpAntigravAtrium",
			"HeliosOuterDistricts/CorporateTowers/CorpEchoSkyway",
			"HeliosOuterDistricts/CorporateTowers/CorpSetback_0",
			"HeliosOuterDistricts/IndustrialHarbor/HarborCraneBeam",
			"HeliosOuterDistricts/IndustrialHarbor/HarborEchoBridge",
			"HeliosOuterDistricts/IndustrialHarbor/HarborBarge",
			"HeliosOuterDistricts/DistrictConnections/WestEchoBridge",
			"HeliosTrafficAndHazards/AerialShuttle_0",
			"HeliosTrafficAndHazards/DeliveryDrone_0",
			"HeliosTrafficAndHazards/SecurityScanner_0",
			"HarborForemanNPC",
			"ResidentialScoutNPC",
		]:
			_assert(
				city.get_node_or_null(dist_path) != null,
				"Expanded Helios district missing %s" % dist_path
			)
		var gm_node: Node = city.get_node_or_null("/root/GameManager")
		if gm_node:
			_assert(
				gm_node.has_method("get_courier_rank") and gm_node.has_method("get_slot_summary"),
				"GameManager missing multi-slot save or courier rank APIs"
			)
		var safehouse: Node = city.get_node_or_null("Buildings/Safehouse")
		_assert(safehouse != null, "CityGenerator missing interactive Kai's Den Safehouse")
		if safehouse:
			var stations: Array = safehouse.get("_stations") as Array
			_assert(stations.size() == 4, "Kai's Den must expose 4 interactive stations")
		if level_player:
			var street_car: Node3D = city.get_node_or_null("CruiserX_0") as Node3D
			var health: Node = level_player.get_node_or_null("HealthComponent")
			_assert(street_car != null, "City traffic CruiserX_0 missing")
			if street_car and health:
				var health_before: float = float(health.get("current_health"))
				level_player.global_position = Vector3(2.0, 0.06, 2.0)
				level_player.state = Player.S.GROUND
				level_player.velocity = Vector3.ZERO
				street_car.global_position = level_player.global_position + Vector3.UP * 0.7
				for _impact_frame in 8:
					await physics_frame
				_assert(
					bool(street_car.get_meta("traffic_stopped", false)),
					"Traffic vehicle did not stop after hitting the player"
				)
				_assert(
					float(health.get("current_health")) < health_before
					and level_player.current in ["hurt_light", "hurt_light_left", "hurt_light_right"],
					"Vehicle impact did not damage the player and play a directional hurt clip"
				)
			if safehouse:
				_assert(
					absf(safehouse.global_position.y) <= 0.1,
					"Kai's Den Safehouse must sit on main Helios ground (y=0)"
				)
				level_player.global_position = safehouse.global_position + Vector3(-4.75, 0.05, 0.0)
				level_player.facing = Vector3.RIGHT
				level_player.state = Player.S.GROUND
				var climbed_wall: bool = level_player._try_climb(Vector3.RIGHT, true)
				_assert(
					not climbed_wall and level_player.state != Player.S.CLIMB,
					"Vertical wall climb must remain disabled"
				)
				var fm: Node = level_player.get_node_or_null("FocusManager")
				_assert(fm != null, "Player missing FocusManager component")
				if fm:
					var f_before: float = float(fm.get("current_focus"))
					level_player._register_combo("VAULT")
					_assert(
						float(fm.get("current_focus")) > f_before,
						"FocusManager did not gain Focus on VAULT combo"
					)
		var phase_c: Node = city.get_node_or_null("PhaseCRooftopCourse")
		_assert(phase_c != null, "CityGenerator missing PhaseCRooftopCourse")
		if phase_c:
			_assert(
				phase_c.get_node_or_null("Block4ClimbWall") != null
				and phase_c.get_node_or_null("SkyWallPanelL") != null
				and phase_c.get_node_or_null("MonorailPlatform") != null,
				"PhaseCRooftopCourse missing core rooftop traversal geometry"
			)
			for bi in range(6):
				_assert(
					phase_c.get_node_or_null("FlowBeacon_%d" % bi) != null,
					"PhaseCRooftopCourse missing FlowBeacon_%d" % bi
				)
		var cycle: Node = city.get_node_or_null("DayNightCycle")
		_assert(cycle != null, "CityGenerator missing DayNightCycle")
		if cycle:
			_assert(
				float(cycle.get("cycle_seconds")) >= 600.0,
				"DayNightCycle duration too fast; expected >= 600s"
			)
			_assert(
				cycle.get_node_or_null("SkyClouds/Cloud_0") != null,
				"DayNightCycle missing stylized SkyClouds"
			)
			cycle.advance_hours(4.0)
			_assert(
				float(cycle.get("night_factor")) > 0.7 and cycle.get_phase_name() == "NIGHT",
				"DayNightCycle failed to transition to NIGHT phase"
			)
			if safehouse:
				var pre_h: float = float(cycle.get("time_hours"))
				safehouse.call("_trigger_station", "bunk")
				var delta_h: float = fmod(float(cycle.get("time_hours")) - pre_h + 24.0, 24.0)
				_assert(
					absf(delta_h - 6.0) < 0.25,
					"Kai's Den bunk interaction failed to shift time +6h"
				)
	if level_player:
		var hud: Node = level_player.get_node_or_null("PlayerHUD")
		_assert(hud != null, "VerticalSliceLevel Player missing PlayerHUD")
		if hud:
			for hname: String in [
				"VitalCard", "BeaconPill", "InteractPrompt",
				"LoreCard", "AlertBanner", "ReloadOverlay",
			]:
				var ctrl := hud.get_node_or_null(hname) as Control
				_assert(ctrl != null, "PlayerHUD missing custom panel %s" % hname)
				if ctrl:
					_assert(
						ctrl.mouse_filter == Control.MOUSE_FILTER_IGNORE,
						"PlayerHUD panel %s must ignore mouse input" % hname
					)
		# Verify camera obstruction ray/sphere cast pulls inward before clipping wall
		_assert(level_player.cam.near <= 0.1, "Camera near clip plane too large")
		level_player.global_position = Vector3(15.2, 1.5, -2.0)
		await physics_frame
		var trace_t: float = level_player._trace_camera(
			Vector3(15.0, 2.0, -2.0), Vector3(5.0, 0.0, 0.0)
		)
		_assert(trace_t < 0.35, "Camera sphere/ray cast failed to stop on Building F facade")

		# Verify strict city boundary containment & Maglev train hazard + sculpted NPCs
		var sim: Node = city.get_node_or_null("HeliosCitySim")
		_assert(sim != null, "VerticalSliceLevel missing HeliosCitySim")
		level_player.global_position = Vector3(240.0, 1.0, 0.0)
		await physics_frame
		_assert(
			level_player.global_position.x <= 179.0,
			"Player escaped Helios eastern perimeter containment"
		)
		var walkers := level.get_tree().get_nodes_in_group("walkers")
		_assert(not walkers.is_empty(), "Helios city has no CitizenNPC walkers")
		if not walkers.is_empty():
			var w0 := walkers[0] as Node
			_assert(
				w0.find_child("Skeleton3D", true, false) != null
				and w0.find_child("AnimationPlayer", true, false) != null,
				"Walker NPC is still unrigged instead of sculpted npc_citizen.glb"
			)

	level.queue_free()
	await physics_frame
	var efg := load("res://test/test_phases_efg.gd")
	await efg.run_all(self, root)


func _count_csg_nodes(node: Node) -> int:
	var total: int = 1 if node is CSGShape3D else 0
	for child in node.get_children():
		total += _count_csg_nodes(child)
	return total
