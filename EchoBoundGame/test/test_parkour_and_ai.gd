extends SceneTree

## Comprehensive verification test for ECHOBOUND:
## - Cel shaders & water shader loading/compilation
## - Baked AnimationLibrary & instant Player spawn
## - 3D physics parkour probes (Vault, WallRun, VerticalWallRun, CeilingCast, Wall-regrab cooldown, Respawn)
## - Optimized CityGenerator (zero runtime CSGBox3D lag) & Minimap SubViewport optimization
## - LimboAI NPC BehaviorTree & OSIK foot modifiers

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	_test_addon_and_shader_resources()
	await _test_player_rig_and_states()
	await _test_locomotion_accel_jump_air()
	await _test_slide_vault_ledge()
	await _test_parkour_geometry_probes()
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
	_assert(FileAccess.file_exists("res://addons/csg_blockout/plugin.cfg"), "CSG_Blockout plugin.cfg missing")
	_assert(load("res://addons/csg_blockout/csg_blockout.gd") != null, "CSG_Blockout failed to compile")
	_assert(load("res://addons/OSIK/OS_IK.gd") != null, "OSIK failed to compile")
	_assert(load("res://addons/character-controller/core/character_controller_3d.gd") != null, "ExpressoBits character-controller failed to compile")
	_assert(ResourceLoader.exists("res://entities/player/kai_animations.res"), "Baked kai_animations.res missing")

	for shader_path: String in [
		"res://shaders/cel_shaded.gdshader",
		"res://shaders/cel_outline.gdshader",
		"res://shaders/cel_water.gdshader",
	]:
		var sh: Shader = load(shader_path) as Shader
		_assert(sh != null and not sh.code.is_empty(), "Shader missing/empty: " + shader_path)


