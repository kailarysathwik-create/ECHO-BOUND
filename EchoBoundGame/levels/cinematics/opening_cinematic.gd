extends Node3D
## PHASE D Opening Cinematic — Dawn over Helios, Kai stepping out of Kai's Den,
## Echo Signal Transmission, and seamless transition into VerticalSliceLevel gameplay.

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

const TOTAL_DURATION: float = 22.0

var _elapsed: float = 0.0
var _kai: Node3D
var _kai_anim: AnimationPlayer
var _last_clip: String = ""
var _pulse_ring: MeshInstance3D
var _pulse_triggered: bool = false
var _finishing: bool = false
var _beat_index: int = -1

@onready var cam: Camera3D = $CinematicCamera
@onready var city: Node3D = $CityGenerator
@onready var top_bar: ColorRect = $CinematicOverlay/TopBar
@onready var bot_bar: ColorRect = $CinematicOverlay/BotBar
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

	_spawn_kai_actor()
	_setup_pulse_ring()
	_freeze_city_day_cycle_at_dawn()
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
	if _finishing or _elapsed < 1.2:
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

	# Fade in during first 1.2s, start fade out near 20.8s
	if _elapsed < 1.2:
		fade_rect.color.a = clampf(1.0 - (_elapsed / 1.2), 0.0, 1.0)
	elif _elapsed > 20.6:
		fade_rect.color.a = clampf((_elapsed - 20.6) / 1.4, 0.0, 1.0)
	else:
		fade_rect.color.a = 0.0

	_update_beats_and_subtitles()
	_update_camera_rig()
	_update_kai_motion(delta)
	_update_pulse_ring(delta)

	if _elapsed >= TOTAL_DURATION:
		_finish_cinematic()


func _spawn_kai_actor() -> void:
	var use_hero: bool = KAI_HERO_SCENE != null
	_kai = (KAI_HERO_SCENE if use_hero else PARKOUR_MODEL_SCENE).instantiate() as Node3D
	if not _kai:
		return
	_kai.name = "KaiCinematicActor"
	_kai.position = Vector3(-22.4, 10.05, 20.0)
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

	if use_hero:
		var skel := _kai.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		_kai_anim = AnimationPlayer.new()
		_kai.add_child(_kai_anim)
		var spath := str(_kai.get_path_to(skel))
		var src := PARKOUR_MODEL_SCENE.instantiate()
		var sap := src.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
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
		src.free()
		_play_clip("idle", 1.0)
	else:
		var anims := _kai.find_children("*", "AnimationPlayer", true, false)
		if not anims.is_empty():
			_kai_anim = anims[0] as AnimationPlayer
			for n: String in ["idle", "idle_relaxed", "run", "emote_stretch", "emote_look"]:
				if _kai_anim.has_animation(n):
					_kai_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
			_play_clip("idle", 1.0)


func _setup_pulse_ring() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_pulse_ring = MeshInstance3D.new()
	_pulse_ring.name = "EchoSignalPulse"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 0.96
	_pulse_ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.24, 0.94, 1.0, 0.0)
	_pulse_ring.material_override = mat
	_pulse_ring.visible = false
	add_child(_pulse_ring)


func _freeze_city_day_cycle_at_dawn() -> void:
	if not city:
		return
	var cycle := city.get_node_or_null("DayNightCycle")
	if cycle:
		cycle.set("paused_cycle", true)
		cycle.set("time_hours", 6.42)
		if cycle.has_method("_apply_cycle"):
			cycle.call("_apply_cycle", true)


func _play_clip(clip_name: String, spd: float = 1.0) -> void:
	if not _kai_anim or not _kai_anim.has_animation(clip_name):
		return
	if _last_clip != clip_name:
		_last_clip = clip_name
		_kai_anim.play(clip_name, 0.18)
	_kai_anim.speed_scale = spd


