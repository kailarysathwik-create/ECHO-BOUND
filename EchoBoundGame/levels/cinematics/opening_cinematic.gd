extends Node3D
## Refined Opening Cinematic: Dawn over Helios, Kai stepping out of his rooftop loft,
## Echo Signal shockwave with SFX, and seamless pullback into live skyline gameplay.

const PARKOUR_MODEL_SCENE := preload("res://entities/player/parkour_moves.glb")
const KAI_HERO_SCENE := preload("res://entities/player/kai_hero.glb")
const KAI_ALBEDO_TEX := preload("res://entities/player/kai_albedo.png")
const ParkourVfxScript := preload("res://entities/player/parkour_vfx.gd")
const VERTICAL_SLICE_SCENE := "res://levels/vertical_slice/VerticalSliceLevel.tscn"

const TOON_SHADER: String = (
	"shader_type spatial; render_mode specular_disabled;"
	+ " uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;"
	+ " uniform bool use_albedo_tex = false;"
	+ " void fragment(){ALBEDO = use_albedo_tex ? texture(albedo_tex, UV).rgb : COLOR.rgb;"
	+ " EMISSION=ALBEDO*0.14;}"
	+ " void light(){float n=dot(NORMAL,LIGHT);"
	+ " float b=n>0.55?1.0:(n>0.05?0.64:0.28);"
	+ " DIFFUSE_LIGHT+=LIGHT_COLOR*b*ATTENUATION/PI;}"
)
const OUTLINE_SHADER: String = (
	"shader_type spatial; render_mode unshaded, cull_front;"
	+ " void vertex(){VERTEX+=NORMAL*0.012;}"
	+ " void fragment(){ALBEDO=vec3(0.02,0.02,0.06);}"
)

const TOTAL_DURATION: float = 20.0

var _elapsed: float = 0.0
var _kai: Node3D
var _kai_anim: AnimationPlayer
var _last_clip: String = ""
var _pulse_ring_a: MeshInstance3D
var _pulse_ring_b: MeshInstance3D
var _pulse_triggered: bool = false
var _door_opened: bool = false
var _finishing: bool = false
var _beat_index: int = -1
var _wind_player: AudioStreamPlayer
var _flash_rect: ColorRect

@onready var cam: Camera3D = $CinematicCamera
@onready var city: Node3D = $CityGenerator
@onready var title_label: Label = $CinematicOverlay/TitleLabel
@onready var sub_panel: PanelContainer = $CinematicOverlay/SubtitlePanel
@onready var speaker_label: Label = $CinematicOverlay/SubtitlePanel/Margin/VBox/SpeakerLabel
@onready var line_label: Label = $CinematicOverlay/SubtitlePanel/Margin/VBox/LineLabel
@onready var skip_hint: Label = $CinematicOverlay/SkipHint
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
	_spawn_kai_actor()
	_setup_pulse_rings()
	_freeze_city_day_cycle_at_dawn()
	_setup_ambience_audio()
	if cam:
		cam.make_current()
	fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	sub_panel.visible = false
	title_label.text = "ECHOBOUND — DAYBREAK"
	title_label.modulate.a = 0.0
	if skip_hint:
		skip_hint.text = "[Space / Enter / Esc] Skip"


func _exit_tree() -> void:
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		if bus.show_subtitle.is_connected(_on_bus_subtitle):
			bus.show_subtitle.disconnect(_on_bus_subtitle)
		if bus.hide_subtitle.is_connected(_on_bus_hide_subtitle):
			bus.hide_subtitle.disconnect(_on_bus_hide_subtitle)
	if _wind_player and _wind_player.playing:
		_wind_player.stop()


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
		var sm := get_node_or_null("/root/SoundManager")
		if sm and sm.has_method("play_ui"):
			sm.call("play_ui", "ui", -6.0)
		_finish_cinematic()


