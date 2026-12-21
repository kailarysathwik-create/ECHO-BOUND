extends Node3D
## PHASE E Incident Cinematic — Sub-Level 07 Echo Core Resonance Overload,
## Sentinel Security Breach, and seamless transition into ResearchFacility.

const CelLib := preload("res://materials/cel_material_library.gd")
const ECHO_CORE_SCENE := preload("res://assets/facility/echo_core.glb")
const FACILITY_BOT_SCENE := preload("res://assets/characters/facility_bot.glb")
const KIOSK_SCENE := preload("res://assets/city/cyber_kiosk.glb")
const KAI_MODEL_SCENE := preload("res://entities/player/parkour_moves.glb")
const RESEARCH_FACILITY_SCENE := "res://levels/facility/ResearchFacility.tscn"

const TOTAL_DURATION: float = 16.0

var _elapsed: float = 0.0
var _finishing: bool = false
var _beat_index: int = -1
var _core: Node3D
var _core_light: OmniLight3D
var _bots: Array[Node3D] = []
var _kai: Node3D
var _kai_anim: AnimationPlayer
var _shock_ring: MeshInstance3D
var _shock_fired: bool = false

@onready var cam: Camera3D = $CinematicCamera
@onready var chamber_root: Node3D = $ChamberRoot
@onready var title_label: Label = $CinematicOverlay/TitleLabel
@onready var sub_panel: PanelContainer = $CinematicOverlay/SubtitlePanel
@onready var speaker_label: Label = $CinematicOverlay/SubtitlePanel/Margin/VBox/SpeakerLabel
@onready var line_label: Label = $CinematicOverlay/SubtitlePanel/Margin/VBox/LineLabel
@onready var fade_rect: ColorRect = $CinematicOverlay/FadeRect


func _ready() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.current_state = gm.GameState.CUTSCENE
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.show_subtitle.connect(_on_bus_subtitle)
		bus.hide_subtitle.connect(_on_bus_hide_subtitle)

	_build_chamber_set()
	if cam:
		cam.make_current()
	fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	sub_panel.visible = false
	title_label.modulate.a = 0.0


func _exit_tree() -> void:
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		if bus.show_subtitle.is_connected(_on_bus_subtitle):
			bus.show_subtitle.disconnect(_on_bus_subtitle)
		if bus.hide_subtitle.is_connected(_on_bus_hide_subtitle):
			bus.hide_subtitle.disconnect(_on_bus_hide_subtitle)


func _unhandled_input(event: InputEvent) -> void:
	if _finishing or _elapsed < 1.0:
		return
	var is_btn: bool = event is InputEventKey or event is InputEventJoypadButton
	if not is_btn or not event.is_pressed() or event.is_echo():
		return
	if (
		event.is_action_pressed("ui_cancel")
		or event.is_action_pressed("ui_accept")
		or event.is_action_pressed("jump")
	):
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		_finish_cinematic()


func _process(delta: float) -> void:
	if _finishing:
		return
	_elapsed += delta

	if _elapsed < 1.0:
		fade_rect.color.a = clampf(1.0 - _elapsed, 0.0, 1.0)
	elif _elapsed > 14.8:
		fade_rect.color.a = clampf((_elapsed - 14.8) / 1.1, 0.0, 1.0)
	else:
		fade_rect.color.a = 0.0

	_animate_chamber(delta)
	_update_camera_and_beats()

	if _elapsed >= TOTAL_DURATION:
		_finish_cinematic()


