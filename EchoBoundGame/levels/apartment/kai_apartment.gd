extends Node3D
## PHASE F: Playable Kai's Loft Apartment Interior, Echo Pulse Tuning & Mira Dialogue Hub.

const CelLib := preload("res://materials/cel_material_library.gd")
const NPC_CITIZEN_SCENE := preload("res://assets/characters/npc_citizen.glb")
const COURIER_PACK_SCENE := preload("res://assets/characters/courier_pack.glb")
const KIOSK_SCENE := preload("res://assets/city/cyber_kiosk.glb")
const CRATE_SCENE := preload("res://assets/props/scifi_crate/SciFiCrate.tscn")
const DIALOGUE_BOX_SCENE := preload("res://ui/DialogueBox.tscn")
const VERTICAL_SLICE_SCENE := "res://levels/vertical_slice/VerticalSliceLevel.tscn"

const SPAWN_POS := Vector3(0.0, 0.05, 5.2)

var _dialogue_ui: CanvasLayer
var _interactables: Array[Dictionary] = []
var _exit_door_pos := Vector3(0.0, 0.2, -7.2)
var _exiting: bool = false
var _mira: Node3D

@onready var player: Player = $Player
@onready var loft_root: Node3D = $LoftGeometry


func _ready() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.current_state = gm.GameState.PLAYING
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	_build_loft_room()
	_build_furniture_and_ally()
	_dialogue_ui = DIALOGUE_BOX_SCENE.instantiate() as CanvasLayer
	add_child(_dialogue_ui)

	if player:
		player.set_respawn_position(SPAWN_POS)
		player.global_position = SPAWN_POS
		player.reset_physics_interpolation()
		var hud := player.get_node_or_null("PlayerHUD")
		if hud and hud.has_method("show_lore_card"):
			hud.call(
				"show_lore_card",
				"KAI'S LOFT // PHASE F SAFEHOUSE",
				"Talk to Mira [G / X], press [B] to pulse Echo Sense, or exit to Helios Rooftops.",
				6.5,
			)


func _physics_process(_delta: float) -> void:
	if not player or not is_instance_valid(player) or _exiting:
		return
	if _dialogue_ui and _dialogue_ui.has_method("is_active") and _dialogue_ui.call("is_active"):
		return
	if player.global_position.y < -8.0:
		player.respawn()

	var hud := player.get_node_or_null("PlayerHUD")
	var best_idx: int = -1
	var best_d: float = 2.8
	for i in _interactables.size():
		var d: float = player.global_position.distance_to(_interactables[i]["pos"] as Vector3)
		if d < best_d:
			best_d = d
			best_idx = i

	if best_idx >= 0:
		if hud and hud.has_method("show_interact_prompt"):
			hud.call("show_interact_prompt", str(_interactables[best_idx]["prompt"]))
		if Input.is_action_just_pressed("pk_interact"):
			_activate_station(_interactables[best_idx]["id"] as String)
	elif hud and hud.has_method("hide_interact_prompt"):
		hud.call("hide_interact_prompt")


func _activate_station(sid: String) -> void:
	var hud := player.get_node_or_null("PlayerHUD")
	match sid:
		"mira":
			_start_mira_dialogue()
		"desk":
			player.trigger_echo_pulse()
			if hud and hud.has_method("show_lore_card"):
				hud.call(
					"show_lore_card",
					"ECHO SYNTH WORKBENCH",
					"Visor Echo Sense tuned to Sector-07 harmonics! Press [B] anywhere to scan.",
					4.5,
				)
		"board":
			if hud and hud.has_method("show_lore_card"):
				hud.call(
					"show_lore_card",
					"COMIC CASEBOARD // HALO CONSPIRACY",
					"Sub-Level 07 core draws from Helios Halo Spire. Deliver beacons across the skyline.",
					5.0,
				)
		"bunk":
			if player._health:
				player._health.heal(100.0)
			if hud and hud.has_method("show_lore_card"):
				hud.call("show_lore_card", "LOFT RESTED", "Health restored to 100 HP.", 3.0)
		"exit":
			_exiting = true
			get_tree().call_deferred("change_scene_to_file", VERTICAL_SLICE_SCENE)


func _start_mira_dialogue() -> void:
	if not _dialogue_ui:
		return
	var tree := {
		"root": {
			"speaker": "Mira Chen [Courier Ally]",
			"color": Color(0.24, 0.92, 1.0),
			"text": "Kai! Good, you made it back from Sub-Level 07 in one piece. "
			+ "The Orbital Halo waveforms are spiking right above Central Core.",
			"choices": [
				{
					"label": "What did Dr. Elena Reyes trigger inside Sector-07?",
					"next": "elena",
					"combo": "ECHO INTEL: ELENA",
				},
				{
					"label": "How does my new Echo Pulse visor work out in Helios?",
					"next": "visor",
					"combo": "ECHO SENSE SYNC",
				},
				{
					"label": "Lock the Skyline route — I'm heading back out now.",
					"next": "depart",
				},
			],
		},
		"elena": {
			"speaker": "Mira Chen [Courier Ally]",
			"color": Color(0.24, 0.92, 1.0),
			"text": "She tried decouple the spire resonator before Helios Corp sealed Deck 07. "
			+ "Her encrypted beacon shards still resonate across the rooftops.",
			"next": "root",
		},
		"visor": {
			"speaker": "Mira Chen [Courier Ally]",
			"color": Color(1.0, 0.86, 0.14),
			"text": "Hit [B] (or D-Pad Left) anytime mid-run to fire an Echo Sonar wave. "
			+ "It tags nearby beacons, kiosks, and Sector-07 access portals.",
			"next": "root",
		},
		"depart": {
			"speaker": "Kai Vance",
			"color": Color(1.0, 0.36, 0.28),
			"text": "Copy that, Mira. Watch my signal on the Maglev ridge — hitting the rooftops!",
			"next": "",
		},
	}
	_dialogue_ui.call("start_dialogue", tree, "root")