func _process(delta: float) -> void:
	if _finishing:
		return
	_elapsed += delta

	if _elapsed < 1.1:
		fade_rect.color.a = clampf(1.0 - (_elapsed / 1.1), 0.0, 1.0)
	elif _elapsed > TOTAL_DURATION - 1.3:
		fade_rect.color.a = clampf((_elapsed - (TOTAL_DURATION - 1.3)) / 1.3, 0.0, 1.0)
	else:
		fade_rect.color.a = 0.0

	if _flash_rect and _flash_rect.color.a > 0.0:
		_flash_rect.color.a = maxf(0.0, _flash_rect.color.a - delta * 1.8)

	_update_beats_and_subtitles()
	_update_camera_rig()
	_update_kai_motion()
	_update_pulse_rings(delta)

	if _elapsed >= TOTAL_DURATION:
		_finish_cinematic()


func _setup_flash_overlay() -> void:
	var overlay := get_node_or_null("CinematicOverlay")
	if not overlay:
		return
	_flash_rect = ColorRect.new()
	_flash_rect.name = "EchoFlashRect"
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(0.24, 0.92, 1.0, 0.0)
	overlay.add_child(_flash_rect)


func _setup_ambience_audio() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var sm := get_node_or_null("/root/SoundManager")
	if not sm:
		return
	var wind_stream: AudioStream = sm.get("_streams").get("wind_loop")
	if not wind_stream:
		return
	_wind_player = AudioStreamPlayer.new()
	_wind_player.stream = wind_stream
	_wind_player.volume_db = -14.0
	add_child(_wind_player)
	_wind_player.play()


func _spawn_kai_actor() -> void:
	var use_hero: bool = KAI_HERO_SCENE != null
	_kai = (KAI_HERO_SCENE if use_hero else PARKOUR_MODEL_SCENE).instantiate() as Node3D
	if not _kai:
		return
	_kai.name = "KaiCinematicActor"
	_kai.position = Vector3(-15.2, 10.05, 20.0)
	_kai.rotation_degrees.y = 90.0
	add_child(_kai)

	var toon := ParkourVfxScript.make_shader(TOON_SHADER)
	if use_hero and KAI_ALBEDO_TEX:
		toon.set_shader_parameter("albedo_tex", KAI_ALBEDO_TEX)
		toon.set_shader_parameter("use_albedo_tex", true)
	toon.next_pass = ParkourVfxScript.make_shader(OUTLINE_SHADER)
	for mi in _kai.find_children("*", "MeshInstance3D", true, false):
		if mi is MeshInstance3D:
			(mi as MeshInstance3D).material_override = toon

	var anim_src := PARKOUR_MODEL_SCENE.instantiate()
	var sap := anim_src.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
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
			if aname in ["idle", "idle_relaxed", "run", "emote_stretch", "emote_look"]:
				dup.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(aname, dup)
		_kai_anim.add_animation_library("", lib)
	else:
		_kai_anim = _kai.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	anim_src.free()
	_play_clip("idle", 1.0)


func _setup_pulse_rings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_pulse_ring_a = _make_ring("EchoPulseA", 0.85, 1.0, Color(0.24, 0.94, 1.0, 0.0))
	_pulse_ring_b = _make_ring("EchoPulseB", 0.65, 0.72, Color(0.9, 0.98, 1.0, 0.0))