func _build_chamber_set() -> void:
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(36.0, 0.8, 44.0)
	var floor_mi := MeshInstance3D.new()
	floor_mi.mesh = floor_mesh
	floor_mi.position = Vector3(0.0, -0.4, 0.0)
	chamber_root.add_child(floor_mi)
	CelLib.apply_sculta_cel(floor_mi, Color(0.14, 0.17, 0.24), 0.2)

	var plinth_mesh := CylinderMesh.new()
	plinth_mesh.top_radius = 4.2
	plinth_mesh.bottom_radius = 4.8
	plinth_mesh.height = 1.2
	plinth_mesh.radial_segments = 8
	var plinth := MeshInstance3D.new()
	plinth.mesh = plinth_mesh
	plinth.position = Vector3(0.0, 0.6, 0.0)
	chamber_root.add_child(plinth)
	CelLib.apply_sculta_cel(plinth, Color(0.22, 0.26, 0.34), 0.5)

	_core = ECHO_CORE_SCENE.instantiate() as Node3D
	_core.name = "IncidentEchoCore"
	_core.position = Vector3(0.0, 3.0, 0.0)
	chamber_root.add_child(_core)
	CelLib.apply_sculta_cel(_core, Color(0.24, 0.94, 1.0), 3.0)

	_core_light = OmniLight3D.new()
	_core_light.position = Vector3(0.0, 3.6, 0.0)
	_core_light.light_color = Color(0.24, 0.92, 1.0)
	_core_light.light_energy = 2.8
	_core_light.omni_range = 24.0
	chamber_root.add_child(_core_light)

	for side_x: float in [-10.0, 10.0]:
		var wall := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(1.2, 11.0, 42.0)
		wall.mesh = wm
		wall.position = Vector3(side_x, 5.5, 0.0)
		chamber_root.add_child(wall)
		CelLib.apply_sculta_cel(wall, Color(0.20, 0.24, 0.32), 0.3)

		for kz: float in [-8.0, 8.0]:
			var k := KIOSK_SCENE.instantiate() as Node3D
			k.position = Vector3(side_x * 0.72, 0.0, kz)
			k.rotation_degrees.y = -90.0 if side_x > 0.0 else 90.0
			chamber_root.add_child(k)
			CelLib.apply_sculta_cel(k, Color(0.18, 0.85, 0.98), 1.8)

	for bi: int in 3:
		var ang: float = float(bi) * TAU / 3.0
		var bot := FACILITY_BOT_SCENE.instantiate() as Node3D
		bot.position = Vector3(cos(ang) * 6.5, 0.0, sin(ang) * 6.5)
		bot.set_meta("ang", ang)
		chamber_root.add_child(bot)
		CelLib.apply_sculta_cel(bot, Color(0.95, 0.38, 0.26), 2.2)
		_bots.append(bot)

	_kai = KAI_MODEL_SCENE.instantiate() as Node3D
	_kai.position = Vector3(0.0, 0.0, 13.5)
	_kai.rotation.y = PI
	chamber_root.add_child(_kai)
	CelLib.apply_sculta_cel(_kai, Color.WHITE, 1.5)
	_kai_anim = _kai.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _kai_anim and _kai_anim.has_animation("idle_look_around"):
		_kai_anim.play("idle_look_around")

	_shock_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.6
	torus.outer_radius = 1.9
	_shock_ring.mesh = torus
	_shock_ring.position = Vector3(0.0, 2.8, 0.0)
	_shock_ring.visible = false
	chamber_root.add_child(_shock_ring)
	CelLib.apply_sculta_cel(_shock_ring, Color(1.0, 0.22, 0.62), 4.0)