func _update_beats_and_subtitles() -> void:
	var bus := get_node_or_null("/root/EventBus")
	if _elapsed < 5.8:
		var t_alpha: float = clampf(sin(clampf(_elapsed / 5.4, 0.0, 1.0) * PI), 0.0, 1.0)
		title_label.modulate.a = t_alpha
		if _beat_index != 0:
			_beat_index = 0
			speaker_label.text = "COURIER DISPATCH — HELIOS GRID"
			if bus:
				bus.show_subtitle.emit(
					"06:25 Dawn. Anomalous pulses rising from the Halo Spire. Elevators locked down.",
					5.4
				)
	elif _elapsed < 12.2:
		title_label.modulate.a = 0.0
		if _beat_index != 1:
			_beat_index = 1
			speaker_label.text = "KAI VANCE"
			if bus:
				bus.show_subtitle.emit(
					"Locked down again... Good thing rooftops don't need security clearance.",
					5.8
				)
	elif _elapsed < 18.2:
		title_label.modulate.a = 0.0
		if _beat_index != 2:
			_beat_index = 2
			speaker_label.text = "UNKNOWN ECHO SIGNAL"
			if bus:
				bus.show_subtitle.emit(
					"...Kai. Stay above the street patrols. Trace the Skyline Beacons east.",
					5.6
				)
	else:
		title_label.modulate.a = 0.0
		if _beat_index != 3:
			_beat_index = 3
			speaker_label.text = "KAI VANCE"
			if bus:
				bus.show_subtitle.emit("Signal locked. Time to move.", 3.4)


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
	if _elapsed < 5.8:
		var u: float = smoothstep(0.0, 5.8, _elapsed)
		cam.global_position = Vector3(-44.0, 88.0, 62.0).lerp(Vector3(-8.0, 36.0, 18.0), u)
		cam.look_at(Vector3(30.0, 92.0, -30.0).lerp(Vector3(-18.0, 13.0, 20.0), u), Vector3.UP)
		cam.fov = lerpf(58.0, 62.0, u)
	elif _elapsed < 12.2:
		var u: float = smoothstep(5.8, 12.2, _elapsed)
		cam.global_position = Vector3(-13.8, 12.1, 24.4).lerp(Vector3(-15.2, 11.7, 22.8), u)
		cam.look_at(Vector3(-21.2, 11.1, 20.0).lerp(Vector3(-18.2, 11.1, 20.0), u), Vector3.UP)
		cam.fov = lerpf(62.0, 56.0, u)
	elif _elapsed < 18.2:
		var u: float = smoothstep(12.2, 18.2, _elapsed)
		cam.global_position = Vector3(-16.2, 11.8, 23.2).lerp(Vector3(-20.4, 11.9, 22.5), u)
		cam.look_at(Vector3(-16.5, 11.3, 18.5).lerp(Vector3(8.0, 24.0, -18.0), u), Vector3.UP)
		cam.fov = lerpf(56.0, 64.0, u)
	else:
		var u: float = smoothstep(18.2, TOTAL_DURATION, _elapsed)
		cam.global_position = Vector3(-21.4, 12.2, 20.4).lerp(Vector3(-18.0, 12.3, 25.2), u)
		cam.look_at(Vector3(-16.0, 11.6, 19.6), Vector3.UP)
		cam.fov = lerpf(64.0, 74.0, u)


func _update_kai_motion(_delta: float) -> void:
	if not _kai:
		return
	if _elapsed < 5.8:
		_kai.global_position = Vector3(-22.4, 10.05, 20.0)
		_kai.rotation_degrees.y = 90.0
		_play_clip("idle", 1.0)
	elif _elapsed < 11.4:
		var u: float = smoothstep(6.2, 11.2, _elapsed)
		_kai.global_position = Vector3(-22.4, 10.05, 20.0).lerp(Vector3(-18.0, 10.05, 20.0), u)
		_kai.rotation_degrees.y = 90.0
		_play_clip("run" if u < 0.98 else "idle_relaxed", 0.56)
	elif _elapsed < 14.5:
		_kai.global_position = Vector3(-18.0, 10.05, 20.0)
		_kai.rotation_degrees.y = lerpf(90.0, 145.0, smoothstep(11.4, 13.0, _elapsed))
		_play_clip("emote_stretch" if _elapsed < 13.5 else "emote_look", 0.95)
	else:
		_kai.global_position = Vector3(-18.0, 10.05, 20.0)
		_kai.rotation_degrees.y = lerpf(145.0, 90.0, smoothstep(17.5, 19.5, _elapsed))
		_play_clip("emote_look" if _elapsed < 17.5 else "idle", 1.0)


func _update_pulse_ring(delta: float) -> void:
	if not _pulse_ring:
		return
	if _elapsed >= 12.6 and not _pulse_triggered:
		_pulse_triggered = true
		_pulse_ring.visible = true
		_pulse_ring.global_position = Vector3(-18.0, 11.2, 20.0)
		_pulse_ring.scale = Vector3.ONE * 0.4
	if _pulse_ring.visible:
		_pulse_ring.scale += Vector3.ONE * delta * 5.2
		var mat := _pulse_ring.material_override as StandardMaterial3D
		if mat:
			var fade: float = clampf(1.0 - (_pulse_ring.scale.x / 10.0), 0.0, 1.0)
			mat.albedo_color.a = fade * 0.72
			if fade <= 0.02:
				_pulse_ring.visible = false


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