func _test_player_rig_and_states() -> void:
	var player_scene: PackedScene = load("res://entities/player/Player.tscn") as PackedScene
	_assert(player_scene != null, "Failed to load Player.tscn")
	if not player_scene:
		return

	var host := Node3D.new()
	root.add_child(host)
	host.add_child(_make_static_box(Vector3(30.0, 1.0, 30.0), Vector3(0.0, -0.5, 0.0)))

	var player: Player = player_scene.instantiate() as Player
	_assert(player != null, "Player instantiation failed")
	host.add_child(player)

	await physics_frame
	await physics_frame

	_assert(player.anim_player != null, "Kai AnimationPlayer missing")
	_assert(
		player.anim_tree != null and player.anim_tree.active,
		"Kai speed-matched AnimationTree missing or inactive"
	)
	if player.anim_player:
		var expected_anims: Array[String] = [
			"idle",
			"walk",
			"run",
			"sprint",
			"crouch_idle",
			"crouch_walk",
			"jump",
			"fall",
			"land",
			"land_roll",
			"slide",
			"vault",
			"wall_run",
			"wall_run_left",
			"wall_run_right",
			"wall_climb",
			"ledge_hang",
			"ledge_shimmy_l",
			"ledge_shimmy_r",
			"ledge_climb",
		]
		for anim_name: String in expected_anims:
			_assert(
				player.anim_player.has_animation(anim_name),
				"Missing Kai animation: " + anim_name
			)

	_assert(
		not player.enable_foot_ik
		and player._left_foot_ik == null
		and player._right_foot_ik == null,
		"OSIK foot IK must stay disabled on Mixamo skeleton"
	)

	var sm: StateMachine = player.state_machine
	_assert(sm != null, "StateMachine missing")
	if sm:
		for s_name: String in [
			"Idle", "Walk", "Sprint", "Crouch", "Jump",
			"Fall", "Slide", "WallRun", "VerticalWallRun", "Vault", "LedgeGrab",
		]:
			_assert(sm.states.has(s_name.to_lower()), "Missing Player state: " + s_name)

		sm.change_state("Walk")
		_assert(sm.is_in_state("Walk"), "Failed transition to Walk")
		sm.change_state("Sprint")
		_assert(sm.is_in_state("Sprint"), "Failed transition to Sprint")
		sm.change_state("Crouch")
		_assert(sm.is_in_state("Crouch"), "Failed transition to Crouch")
		sm.change_state("Slide")
		_assert(sm.is_in_state("Slide"), "Failed transition to Slide")
		sm.change_state("Jump")
		_assert(sm.is_in_state("Jump"), "Failed transition to Jump")
		_assert(player.velocity.y > 0.0, "Jump failed to apply upward velocity")
		sm.change_state("Idle")

	_assert(player.ability_manager != null, "AbilityManager missing")
	if player.ability_manager:
		var before_y: float = player.velocity.y
		player.ability_manager.apply_impulse_to_player(Vector3(0.0, 2.5, 0.0))
		_assert(player.velocity.y > before_y, "AbilityManager impulse failed")

	# Verify grounded animations (no floating / no XZ root teleport) & unblocked HUD camera input
	player.velocity = Vector3.ZERO
	player.global_position = Vector3.ZERO
	if sm:
		sm.change_state("Idle")
	await physics_frame
	if player.anim_player and player._skeleton:
		if player.anim_tree:
			player.anim_tree.active = false
		player.set_physics_process(false)
		if sm:
			sm.set_physics_process(false)
		var toe_idx: int = player._skeleton.find_bone("LeftToeBase")
		if toe_idx == -1:
			toe_idx = player._skeleton.find_bone("mixamorig_LeftToeBase")
		var hips_idx: int = player._skeleton.find_bone("Hips")
		if hips_idx == -1:
			hips_idx = player._skeleton.find_bone("mixamorig_Hips")
		_assert(toe_idx != -1 and hips_idx != -1, "Kai Hips or LeftToeBase bone missing")
		var inv_root: Transform3D = player.global_transform.affine_inverse()
		for anim_name: String in ["idle", "walk", "run", "sprint", "crouch_idle"]:
			player.anim_player.play(anim_name, 0.0)
			player.anim_player.advance(0.25)
			await process_frame
			var skel_local: Transform3D = inv_root * player._skeleton.global_transform
			var toe_pos: Vector3 = (
				skel_local * player._skeleton.get_bone_global_pose(toe_idx)
			).origin
			var hips_pos: Vector3 = (
				skel_local * player._skeleton.get_bone_global_pose(hips_idx)
			).origin
			_assert(
				toe_pos.y < 0.35,
				"Animation '%s' floating off ground (toe_y=%.2f)" % [anim_name, toe_pos.y]
			)
			_assert(
				Vector2(hips_pos.x, hips_pos.z).length() < 0.05,
				"Animation '%s' has unstripped XZ root drift" % anim_name
			)
		for cyclic_name: String in ["idle", "walk", "run", "sprint", "wall_run", "wall_run_left", "wall_run_right"]:
			var anim_res: Animation = player.anim_player.get_animation(cyclic_name)
			var worst_seam: float = 0.0
			for tr_i in anim_res.get_track_count():
				if anim_res.track_get_type(tr_i) == Animation.TYPE_ROTATION_3D:
					var kc: int = anim_res.track_get_key_count(tr_i)
					if kc >= 2:
						var q0: Quaternion = anim_res.track_get_key_value(tr_i, 0)
						var qn: Quaternion = anim_res.track_get_key_value(tr_i, kc - 1)
						worst_seam = maxf(worst_seam, rad_to_deg(q0.angle_to(qn)))
			_assert(
				worst_seam < 1.5,
				"Cyclic clip '%s' has loop-seam snap %.2f deg" % [cyclic_name, worst_seam]
			)
		player.set_physics_process(true)
		if sm:
			sm.set_physics_process(true)
		if player.anim_tree:
			player.anim_tree.active = true
			player.play_locomotion(8.2, 0.5)
			var blend_pos: float = float(
				player.anim_tree.get("parameters/Locomotion/blend_position")
			)
			var loco_scale: float = float(player.anim_tree.get("parameters/LocoScale/scale"))
			_assert(
				blend_pos > 7.5 and loco_scale > 1.05,
				"AnimationTree sprint speed match did not scale cleanly"
			)
			player.play_locomotion(0.0, 1.0)

	var before_yaw: float = player.camera_pivot.rotation_degrees.y
	var drag_motion := InputEventMouseMotion.new()
	drag_motion.relative = Vector2(80.0, -25.0)
	drag_motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	player._input(drag_motion)
	_assert(
		absf(player.camera_pivot.rotation_degrees.y - before_yaw) > 2.0,
		"Mouse motion failed to rotate CameraPivot"
	)

	for overlay_name: String in [
		"PlayerHUD/HealthBar",
		"PlayerHUD/StaminaBar",
		"PlayerHUD/MovementDebugPanel",
		"PlayerHUD/Reticle"
	]:
		var ctrl := player.get_node_or_null(overlay_name) as Control
		_assert(
			ctrl != null and ctrl.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"HUD overlay must use MOUSE_FILTER_IGNORE: " + overlay_name
		)

	# Verify optimized Minimap SubViewport settings
	var minimap_vp: SubViewport = player.get_node_or_null("PlayerHUD/MinimapContainer/SubViewport") as SubViewport
	_assert(minimap_vp != null, "Minimap SubViewport missing")
	if minimap_vp:
		_assert(minimap_vp.positional_shadow_atlas_size == 0, "Minimap shadow atlas should be 0")
		_assert(minimap_vp.msaa_3d == Viewport.MSAA_DISABLED, "Minimap MSAA should be disabled")

	host.queue_free()
	await physics_frame