func _animate_chamber(delta: float) -> void:
	if _core:
		var surge: bool = _elapsed >= 5.2
		_core.rotation.y += delta * (4.2 if surge else 1.1)
		_core.position.y = 3.0 + sin(_elapsed * (5.5 if surge else 2.0)) * (0.35 if surge else 0.14)
	if _core_light:
		if _elapsed >= 5.2:
			var pulse: float = 0.5 + 0.5 * sin(_elapsed * 11.0)
			_core_light.light_color = Color(1.0, 0.22, 0.56).lerp(Color(0.24, 0.94, 1.0), pulse)
			_core_light.light_energy = 4.2 + pulse * 2.2
		else:
			_core_light.light_color = Color(0.24, 0.94, 1.0)

	for bi in _bots.size():
		var bot := _bots[bi]
		var ang: float = float(bot.get_meta("ang", 0.0)) + _elapsed * 0.55
		var rad: float = 6.5 if _elapsed < 5.2 else 7.8
		bot.position = Vector3(cos(ang) * rad, sin(_elapsed * 3.0 + bi) * 0.08, sin(ang) * rad)
		bot.rotation.y = -ang + PI * 0.5

	if _elapsed >= 5.4 and not _shock_fired and _shock_ring:
		_shock_fired = true
		_shock_ring.visible = true
		_shock_ring.scale = Vector3.ONE * 0.4
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_shock_ring, "scale", Vector3.ONE * 8.5, 1.2)
		tw.chain().tween_callback(func() -> void: _shock_ring.visible = false)


func _update_camera_and_beats() -> void:
	var bus := get_node_or_null("/root/EventBus")
	if _elapsed < 5.2:
		var t: float = _elapsed / 5.2
		cam.position = Vector3(11.0, 7.5, 17.0).lerp(Vector3(6.0, 4.4, 9.5), t)
		cam.look_at(Vector3(0.0, 2.8, 0.0))
		title_label.modulate.a = clampf(sin(clampf((_elapsed - 0.6) / 3.8, 0.0, 1.0) * PI), 0.0, 1.0)
		if _beat_index < 0:
			_beat_index = 0
			if bus:
				bus.show_subtitle.emit(
					"DR. ELENA REYES [RECORDING]",
					"Archive 07-A: Helios Core harmonic stabilizing at 42%... wait—what is spiking?"
				)
	elif _elapsed < 10.6:
		var t2: float = (_elapsed - 5.2) / 5.4
		var shake := Vector3(sin(_elapsed * 37.0), cos(_elapsed * 41.0), 0.0) * 0.09
		cam.position = Vector3(6.0, 4.4, 9.5).lerp(Vector3(-4.5, 3.6, 12.0), t2) + shake
		cam.look_at(Vector3(0.0, 2.8, 0.5))
		if _beat_index < 1:
			_beat_index = 1
			if _core:
				CelLib.apply_sculta_cel(_core, Color(1.0, 0.24, 0.64), 4.2)
			if _kai_anim and _kai_anim.has_animation("stumble_recover"):
				_kai_anim.play("stumble_recover")
			if bus:
				bus.show_subtitle.emit(
					"FACILITY ALERT",
					"CONTAINMENT BREACH IN SUB-LEVEL 07! ECHO RESONANCE CRITICAL — ALL UNITS ENGAGE!"
				)
	else:
		var t3: float = clampf((_elapsed - 10.6) / 5.0, 0.0, 1.0)
		cam.position = Vector3(-4.5, 3.6, 12.0).lerp(Vector3(2.2, 2.0, 16.5), t3)
		cam.look_at(Vector3(0.0, 1.5, 2.0))
		if _beat_index < 2:
			_beat_index = 2
			if _kai_anim and _kai_anim.has_animation("run_forward"):
				_kai_anim.play("run_forward")
			if bus:
				bus.show_subtitle.emit(
					"KAI VANCE",
					"So that's where the Helios Spire signals came from... I'm going in."
				)


func _on_bus_subtitle(speaker: String, line: String) -> void:
	speaker_label.text = speaker
	line_label.text = line
	sub_panel.visible = true


func _on_bus_hide_subtitle() -> void:
	sub_panel.visible = false


func _finish_cinematic() -> void:
	if _finishing:
		return
	_finishing = true
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.hide_subtitle.emit()
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.current_state = gm.GameState.PLAYING
		if gm.advance_campaign(gm.CampaignStage.INCIDENT):
			return
	get_tree().call_deferred("change_scene_to_file", RESEARCH_FACILITY_SCENE)
