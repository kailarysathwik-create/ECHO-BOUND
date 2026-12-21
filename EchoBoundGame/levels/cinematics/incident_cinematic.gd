extends Node3D
## Refined Sector-07 Incident Cinematic: hero Kai rig, overhead containment trusses,
## breach lighting shift, sparks VFX, dual shockwave rings, SFX, and dynamic camera choreography.

const CelLib := preload("res://materials/cel_material_library.gd")
const ECHO_CORE_SCENE := preload("res://assets/facility/echo_core.glb")
const FACILITY_BOT_SCENE := preload("res://assets/characters/facility_bot.glb")
const KIOSK_SCENE := preload("res://assets/city/cyber_kiosk.glb")
const PARKOUR_MODEL_SCENE := preload("res://entities/player/parkour_moves.glb")
const KAI_HERO_SCENE := preload("res://entities/player/kai_hero.glb")
const KAI_ALBEDO_TEX := preload("res://entities/player/kai_albedo.png")
const ParkourVfxScript := preload("res://entities/player/parkour_vfx.gd")
const RESEARCH_FACILITY_SCENE := "res://levels/facility/ResearchFacility.tscn"

const TOON_SHADER: String = (
	"shader_type spatial; render_mode specular_disabled;"
	+ " uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;"
	+ " uniform bool use_albedo_tex = false;"
	+ " void fragment(){ALBEDO = use_albedo_tex ? texture(albedo_tex, UV).rgb : COLOR.rgb;"
	+ " EMISSION=ALBEDO*0.16;}"
	+ " void light(){float n=dot(NORMAL,LIGHT);"
	+ " float b=n>0.5?1.0:(n>0.05?0.62:0.28);"
	+ " DIFFUSE_LIGHT+=LIGHT_COLOR*b*ATTENUATION/PI;}"
)
const OUTLINE_SHADER: String = (
	"shader_type spatial; render_mode unshaded, cull_front;"
	+ " void vertex(){VERTEX+=NORMAL*0.012;}"
	+ " void fragment(){ALBEDO=vec3(0.02,0.02,0.06);}"
)

const TOTAL_DURATION: float = 16.5

var _elapsed: float = 0.0
var _finishing: bool = false
var _beat_index: int = -1
var _core: Node3D
var _core_light: OmniLight3D
var _bots: Array[Node3D] = []
var _truss_strips: Array[StandardMaterial3D] = []
var _kai: Node3D
var _kai_anim: AnimationPlayer
var _shock_ring_a: MeshInstance3D
var _shock_ring_b: MeshInstance3D
var _shock_fired: bool = false
var _flash_rect: ColorRect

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

	_setup_flash_overlay()
	_build_chamber_set()
	if cam:
		cam.make_current()
	fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	sub_panel.visible = false
	title_label.text = "SECTOR-07 INCIDENT"
	title_label.modulate.a = 0.0


func _exit_tree() -> void:
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		if bus.show_subtitle.is_connected(_on_bus_subtitle):
			bus.show_subtitle.disconnect(_on_bus_subtitle)
		if bus.hide_subtitle.is_connected(_on_bus_hide_subtitle):
			bus.hide_subtitle.disconnect(_on_bus_hide_subtitle)


func _unhandled_input(event: InputEvent) -> void:
	if _finishing or _elapsed < 0.8:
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
	elif _elapsed > TOTAL_DURATION - 1.2:
		fade_rect.color.a = clampf((_elapsed - (TOTAL_DURATION - 1.2)) / 1.2, 0.0, 1.0)
	else:
		fade_rect.color.a = 0.0
	if _flash_rect and _flash_rect.color.a > 0.0:
		_flash_rect.color.a = maxf(0.0, _flash_rect.color.a - delta * 2.0)

	_animate_chamber(delta)
	_update_camera_and_beats()

	if _elapsed >= TOTAL_DURATION:
		_finish_cinematic()


func _setup_flash_overlay() -> void:
	var overlay := get_node_or_null("CinematicOverlay")
	if not overlay:
		return
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1.0, 0.24, 0.62, 0.0)
	overlay.add_child(_flash_rect)