func _box(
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
	loft_root.add_child(sb)
	CelLib.apply_sculta_cel(mi, color, emit)
	return sb


func _build_loft_room() -> void:
	var wall := Color(0.88, 0.86, 0.80)
	var wood := Color(0.56, 0.36, 0.22)
	var trim := Color(0.16, 0.88, 0.98)
	var comic_red := Color(0.86, 0.24, 0.24)

	_box("LoftFloor", Vector3(22.0, 0.8, 18.0), Vector3(0.0, -0.4, 0.0), Color(0.24, 0.26, 0.34))
	var ceil_sb := _box("LoftCeiling", Vector3(22.0, 0.8, 18.0), Vector3(0.0, 7.4, 0.0), wall)
	for ch: Node in ceil_sb.get_children():
		if ch is MeshInstance3D:
			var cmi := ch as MeshInstance3D
			cmi.layers = 2
			cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if DisplayServer.get_name() != "headless":
		var loft_lamp := OmniLight3D.new()
		loft_lamp.position = Vector3(0.0, 5.8, 0.0)
		loft_lamp.light_color = Color(1.0, 0.92, 0.82)
		loft_lamp.light_energy = 2.4
		loft_lamp.omni_range = 20.0
		loft_root.add_child(loft_lamp)
	_box("NorthWall", Vector3(22.0, 7.6, 0.8), Vector3(0.0, 3.6, -9.0), wall)
	_box("SouthWall", Vector3(22.0, 7.6, 0.8), Vector3(0.0, 3.6, 9.0), wall)
	_box("WestWall", Vector3(0.8, 7.6, 18.0), Vector3(-11.0, 3.6, 0.0), wall)
	_box("EastWallLower", Vector3(0.8, 1.4, 18.0), Vector3(11.0, 0.7, 0.0), wall)
	_box("EastWallTop", Vector3(0.8, 1.4, 18.0), Vector3(11.0, 6.7, 0.0), wall)

	_box("LoftRug", Vector3(7.0, 0.06, 6.0), Vector3(0.0, 0.03, 1.0), comic_red)
	_box("BunkBed", Vector3(3.2, 0.65, 2.2), Vector3(6.6, 0.35, 3.2), wood)
	_box("BunkMattress", Vector3(2.9, 0.22, 1.9), Vector3(6.6, 0.78, 3.2), Color(0.22, 0.56, 0.92))
	_box("MysteryBoard", Vector3(0.2, 2.0, 3.6), Vector3(-10.4, 2.1, 2.0), wood)
	_box("PosterStripe", Vector3(0.24, 1.5, 3.2), Vector3(-10.38, 2.1, 2.0), Color(0.98, 0.86, 0.24))

	_box("LoftExitFrame", Vector3(3.4, 3.8, 0.6), Vector3(0.0, 1.9, -8.3), Color(0.18, 0.22, 0.30))
	_box("LoftExitGlow", Vector3(2.4, 3.1, 0.25), Vector3(0.0, 1.6, -8.1), trim, 2.5)


func _build_furniture_and_ally() -> void:
	var k := KIOSK_SCENE.instantiate() as Node3D
	k.name = "EchoWorkbench"
	k.position = Vector3(-5.8, 0.0, -3.5)
	k.rotation_degrees.y = 35.0
	loft_root.add_child(k)
	CelLib.apply_sculta_cel(k, Color(0.20, 0.86, 0.98), 2.2)

	for ci: int in 3:
		var crate := CRATE_SCENE.instantiate() as Node3D
		crate.position = Vector3(-7.5 + float(ci) * 1.4, 0.0, 6.2)
		loft_root.add_child(crate)

	_mira = NPC_CITIZEN_SCENE.instantiate() as Node3D
	_mira.name = "MiraChenNPC"
	_mira.position = Vector3(5.4, 0.0, -2.5)
	_mira.rotation_degrees.y = -35.0
	loft_root.add_child(_mira)
	CelLib.apply_sculta_cel(_mira, Color(0.22, 0.72, 0.96), 1.6)
	var ap := _mira.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap and ap.has_animation("wave"):
		ap.play("wave")

	var pack := COURIER_PACK_SCENE.instantiate() as Node3D
	pack.position = Vector3(6.5, 1.0, 3.2)
	pack.scale = Vector3.ONE * 0.85
	loft_root.add_child(pack)
	CelLib.apply_sculta_cel(pack, Color(0.95, 0.36, 0.24), 1.8)

	_interactables = [
		{"id": "mira", "pos": Vector3(5.4, 0.5, -2.5), "prompt": "[G / X] Talk to Mira Chen"},
		{"id": "desk", "pos": Vector3(-5.8, 0.5, -3.5), "prompt": "[G / X] Tune Echo Visor [B]"},
		{"id": "board", "pos": Vector3(-9.5, 0.5, 2.0), "prompt": "[G / X] Inspect Halo Caseboard"},
		{"id": "bunk", "pos": Vector3(6.6, 0.5, 3.2), "prompt": "[G / X] Rest & Restore HP"},
		{"id": "exit", "pos": _exit_door_pos, "prompt": "[G / X] Exit to Helios Skyline"},
	]