func _test_locomotion_accel_jump_air() -> void:
	var player_scene: PackedScene = load("res://entities/player/Player.tscn") as PackedScene
	if not player_scene:
		return

	var host := Node3D.new()
	root.add_child(host)
	host.add_child(_make_static_box(Vector3(40.0, 1.0, 40.0), Vector3(0.0, -0.5, 0.0)))

	var player: Player = player_scene.instantiate() as Player
	host.add_child(player)
	await physics_frame
	await physics_frame

	# 1. Acceleration & Deceleration convergence
	for _i in 12:
		player.apply_ground_movement(Vector3.FORWARD, player.sprint_speed, 1.0 / 60.0)
	var accel_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	_assert(accel_speed > 5.0, "Ground acceleration failed to ramp speed")

	for _i in 18:
		player.apply_ground_movement(Vector3.ZERO, 0.0, 1.0 / 60.0)
	var decel_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	_assert(decel_speed < 0.25, "Ground deceleration failed to slow Kai cleanly")

	# 2. Variable jump height (early cut lowers apex vs full hold)
	player.velocity = Vector3.ZERO
	player.state_machine.change_state("Jump")
	var full_vy_after_3: float = 0.0
	for _i in 3:
		player.apply_gravity(1.0 / 60.0)
	full_vy_after_3 = player.velocity.y

	var cut_player_vy: float = player.jump_velocity * player.jump_cut_multiplier
	_assert(
		full_vy_after_3 > cut_player_vy + 1.0,
		"Variable jump cut did not meaningfully differentiate short tap vs full jump"
	)

	# 3. Air control preserves momentum while allowing lateral steer
	player.velocity = Vector3(0.0, 1.0, -player.sprint_speed)
	for _i in 15:
		player.apply_air_movement(Vector3.RIGHT, player.sprint_speed, 1.0 / 60.0)
	_assert(player.velocity.x > 3.5, "Air control failed to steer laterally")
	_assert(player.velocity.z < -2.0, "Air control failed to carry initial forward momentum")

	host.queue_free()
	await physics_frame


