extends Node3D
## PHASE E Playable Helios Sector-07 Research Facility:
## Sculta Echo-Core Containment Chamber, Facility Bot Sentinels, Laser Hazards,
## Parkour Wall-Run Panels, Research Log Terminals, and City Return Elevator.

const CelLib := preload("res://materials/cel_material_library.gd")
const ECHO_CORE_SCENE := preload("res://assets/facility/echo_core.glb")
const FACILITY_BOT_SCENE := preload("res://assets/characters/facility_bot.glb")
const KIOSK_SCENE := preload("res://assets/city/cyber_kiosk.glb")
const CRATE_SCENE := preload("res://assets/props/scifi_crate/SciFiCrate.tscn")
const VERTICAL_SLICE_SCENE := "res://levels/vertical_slice/VerticalSliceLevel.tscn"

const SPAWN_POS := Vector3(0.0, 0.05, 22.0)

var _elapsed: float = 0.0
var _echo_core: Node3D
var _bots: Array[Dictionary] = []
var _terminals: Array[Dictionary] = []
var _exit_pos := Vector3(0.0, 0.4, -22.5)
var _core_collected: bool = false
var _shard_pos := Vector3(0.0, 8.6, 0.0)
var _shard_mesh: MeshInstance3D
var _laser_cd: float = 0.0
var _returning: bool = false

@onready var player: Player = $Player
@onready var lab_root: Node3D = $LabGeometry


func _ready() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.current_state = gm.GameState.PLAYING
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	_build_facility_chamber()
	_build_parkour_catwalks()
	_build_lasers_and_sentinels()
	_build_terminals_and_exit()

	if player:
		player.set_respawn_position(SPAWN_POS)
		player.global_position = SPAWN_POS
		player.reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_laser_cd = maxf(0.0, _laser_cd - delta)

	if _echo_core:
		_echo_core.rotation.y += delta * 1.4
		_echo_core.position.y = 1.65 + sin(_elapsed * 2.4) * 0.14
	if _shard_mesh and not _core_collected:
		_shard_mesh.rotation.y += delta * 2.5
		_shard_mesh.position.y = _shard_pos.y + sin(_elapsed * 3.0) * 0.18

	for b: Dictionary in _bots:
		var node := b["node"] as Node3D
		if not node or not is_instance_valid(node):
			continue
		var a: Vector3 = b["a"]
		var c: Vector3 = b["c"]
		var phase: float = 0.5 + 0.5 * sin(_elapsed * 0.9 + float(b["off"]))
		var pos: Vector3 = a.lerp(c, phase)
		var dir: Vector3 = (c - a) * (1.0 if cos(_elapsed * 0.9 + float(b["off"])) >= 0.0 else -1.0)
		node.position = pos
		if dir.length_squared() > 0.001:
			node.rotation.y = atan2(dir.x, dir.z)

	if not player or not is_instance_valid(player) or _returning:
		return
	if player.global_position.y < -10.0:
		player.respawn()

	_check_interactions()


func _check_interactions() -> void:
	var hud := player.get_node_or_null("PlayerHUD")
	var p: Vector3 = player.global_position

	if not _core_collected and p.distance_to(_shard_pos) < 2.2:
		_core_collected = true
		if _shard_mesh:
			_shard_mesh.visible = false
		player._register_combo("SECTOR-07 ECHO DATA RECOVERED")
		if hud and hud.has_method("show_alert"):
			hud.show_alert("SECTOR-07 CORE SHARD RECOVERED! RETURN TO NORTH LIFT", false, 3.0)

	if p.distance_to(_exit_pos) < 3.0:
		if hud and hud.has_method("show_interact_prompt"):
			hud.show_interact_prompt(
				"[G / X] Complete Sector-07" if _core_collected
				else "Recover the core shard before leaving"
			)
		if Input.is_action_just_pressed("pk_interact"):
			var gm := get_node_or_null("/root/GameManager")
			if gm and gm.is_campaign_stage(gm.CampaignStage.FACILITY):
				if not _core_collected:
					return
				_returning = true
				gm.advance_campaign(gm.CampaignStage.FACILITY)
				return
			_returning = true
			get_tree().call_deferred("change_scene_to_file", VERTICAL_SLICE_SCENE)
			return

	for t: Dictionary in _terminals:
		if p.distance_to(t["pos"]) < 2.6:
			if hud and hud.has_method("show_interact_prompt"):
				hud.show_interact_prompt("[G / X] Inspect Research Log %s" % t["id"])
			if Input.is_action_just_pressed("pk_interact"):
				if hud and hud.has_method("show_alert"):
					hud.show_alert(str(t["msg"]), false, 4.0)
				player._register_combo("LOG %s DECRYPTED" % t["id"])