func _build_chamber_set() -> void:
	var floor_mi := _add_box(
		Vector3(36.0, 0.8, 44.0), Vector3(0.0, -0.4, 0.0), Color(0.14, 0.17, 0.24)
	)
	floor_mi.name = "ChamberFloor"

	var plinth_mesh := CylinderMesh.new()
	plinth_mesh.top_radius = 4.2
	plinth_mesh.bottom_radius = 5.0
	plinth_mesh.height = 1.2
	plinth_mesh.radial_segments = 10
	var plinth := MeshInstance3D.new()
	plinth.mesh = plinth_mesh
	plinth.position = Vector3(0.0, 0.6, 0.0)
	chamber_root.add_child(plinth)
	CelLib.apply_sculta_cel(plinth, Color(0.22, 0.26, 0.34), 0.4)

	# Structural columns & overhead ceiling trusses with breach warning strips
	for tz: float in [-12.0, -4.0, 4.0, 12.0]:
		_add_box(Vector3(21.0, 0.9, 1.0), Vector3(0.0, 9.6, tz), Color(0.18, 0.21, 0.28))
		var strip_mat := StandardMaterial3D.new()
		strip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		strip_mat.albedo_color = Color(0.2, 0.9, 1.0)
		strip_mat.emission_enabled = true
		strip_mat.emission = Color(0.2, 0.9, 1.0)
		strip_mat.emission_energy_multiplier = 2.0
		_truss_strips.append(strip_mat)
		var s_mi := MeshInstance3D.new()
		var s_bm := BoxMesh.new()
		s_bm.size = Vector3(17.0, 0.16, 0.24)
		s_mi.mesh = s_bm
		s_mi.position = Vector3(0.0, 9.1, tz)
		s_mi.material_override = strip_mat
		chamber_root.add_child(s_mi)

	_core = ECHO_CORE_SCENE.instantiate() as Node3D
	_core.name = "IncidentEchoCore"
	_core.position = Vector3(0.0, 3.1, 0.0)
	chamber_root.add_child(_core)
	CelLib.apply_sculta_cel(_core, Color(0.24, 0.94, 1.0), 3.0)

	_core_light = OmniLight3D.new()
	_core_light.position = Vector3(0.0, 3.6, 0.0)
	_core_light.light_color = Color(0.24, 0.92, 1.0)
	_core_light.light_energy = 2.4
	_core_light.omni_range = 24.0
	chamber_root.add_child(_core_light)

	for side_x: float in [-10.0, 10.0]:
		_add_box(Vector3(1.2, 11.0, 42.0), Vector3(side_x, 5.5, 0.0), Color(0.2, 0.24, 0.32))
		for pz: float in [-12.0, -4.0, 4.0, 12.0]:
			_add_box(Vector3(1.6, 10.4, 1.4), Vector3(side_x * 0.88, 5.2, pz), Color(0.16, 0.19, 0.26))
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

	_spawn_hero_kai()
	_shock_ring_a = _make_shock_ring(1.6, 1.9, Color(1.0, 0.22, 0.62))
	_shock_ring_b = _make_shock_ring(1.2, 1.4, Color(0.24, 0.94, 1.0))
	_spawn_core_sparks()


func _add_box(sz: Vector3, pos: Vector3, tint: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	chamber_root.add_child(mi)
	CelLib.apply_sculta_cel(mi, tint, 0.25)
	return mi


func _make_shock_ring(inner_r: float, outer_r: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = inner_r
	torus.outer_radius = outer_r
	mi.mesh = torus
	mi.position = Vector3(0.0, 2.9, 0.0)
	mi.visible = false
	chamber_root.add_child(mi)
	CelLib.apply_sculta_cel(mi, col, 4.0)
	return mi


func _spawn_core_sparks() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := GPUParticles3D.new()
	p.position = Vector3(0.0, 2.2, 0.0)
	p.amount = 48
	p.lifetime = 2.6
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 2.8
	pm.direction = Vector3.UP
	pm.spread = 35.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.2
	pm.gravity = Vector3.ZERO
	p.process_material = pm
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 0.12)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.45, 0.94, 1.0)
	bm.material = mat
	p.draw_pass_1 = bm
	chamber_root.add_child(p)


func _spawn_hero_kai() -> void:
	var use_hero: bool = KAI_HERO_SCENE != null
	_kai = (KAI_HERO_SCENE if use_hero else PARKOUR_MODEL_SCENE).instantiate() as Node3D
	_kai.position = Vector3(0.0, 0.0, 13.5)
	_kai.rotation.y = PI
	chamber_root.add_child(_kai)

	var toon := ParkourVfxScript.make_shader(TOON_SHADER)
	if use_hero and KAI_ALBEDO_TEX:
		toon.set_shader_parameter("albedo_tex", KAI_ALBEDO_TEX)
		toon.set_shader_parameter("use_albedo_tex", true)
	toon.next_pass = ParkourVfxScript.make_shader(OUTLINE_SHADER)
	for mi in _kai.find_children("*", "MeshInstance3D", true, false):
		if mi is MeshInstance3D:
			(mi as MeshInstance3D).material_override = toon

	var src := PARKOUR_MODEL_SCENE.instantiate()
	var sap := src.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	if use_hero:
		var skel := _kai.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		_kai_anim = AnimationPlayer.new()
		_kai.add_child(_kai_anim)
		var spath := str(_kai.get_path_to(skel))
		var lib := AnimationLibrary.new()
		for aname: String in sap.get_animation_list():
			var dup := sap.get_animation(aname).duplicate(true) as Animation
			for ti in dup.get_track_count():
				var pstr := str(dup.track_get_path(ti))
				var ci := pstr.find(":")
				if ci != -1:
					dup.track_set_path(ti, NodePath(spath + pstr.substr(ci)))
			if aname in ["idle", "run", "emote_look"]:
				dup.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(aname, dup)
		_kai_anim.add_animation_library("", lib)
	else:
		_kai_anim = _kai.find_child("AnimationPlayer", true, false) as AnimationPlayer
	src.free()
	if _kai_anim and _kai_anim.has_animation("emote_look"):
		_kai_anim.play("emote_look", 0.2)