func _test_slide_vault_ledge() -> void:
	var player_scene: PackedScene = load("res://entities/player/Player.tscn") as PackedScene
	if not player_scene:
		return

	var host := Node3D.new()
	root.add_child(host)
	host.add_child(_make_static_box(Vector3(60.0, 1.0, 60.0), Vector3(0.0, -0.5, 0.0)))
	# Thin hurdle (0.4m deep, 0.9m high) -> pass-over hurdle vault
	host.add_child(_make_static_box(Vector3(4.0, 0.9, 0.4), Vector3(0.0, 0.45, -1.0)))
	# High rooftop ledge (top y=2.0m, 3m deep) -> LedgeGrab + Climb
	host.add_child(_make_static_box(Vector3(4.0, 2.0, 3.0), Vector3(16.0, 1.0, -2.1)))

	var player: Player = player_scene.instantiate() as Player
	host.add_child(player)
	await physics_frame
	await physics_frame

	# 1. Slide momentum inheritance
	player.global_position = Vector3(-14.0, 0.0, 0.0)
	player.set_facing_direction(Vector3.FORWARD, 1.0, true)
	player.velocity = Vector3(0.0, 0.0, -9.8)
	player.state_machine.change_state("Slide")
	_assert(player.state_machine.is_in_state("Slide"), "Failed entering SlideState")
	_assert(player.current_speed > 10.6, "SlideState should inherit/boost sprint entry momentum")
	player.state_machine.change_state("Idle")

	# 2. Hurdle vault pass-over
	player.global_position = Vector3(0.0, 0.0, 0.0)
	player.velocity = Vector3.ZERO
	player.set_facing_direction(Vector3.FORWARD, 1.0, true)
	var hurdle: Dictionary = player.check_vault_target()
	_assert(hurdle.get("kind", "") == "hurdle", "Thin barrier should classify as hurdle vault")
	if not hurdle.is_empty():
		_assert(
			(hurdle["target_pos"] as Vector3).z < -1.1,
			"Hurdle vault target should land past the far side of the barrier"
		)

	# 3. Ledge grab, climb-up, and drop cooldown
	player.global_position = Vector3(16.0, 0.0, 0.0)
	player.velocity = Vector3.ZERO
	player.set_facing_direction(Vector3.FORWARD, 1.0, true)
	var ledge: Dictionary = player.traversal_detector.detect_ledge_grab(
		player.get_facing_direction(), player.ledge_regrab_timer
	)
	_assert(not ledge.is_empty(), "detect_ledge_grab() failed on 2.0m platform")
	if not ledge.is_empty():
		player.pending_ledge = ledge
		player.state_machine.change_state("LedgeGrab")
		_assert(player.state_machine.is_in_state("LedgeGrab"), "Failed entering LedgeGrabState")
		var lg_state := player.state_machine.current_state as LedgeGrabState
		lg_state.begin_climb()
		for _i in 26:
			await physics_frame
		_assert(player.global_position.y >= 1.9, "LedgeGrab climb failed to reach rooftop top")

		# Test release drop + cooldown prevents immediate regrab
		player.global_position = Vector3(16.0, 0.0, 0.0)
		player.pending_ledge = ledge
		player.state_machine.change_state("LedgeGrab")
		lg_state.release_drop()
		_assert(player.state_machine.is_in_state("Fall"), "LedgeGrab release_drop should enter Fall")
		var regrab: Dictionary = player.traversal_detector.detect_ledge_grab(
			player.get_facing_direction(), player.ledge_regrab_timer
		)
		_assert(regrab.is_empty(), "Ledge regrab cooldown should prevent immediate re-latch")

	host.queue_free()
	await physics_frame