func _solid_box(
	bname: String, size: Vector3, pos: Vector3, color: Color, emit: float = 0.0
) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = bname
	sb.position = pos
	sb.collision_layer = 1
	sb.add_to_group(&"climbable_surface")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	sb.add_child(mi)
	lab_root.add_child(sb)
	CelLib.apply_sculta_cel(mi, color, emit)
	return sb


func _build_facility_chamber() -> void:
	var steel := Color(0.22, 0.26, 0.34)
	var deck := Color(0.14, 0.17, 0.24)
	var trim := Color(0.14, 0.88, 0.98)

	_solid_box("LabFloor", Vector3(44.0, 1.0, 56.0), Vector3(0.0, -0.5, 0.0), deck)
	var ceil_sz := Vector3(44.0, 1.0, 56.0)
	var ceil_body := _solid_box("LabCeiling", ceil_sz, Vector3(0.0, 15.5, 0.0), deck)
	for ch: Node in ceil_body.get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).layers = 2
	_solid_box("WestWall", Vector3(1.5, 16.0, 56.0), Vector3(-22.0, 7.5, 0.0), steel)
	_solid_box("EastWall", Vector3(1.5, 16.0, 56.0), Vector3(22.0, 7.5, 0.0), steel)
	_solid_box("NorthWall", Vector3(44.0, 16.0, 1.5), Vector3(0.0, 7.5, -28.0), steel)
	_solid_box("SouthWall", Vector3(44.0, 16.0, 1.5), Vector3(0.0, 7.5, 28.0), steel)

	_solid_box("CorePlinth", Vector3(7.5, 1.1, 7.5), Vector3(0.0, 0.55, 0.0), steel)
	_solid_box("CoreTrim", Vector3(7.8, 0.24, 7.8), Vector3(0.0, 1.18, 0.0), trim, 2.0)

	_echo_core = ECHO_CORE_SCENE.instantiate() as Node3D
	_echo_core.name = "EchoCoreReactor"
	_echo_core.position = Vector3(0.0, 1.65, 0.0)
	lab_root.add_child(_echo_core)
	CelLib.apply_sculta_cel(_echo_core, Color(0.24, 0.96, 1.0), 3.0)

	var core_light := OmniLight3D.new()
	core_light.position = Vector3(0.0, 4.2, 0.0)
	core_light.light_color = Color(0.22, 0.92, 1.0)
	core_light.light_energy = 2.6
	core_light.omni_range = 24.0
	lab_root.add_child(core_light)


func _build_parkour_catwalks() -> void:
	var deck := Color(0.26, 0.30, 0.40)
	var accent := Color(0.14, 0.88, 0.98)

	# South ascending ramp -> East & West wall-run balconies -> Upper Core Gantry
	_solid_box("EntryStep1", Vector3(5.0, 1.4, 3.5), Vector3(8.5, 0.7, 15.0), deck)
	_solid_box("EntryStep2", Vector3(5.0, 2.8, 3.5), Vector3(13.0, 1.4, 11.0), deck)
	_solid_box("EastCatwalk", Vector3(5.5, 0.6, 20.0), Vector3(14.5, 3.2, 0.0), deck)
	_solid_box("WestCatwalk", Vector3(5.5, 0.6, 20.0), Vector3(-14.5, 5.2, 0.0), deck)

	# Wall-run panels connecting East -> Core Gantry -> West
	for side_x: float in [-11.5, 11.5]:
		var wall := _solid_box(
			"WallRunPanel_%d" % int(side_x), Vector3(0.6, 4.5, 12.0),
			Vector3(side_x, 5.8, -11.0), deck
		)
		wall.add_to_group(&"wallrun_surface")
		_solid_box(
			"WallRunStrip_%d" % int(side_x), Vector3(0.7, 0.25, 11.6),
			Vector3(side_x, 6.2, -11.0), accent, 2.2
		)

	_solid_box("UpperGantry", Vector3(12.0, 0.6, 7.0), Vector3(0.0, 7.4, 0.0), deck)
	_solid_box("NorthBridge", Vector3(8.0, 0.6, 9.0), Vector3(0.0, 4.6, -11.5), deck)

	_shard_mesh = MeshInstance3D.new()
	_shard_mesh.name = "Sector07EchoShard"
	var octa := BoxMesh.new()
	octa.size = Vector3(0.7, 1.1, 0.7)
	_shard_mesh.mesh = octa
	_shard_mesh.position = _shard_pos
	_shard_mesh.rotation_degrees = Vector3(35.0, 20.0, 35.0)
	lab_root.add_child(_shard_mesh)
	CelLib.apply_sculta_cel(_shard_mesh, Color(1.0, 0.34, 0.76), 3.4)

	for ci: int in 4:
		var crate := CRATE_SCENE.instantiate() as Node3D
		crate.position = Vector3(-14.0 if ci < 2 else 14.0, 0.0, -8.0 + float(ci % 2) * 14.0)
		lab_root.add_child(crate)