func _make_ring(n: String, inner_r: float, outer_r: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var torus := TorusMesh.new()
	torus.inner_radius = inner_r
	torus.outer_radius = outer_r
	mi.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mi.material_override = mat
	mi.visible = false
	add_child(mi)
	return mi


func _freeze_city_day_cycle_at_dawn() -> void:
	if not city:
		return
	var cycle := city.get_node_or_null("DayNightCycle")
	if cycle:
		cycle.set("paused_cycle", true)
		cycle.set("time_hours", 6.38)
		if cycle.has_method("_apply_cycle"):
			cycle.call("_apply_cycle", true)


func _play_clip(clip_name: String, spd: float = 1.0) -> void:
	if not _kai_anim or not _kai_anim.has_animation(clip_name):
		return
	if _last_clip != clip_name:
		_last_clip = clip_name
		_kai_anim.play(clip_name, 0.22)
	_kai_anim.speed_scale = spd


func _update_beats_and_subtitles() -> void:
	var bus := get_node_or_null("/root/EventBus")
	var sm := get_node_or_null("/root/SoundManager")
	if _elapsed < 5.4:
		var u: float = clampf(_elapsed / 5.0, 0.0, 1.0)
		title_label.modulate.a = sin(u * PI)
		title_label.scale = Vector2.ONE * lerpf(0.94, 1.03, u)
		if _beat_index != 0:
			_beat_index = 0
			_set_speaker("COURIER DISPATCH", Color(1.0, 0.78, 0.24))
			if bus:
				bus.show_subtitle.emit(
					"Strange readings are climbing off the Halo Spire. All street lifts are locked.",
					5.0
				)
	elif _elapsed < 11.2:
		title_label.modulate.a = 0.0
		if not _door_opened:
			_door_opened = true
			var sh := city.find_child("Safehouse", true, false) if city else null
			if sh and sh.has_method("set_door_open"):
				sh.call("set_door_open", true)
		if _beat_index != 1:
			_beat_index = 1
			_set_speaker("KAI VANCE", Color(1.0, 0.88, 0.16))
			if bus:
				bus.show_subtitle.emit(
					"Locked down again... Good thing the rooftops don't care about clearance.",
					5.4
				)
	elif _elapsed < 16.6:
		title_label.modulate.a = 0.0
		if _beat_index != 2:
			_beat_index = 2
			_set_speaker("ECHO SIGNAL", Color(0.24, 0.92, 1.0))
			if sm and sm.has_method("play_sfx"):
				sm.call("play_sfx", "echo", -4.0)
			if bus:
				bus.show_subtitle.emit(
					"Stay above the patrols, Kai. Follow the beacons toward the Spire.",
					5.2
				)
	else:
		title_label.modulate.a = 0.0
		if _beat_index != 3:
			_beat_index = 3
			_set_speaker("KAI VANCE", Color(1.0, 0.88, 0.16))
			if bus:
				bus.show_subtitle.emit("Signal locked. Let's move.", 3.2)


func _set_speaker(label_text: String, accent: Color) -> void:
	if speaker_label:
		speaker_label.text = label_text
		speaker_label.modulate = accent


func _on_bus_subtitle(text: String, _duration: float) -> void:
	if line_label and sub_panel:
		line_label.text = text
		sub_panel.visible = not text.is_empty()


func _on_bus_hide_subtitle() -> void:
	if sub_panel:
		sub_panel.visible = false


func _update_camera_rig() -> void:
	if not cam:
		return
	var sway := Vector3(sin(_elapsed * 0.9) * 0.08, cos(_elapsed * 0.7) * 0.05, 0.0)
	if _elapsed < 5.4:
		var u: float = smoothstep(0.0, 5.4, _elapsed)
		cam.global_position = Vector3(-48.0, 82.0, 66.0).lerp(Vector3(-8.5, 32.0, 20.0), u) + sway
		cam.look_at(Vector3(26.0, 74.0, -28.0).lerp(Vector3(-14.0, 12.8, 20.0), u), Vector3.UP)
		cam.fov = lerpf(56.0, 62.0, u)
	elif _elapsed < 11.2:
		var u: float = smoothstep(5.4, 11.2, _elapsed)
		cam.global_position = Vector3(-8.2, 12.1, 24.4).lerp(Vector3(-9.6, 11.6, 22.8), u) + sway
		cam.look_at(Vector3(-15.0, 11.2, 20.0).lerp(Vector3(-11.8, 11.1, 20.0), u), Vector3.UP)
		cam.fov = lerpf(58.0, 52.0, u)
	elif _elapsed < 16.6:
		var u: float = smoothstep(11.2, 16.6, _elapsed)
		var shake := Vector3.ZERO
		if _elapsed > 11.6 and _elapsed < 12.6:
			shake = Vector3(sin(_elapsed * 42.0), cos(_elapsed * 37.0), 0.0) * 0.08
		cam.global_position = (
			Vector3(-13.6, 12.6, 25.0).lerp(Vector3(-12.4, 12.4, 24.4), u) + shake
		)
		cam.look_at(Vector3(-10.4, 11.3, 19.6).lerp(Vector3(14.0, 20.0, -20.0), u), Vector3.UP)
		cam.fov = lerpf(56.0, 66.0, u)
	else:
		var u: float = smoothstep(16.6, TOTAL_DURATION, _elapsed)
		cam.global_position = Vector3(-10.0, 12.3, 22.2).lerp(Vector3(-13.4, 13.4, 24.8), u)
		cam.look_at(Vector3(-8.0, 11.6, 19.2), Vector3.UP)
		cam.fov = lerpf(64.0, 74.0, u)


func _update_kai_motion() -> void:
	if not _kai:
		return
	if _elapsed < 5.4:
		_kai.global_position = Vector3(-15.2, 10.05, 20.0)
		_kai.rotation_degrees.y = 90.0
		_play_clip("idle", 1.0)
	elif _elapsed < 10.6:
		var u: float = smoothstep(5.6, 10.4, _elapsed)
		_kai.global_position = Vector3(-15.2, 10.05, 20.0).lerp(Vector3(-11.6, 10.05, 20.0), u)
		_kai.rotation_degrees.y = 90.0
		_play_clip("run" if u < 0.96 else "idle_relaxed", 0.58)
	elif _elapsed < 14.0:
		_kai.global_position = Vector3(-11.6, 10.05, 20.0)
		_kai.rotation_degrees.y = lerpf(90.0, 145.0, smoothstep(10.6, 12.2, _elapsed))
		_play_clip("emote_stretch" if _elapsed < 12.6 else "emote_look", 0.95)
	else:
		_kai.global_position = Vector3(-11.6, 10.05, 20.0)
		_kai.rotation_degrees.y = lerpf(145.0, 90.0, smoothstep(16.2, 18.0, _elapsed))
		_play_clip("emote_look" if _elapsed < 16.2 else "idle", 1.0)


func _update_pulse_rings(delta: float) -> void:
	if not _pulse_ring_a or not _pulse_ring_b:
		return
	if _elapsed >= 11.6 and not _pulse_triggered:
		_pulse_triggered = true
		if _flash_rect:
			_flash_rect.color.a = 0.24
		for ring: MeshInstance3D in [_pulse_ring_a, _pulse_ring_b]:
			ring.visible = true
			ring.global_position = Vector3(-11.6, 11.2, 20.0)
			ring.scale = Vector3.ONE * 0.4
	for idx in 2:
		var ring: MeshInstance3D = _pulse_ring_a if idx == 0 else _pulse_ring_b
		if not ring.visible:
			continue
		ring.scale += Vector3.ONE * delta * (5.6 if idx == 0 else 8.2)
		var mat := ring.material_override as StandardMaterial3D
		if mat:
			var max_r: float = 11.0 if idx == 0 else 8.0
			var fade: float = clampf(1.0 - (ring.scale.x / max_r), 0.0, 1.0)
			mat.albedo_color.a = fade * (0.76 if idx == 0 else 0.52)
			if fade <= 0.02:
				ring.visible = false


func _finish_cinematic() -> void:
	if _finishing:
		return
	_finishing = true
	var gm := get_node_or_null("/root/GameManager")
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.hide_subtitle.emit()
	if gm and gm.advance_campaign(gm.CampaignStage.OPENING):
		return
	if gm:
		gm.current_state = gm.GameState.PLAYING
		gm.pending_restore_save = false
		if DisplayServer.get_name() != "headless":
			gm.save_progress(
				VERTICAL_SLICE_SCENE, Vector3(10.0, 0.1, -26.0), 20.0, PackedInt32Array()
			)
	var tree := get_tree()
	if tree:
		tree.call_deferred("change_scene_to_file", VERTICAL_SLICE_SCENE)