func _test_parkour_geometry_probes() -> void:
	var player_scene: PackedScene = load("res://entities/player/Player.tscn") as PackedScene
	if not player_scene:
		return

	var host := Node3D.new()
	root.add_child(host)
	host.add_child(_make_static_box(Vector3(40.0, 1.0, 40.0), Vector3(0.0, -0.5, 0.0)))

	host.add_child(_make_static_box(Vector3(4.0, 1.0, 1.4), Vector3(0.0, 0.5, -1.35)))
	var designated_wall := _make_static_box(Vector3(0.4, 5.0, 12.0), Vector3(-0.7, 2.5, 10.0))
	designated_wall.collision_layer = 3
	designated_wall.add_to_group(&"wall_run_surface")
	host.add_child(designated_wall)
	host.add_child(_make_static_box(Vector3(0.4, 5.0, 12.0), Vector3(0.7, 2.5, 25.0)))
	host.add_child(_make_static_box(Vector3(4.0, 6.0, 0.5), Vector3(8.0, 3.0, -1.25)))
	host.add_child(_make_static_box(Vector3(4.0, 0.5, 4.0), Vector3(-8.0, 1.5, 0.0)))

	var player: Player = player_scene.instantiate() as Player
	host.add_child(player)
	player.global_position = Vector3(0.0, 0.0, 0.0)
	player.set_facing_direction(Vector3.FORWARD, 1.0, true)

	await physics_frame
	await physics_frame

	var vault_data: Dictionary = player.check_vault_target()
	_assert(not vault_data.is_empty(), "check_vault_target() failed to detect 1.0m obstacle")
	if not vault_data.is_empty():
		player.set_pending_vault(vault_data)
		player.state_machine.change_state("Vault")
		_assert(player.state_machine.is_in_state("Vault"), "Failed to enter VaultState")
		for _i in 24:
			await physics_frame
		_assert(player.global_position.y >= 0.85, "VaultState did not elevate Kai onto obstacle")

	# Horizontal WallRun + anti-regrab cooldown verification
	player.state_machine.change_state("Fall")
	player.global_position = Vector3(0.0, 1.2, 10.0)
	player.set_facing_direction(Vector3.FORWARD, 1.0, true)
	player.wall_ray_left.force_raycast_update()
	var h_wall: Dictionary = player.detect_horizontal_wall()
	_assert(not h_wall.is_empty() and h_wall.get("side", 0) == -1, "detect_horizontal_wall() failed for left wall")
	if not h_wall.is_empty():
		player.mark_wall_jumped(h_wall["normal"])
		var blocked_wall: Dictionary = player.detect_horizontal_wall()
		_assert(blocked_wall.is_empty(), "Wall-regrab cooldown should block immediate re-latch to same wall")

	# Undesignated normal Layer-1 wall must NOT trigger horizontal WallRun
	player.global_position = Vector3(0.0, 1.2, 25.0)
	player.set_facing_direction(Vector3.FORWARD, 1.0, true)
	player.wall_ray_right.force_raycast_update()
	var undesignated_wall: Dictionary = player.detect_horizontal_wall()
	_assert(
		undesignated_wall.is_empty(),
		"detect_horizontal_wall() should ignore non-designated Layer-1 walls"
	)

	# Vertical WallRun probe
	player.mark_wall_jumped(Vector3.LEFT)
	player.global_position = Vector3(8.0, 0.2, -0.5)
	player.set_facing_direction(Vector3.FORWARD, 1.0, true)
	player.forward_wall_ray.force_raycast_update()
	var v_wall: Dictionary = player.detect_vertical_wall()
	_assert(not v_wall.is_empty(), "detect_vertical_wall() failed for front wall")

	# CeilingCast crouch lock
	player.global_position = Vector3(-8.0, 0.0, 0.0)
	player.set_collision_stance("crouch")
	await physics_frame
	_assert(not player.can_stand_up(), "can_stand_up() should return false under 1.25m ceiling")

	# Fall-out-of-world safe respawn
	player.global_position = Vector3(5.0, -30.0, 5.0)
	await physics_frame
	_assert(player.global_position.y > -5.0, "Player failed to respawn when falling below respawn_fall_y")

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
		_assert(
			menu.get_node_or_null("VBoxContainer/BtnMovementCourse") != null,
			"MainMenu missing BtnMovementCourse"
		)
		_assert(menu.get_node_or_null("SettingsPanel") != null, "MainMenu missing SettingsPanel")
		menu.queue_free()
		await physics_frame

	var gym_scene: PackedScene = load("res://levels/movement_gym/MovementTestCourse.tscn") as PackedScene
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
				gym_player.get_node_or_null("MovementDebugVisuals") != null,
				"Player missing MovementDebugVisuals"
			)
			var flow_mod: Node = gym_player.find_child("KaiFlowAnimator", true, false)
			_assert(
				flow_mod is KaiFlowAnimator and (flow_mod as SkeletonModifier3D).active,
				"Player Skeleton3D missing active KaiFlowAnimator procedural flow layer"
			)
			var gm: Node = gym_player.get_node_or_null("/root/GameManager")
			_assert(
				gm == null or gm.get("debug_movement_overlay") == false,
				"3D debug probe rays should default OFF at startup until F3"
			)
		var designated_count: int = gym.get_tree().get_nodes_in_group(&"wall_run_surface").size()
		_assert(designated_count >= 2, "MovementTestCourse missing designated wall_run_surface walls")
		gym.queue_free()
		await physics_frame

	var level_scene: PackedScene = load("res://levels/vertical_slice/VerticalSliceLevel.tscn") as PackedScene
	_assert(level_scene != null, "VerticalSliceLevel.tscn failed to load")
	if not level_scene:
		return

	var level: Node = level_scene.instantiate()
	root.add_child(level)
	await physics_frame
	var city: Node = level.get_node_or_null("CityGenerator")
	_assert(level.get_node_or_null("Player") != null, "VerticalSliceLevel missing Player")
	_assert(city != null, "VerticalSliceLevel missing CityGenerator")
	if city:
		_assert(_count_csg_nodes(city) == 0, "CityGenerator should not spawn runtime CSGShape3D nodes")
		_assert(city.get_node_or_null("Ocean") != null, "CityGenerator missing Ocean")
	level.queue_free()
	await physics_frame


func _count_csg_nodes(node: Node) -> int:
	var total: int = 1 if node is CSGShape3D else 0
	for child in node.get_children():
		total += _count_csg_nodes(child)
	return total