func _build_lasers_and_sentinels() -> void:
	for lz: float in [8.5, -8.5]:
		var beam := MeshInstance3D.new()
		beam.name = "LaserGrid_%d" % int(lz)
		var bm := BoxMesh.new()
		bm.size = Vector3(16.0, 0.16, 0.16)
		beam.mesh = bm
		beam.position = Vector3(0.0, 1.25, lz)
		lab_root.add_child(beam)
		CelLib.apply_sculta_cel(beam, Color(1.0, 0.18, 0.24), 4.2)

		var area := Area3D.new()
		area.collision_layer = 0
		area.collision_mask = 1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(16.0, 1.3, 0.65)
		cs.shape = bs
		cs.position = Vector3(0.0, 1.2, lz)
		area.add_child(cs)
		lab_root.add_child(area)
		area.body_entered.connect(_on_laser_hit)

	var bot_routes: Array = [
		[Vector3(-9.0, 0.0, 12.0), Vector3(9.0, 0.0, 12.0), 0.0],
		[Vector3(-14.0, 0.0, -14.0), Vector3(14.0, 0.0, -14.0), 2.1],
		[Vector3(-14.5, 5.5, -8.0), Vector3(-14.5, 5.5, 8.0), 1.4],
	]
	for i in bot_routes.size():
		var bot := FACILITY_BOT_SCENE.instantiate() as Node3D
		bot.name = "FacilitySentinel_%d" % i
		bot.position = bot_routes[i][0]
		lab_root.add_child(bot)
		CelLib.apply_sculta_cel(bot, Color(0.95, 0.36, 0.22), 2.2)
		_bots.append({
			"node": bot,
			"a": bot_routes[i][0],
			"c": bot_routes[i][1],
			"off": bot_routes[i][2],
		})


func _on_laser_hit(body: Node3D) -> void:
	if not body.is_in_group(&"player") or _laser_cd > 0.0:
		return
	_laser_cd = 0.9
	if body.has_method("apply_impact_damage"):
		body.call(
			"apply_impact_damage",
			22.0,
			Vector3(0.0, 4.5, 5.5),
			"CONTAINMENT LASER -22 HP"
		)


func _build_terminals_and_exit() -> void:
	var term_specs: Array = [
		[
			"07-A", Vector3(-8.5, 0.0, 18.0), 45.0,
			"LOG 07-A: Helios Core harmonic exceeded safe baseline at 04:18 UTC.",
		],
		[
			"07-B", Vector3(8.5, 0.0, 18.0), -45.0,
			"LOG 07-B: Orbital Halo Spire drew 94% Sector-07 grid reserve during surge.",
		],
		[
			"07-C", Vector3(0.0, 0.0, -7.5), 180.0,
			"LOG 07-C: Project ECHOBOUND override key routed to North Extraction Lift.",
		],
	]
	for sp: Array in term_specs:
		var k := KIOSK_SCENE.instantiate() as Node3D
		k.position = sp[1]
		k.rotation_degrees.y = float(sp[2])
		lab_root.add_child(k)
		CelLib.apply_sculta_cel(k, Color(0.16, 0.88, 0.98), 2.0)
		_terminals.append({"id": sp[0], "pos": sp[1], "msg": sp[3]})

	var exit_col := Color(0.18, 0.24, 0.34)
	_solid_box("ExitPad", Vector3(4.5, 0.35, 4.5), _exit_pos - Vector3(0, 0.25, 0), exit_col)
	var trim_col := Color(0.24, 0.96, 1.0)
	_solid_box("ExitTrim", Vector3(4.6, 0.22, 4.6), _exit_pos - Vector3(0, 0.08, 0), trim_col, 2.4)