func _animate_chamber(delta: float) -> void:
	var surge: bool = _elapsed >= 5.2
	if _core:
		_core.rotation.y += delta * (4.8 if surge else 1.2)
		_core.position.y = 3.1 + sin(_elapsed * (6.2 if surge else 2.1)) * (0.36 if surge else 0.14)
	if _core_light:
		if surge:
			var pulse: float = 0.5 + 0.5 * sin(_elapsed * 12.0)
			var c := Color(1.0, 0.22, 0.56).lerp(Color(0.24, 0.94, 1.0), pulse)
			_core_light.light_color = c
			_core_light.light_energy = 3.8 + pulse * 2.4
			for smat: StandardMaterial3D in _truss_strips:
				smat.albedo_color = c
				smat.emission = c
		else:
			_core_light.light_color = Color(0.24, 0.94, 1.0)

	for bi in _bots.size():
		var bot := _bots[bi]
		var ang: float = float(bot.get_meta("ang", 0.0)) + _elapsed * (0.95 if surge else 0.5)
		var rad: float = 7.6 if surge else 6.4
		bot.position = Vector3(cos(ang) * rad, sin(_elapsed * 3.0 + bi) * 0.08, sin(ang) * rad)
		bot.rotation.y = -ang + PI * 0.5

	if _elapsed >= 5.3 and not _shock_fired:
		_shock_fired = true
		if _flash_rect:
			_flash_rect.color.a = 0.34
		var sm := get_node_or_null("/root/SoundManager")
		if sm and sm.has_method("play_sfx"):
			sm.call("play_sfx", "alert", -3.0)
			sm.call("play_sfx", "hit", -4.0)
		for idx in 2:
			var ring: MeshInstance3D = _shock_ring_a if idx == 0 else _shock_ring_b
			ring.visible = true
			ring.scale = Vector3.ONE * 0.4
			var tw := create_tween().set_parallel(true)
			tw.tween_property(ring, "scale", Vector3.ONE * (9.0 if idx == 0 else 6.5), 1.15)
			tw.chain().tween_callback(func() -> void: ring.visible = false)


func _update_camera_and_beats() -> void:
	var bus := get_node_or_null("/root/EventBus")
	if _elapsed < 5.2:
		var t: float = smoothstep(0.0, 5.2, _elapsed)
		cam.position = Vector3(11.5, 7.2, 16.5).lerp(Vector3(6.2, 4.4, 9.6), t)
		cam.look_at(Vector3(0.0, 2.9, 0.0))
		cam.fov = lerpf(58.0, 62.0, t)
		title_label.modulate.a = sin(clampf((_elapsed - 0.5) / 3.8, 0.0, 1.0) * PI)
		if _beat_index < 0:
			_beat_index = 0
			if bus:
				bus.show_subtitle.emit(
					"DR. LENA HART (RECORDING)",
					"Core harmonics were stabilizing at forty percent... wait. Something's spiking!"
				)
	elif _elapsed < 10.8:
		var t2: float = smoothstep(5.2, 10.8, _elapsed)
		var decay: float = clampf(1.0 - (_elapsed - 5.2) / 3.2, 0.25, 1.0)
		var shake := Vector3(sin(_elapsed * 39.0), cos(_elapsed * 43.0), 0.0) * 0.14 * decay
		cam.position = Vector3(6.2, 4.4, 9.6).lerp(Vector3(-4.8, 3.6, 12.2), t2) + shake
		cam.look_at(Vector3(0.0, 2.8, 0.5))
		cam.fov = lerpf(62.0, 68.0, t2)
		if _beat_index < 1:
			_beat_index = 1
			if _core:
				CelLib.apply_sculta_cel(_core, Color(1.0, 0.24, 0.64), 4.2)
			if _kai_anim and _kai_anim.has_animation("emote_stretch"):
				_kai_anim.play("emote_stretch", 0.18)
			if bus:
				bus.show_subtitle.emit(
					"FACILITY ALERT",
					"Containment breach in Sub-Level 07. Resonance critical across all decks!"
				)
	else:
		var t3: float = smoothstep(10.8, 16.0, _elapsed)
		cam.position = Vector3(-4.8, 3.6, 12.2).lerp(Vector3(2.4, 2.1, 16.8), t3)
		cam.look_at(Vector3(0.0, 1.6, 2.0))
		cam.fov = lerpf(68.0, 60.0, t3)
		if _kai:
			_kai.position.z = lerpf(13.5, 9.5, t3)
		if _beat_index < 2:
			_beat_index = 2
			if _kai_anim and _kai_anim.has_animation("run"):
				_kai_anim.play("run", 0.2)
			if bus:
				bus.show_subtitle.emit(
					"KAI VANCE",
					"So that's where those blue signals came from... I'm going in."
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
