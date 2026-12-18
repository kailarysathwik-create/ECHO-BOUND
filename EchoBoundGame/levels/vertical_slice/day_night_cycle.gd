class_name DayNightCycle
extends Node
## Dynamic 24-hour Sunrise -> Dawn -> Morning -> Afternoon -> Evening -> Sunset -> Night controller.
## Updates sky, sun/moon orbit, ambient fog, window lights, streetlamps, and plaza pools.

const PHASE_KEYS: Array = [
	[
		0.0, Color(0.03, 0.04, 0.12), Color(0.08, 0.15, 0.32), Color(0.02, 0.02, 0.06),
		Color(0.15, 0.20, 0.38), 0.52, Color(0.06, 0.10, 0.22),
		Color(0.45, 0.62, 1.0), 0.42, 0.52, 1.0,
	],
	[
		5.2, Color(0.09, 0.10, 0.28), Color(0.88, 0.42, 0.26), Color(0.06, 0.05, 0.10),
		Color(0.36, 0.32, 0.52), 0.60, Color(0.75, 0.42, 0.30),
		Color(1.0, 0.62, 0.38), 1.35, 0.42, 0.60,
	],
	[
		6.8, Color(0.14, 0.24, 0.50), Color(0.98, 0.60, 0.34), Color(0.08, 0.08, 0.14),
		Color(0.48, 0.46, 0.66), 0.72, Color(0.90, 0.62, 0.42),
		Color(1.0, 0.80, 0.56), 2.35, 0.32, 0.15,
	],
	[
		10.0, Color(0.18, 0.48, 0.86), Color(0.66, 0.84, 0.98), Color(0.14, 0.16, 0.20),
		Color(0.62, 0.74, 0.90), 0.78, Color(0.68, 0.82, 0.94),
		Color(1.0, 0.96, 0.88), 2.75, 0.26, 0.0,
	],
	[
		14.8, Color(0.16, 0.44, 0.84), Color(0.74, 0.84, 0.94), Color(0.14, 0.15, 0.19),
		Color(0.64, 0.72, 0.86), 0.78, Color(0.74, 0.82, 0.90),
		Color(1.0, 0.94, 0.84), 2.70, 0.28, 0.0,
	],
	[
		18.0, Color(0.20, 0.18, 0.46), Color(0.98, 0.52, 0.28), Color(0.10, 0.08, 0.14),
		Color(0.54, 0.42, 0.58), 0.66, Color(0.92, 0.52, 0.34),
		Color(1.0, 0.66, 0.36), 1.90, 0.40, 0.38,
	],
	[
		19.8, Color(0.10, 0.08, 0.24), Color(0.88, 0.26, 0.38), Color(0.05, 0.04, 0.10),
		Color(0.32, 0.24, 0.48), 0.55, Color(0.62, 0.24, 0.36),
		Color(0.96, 0.44, 0.34), 0.90, 0.48, 0.82,
	],
	[
		21.5, Color(0.03, 0.04, 0.12), Color(0.08, 0.15, 0.32), Color(0.02, 0.02, 0.06),
		Color(0.15, 0.20, 0.38), 0.52, Color(0.06, 0.10, 0.22),
		Color(0.45, 0.62, 1.0), 0.42, 0.52, 1.0,
	],
	[
		24.0, Color(0.03, 0.04, 0.12), Color(0.08, 0.15, 0.32), Color(0.02, 0.02, 0.06),
		Color(0.15, 0.20, 0.38), 0.52, Color(0.06, 0.10, 0.22),
		Color(0.45, 0.62, 1.0), 0.42, 0.52, 1.0,
	],
]

@export var start_hour: float = 6.5
@export var cycle_seconds: float = 900.0
@export var paused_cycle: bool = false

var time_hours: float = 6.5
var night_factor: float = 0.0

var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _city_mat: ShaderMaterial
var _cloud_mat: ShaderMaterial
var _cloud_root: Node3D
var _clouds: Array[Node3D] = []
var _cloud_parts: Array[MeshInstance3D] = []
var _windows: Array[MeshInstance3D] = []
var _lamps: Array[MeshInstance3D] = []
var _plaza_lights: Array[OmniLight3D] = []
var _last_emissive_step: float = -1.0


func _ready() -> void:
	add_to_group(&"day_night_cycle")
	time_hours = fmod(start_hour, 24.0)
	_build_sky_clouds()


func configure(
	sun: DirectionalLight3D,
	fill: DirectionalLight3D,
	world_env: WorldEnvironment,
	city_mat: ShaderMaterial,
) -> void:
	_sun = sun
	_fill = fill
	_city_mat = city_mat
	if world_env and world_env.environment:
		_env = world_env.environment
		if _env.sky and _env.sky.sky_material is ProceduralSkyMaterial:
			_sky_mat = _env.sky.sky_material as ProceduralSkyMaterial
	_apply_cycle(true)


func register_visuals(
	windows: Array[MeshInstance3D],
	lamps: Array[MeshInstance3D],
	plaza_lights: Array[OmniLight3D],
) -> void:
	_windows = windows
	_lamps = lamps
	_plaza_lights = plaza_lights
	_apply_cycle(true)


func advance_hours(delta_h: float) -> void:
	time_hours = fposmod(time_hours + delta_h, 24.0)
	_apply_cycle(true)


func get_night_factor() -> float:
	return night_factor


func get_phase_name() -> String:
	var h: float = time_hours
	var phase: String = "NIGHT"
	if h < 4.5:
		phase = "NIGHT"
	elif h < 6.0:
		phase = "SUNRISE"
	elif h < 8.0:
		phase = "DAWN"
	elif h < 12.0:
		phase = "MORNING"
	elif h < 16.5:
		phase = "AFTERNOON"
	elif h < 18.8:
		phase = "EVENING"
	elif h < 20.6:
		phase = "SUNSET"
	return phase


func get_clock_text() -> String:
	var hh: int = int(floor(time_hours)) % 24
	var mm: int = int(floor((time_hours - floor(time_hours)) * 60.0)) % 60
	return "%s %02d:%02d" % [get_phase_name(), hh, mm]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pk_time_skip"):
		advance_hours(2.5)


func _process(delta: float) -> void:
	if not paused_cycle and cycle_seconds > 0.1:
		time_hours = fmod(time_hours + delta * (24.0 / cycle_seconds), 24.0)
		_apply_cycle(false)
	_drift_clouds(delta)


func _build_sky_clouds() -> void:
	var sh := load("res://materials/cel_architecture.tres") as ShaderMaterial
	_cloud_mat = sh.duplicate() as ShaderMaterial if sh else null
	if _cloud_mat:
		_cloud_mat.set_shader_parameter("use_box_edge_lines", false)
		_cloud_mat.set_shader_parameter("rim_strength", 0.15)
	_cloud_root = Node3D.new()
	_cloud_root.name = "SkyClouds"
	add_child(_cloud_root)

	var base_box := BoxMesh.new()
	base_box.size = Vector3(1.0, 1.0, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4049
	for ci in range(22):
		var cluster := Node3D.new()
		cluster.name = "Cloud_%d" % ci
		cluster.position = Vector3(
			rng.randf_range(-230.0, 250.0),
			rng.randf_range(74.0, 108.0),
			rng.randf_range(-230.0, 230.0),
		)
		_cloud_root.add_child(cluster)
		_clouds.append(cluster)
		for pi in range(3):
			var puff := MeshInstance3D.new()
			puff.mesh = base_box
			puff.material_override = _cloud_mat
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var w: float = rng.randf_range(18.0, 36.0)
			var h: float = rng.randf_range(4.0, 8.0)
			var d: float = rng.randf_range(14.0, 26.0)
			puff.scale = Vector3(w, h, d)
			puff.position = Vector3((float(pi) - 1.0) * 13.0, rng.randf_range(-1.5, 2.5), 0.0)
			cluster.add_child(puff)
			_cloud_parts.append(puff)


func _drift_clouds(delta: float) -> void:
	for cluster: Node3D in _clouds:
		if not is_instance_valid(cluster):
			continue
		cluster.position.x += 1.6 * delta
		if cluster.position.x > 270.0:
			cluster.position.x = -250.0


func _apply_cycle(force_props: bool) -> void:
	var idx: int = 0
	for k in range(PHASE_KEYS.size() - 1):
		if time_hours >= float(PHASE_KEYS[k][0]) and time_hours <= float(PHASE_KEYS[k + 1][0]):
			idx = k
			break
	var a: Array = PHASE_KEYS[idx]
	var b: Array = PHASE_KEYS[idx + 1]
	var span: float = maxf(float(b[0]) - float(a[0]), 0.001)
	var t: float = clampf((time_hours - float(a[0])) / span, 0.0, 1.0)
	var st: float = t * t * (3.0 - 2.0 * t)

	night_factor = lerpf(float(a[10]), float(b[10]), st)
	RenderingServer.global_shader_parameter_set(&"night", night_factor)

	if _sky_mat:
		_sky_mat.sky_top_color = (a[1] as Color).lerp(b[1] as Color, st)
		_sky_mat.sky_horizon_color = (a[2] as Color).lerp(b[2] as Color, st)
		_sky_mat.ground_bottom_color = (a[3] as Color).lerp(b[3] as Color, st)
		_sky_mat.ground_horizon_color = _sky_mat.sky_horizon_color

	if _env:
		_env.ambient_light_color = (a[4] as Color).lerp(b[4] as Color, st)
		_env.ambient_light_energy = lerpf(float(a[5]), float(b[5]), st)
		_env.fog_light_color = (a[6] as Color).lerp(b[6] as Color, st)
		_env.glow_intensity = lerpf(float(a[9]), float(b[9]), st)

	if _sun:
		_sun.light_color = (a[7] as Color).lerp(b[7] as Color, st)
		_sun.light_energy = lerpf(float(a[8]), float(b[8]), st)
		var day_pitch: float = -sin(clampf((time_hours - 6.0) / 12.0, 0.0, 1.0) * PI) * 68.0
		var moon_pitch: float = -32.0
		var pitch_deg: float = day_pitch if (time_hours >= 5.5 and time_hours <= 19.5) else moon_pitch
		var yaw_deg: float = -90.0 + (time_hours / 24.0) * 360.0
		_sun.rotation_degrees = Vector3(minf(pitch_deg, -18.0), yaw_deg, 0.0)

	if _fill:
		var fill_day := Color(0.55, 0.65, 0.96)
		var fill_night := Color(0.24, 0.34, 0.66)
		_fill.light_color = fill_day.lerp(fill_night, night_factor)
		_fill.light_energy = lerpf(0.45, 0.25, night_factor)

	if _city_mat:
		var rim_day := Color(1.0, 0.72, 0.42)
		var rim_night := Color(0.18, 0.88, 1.0)
		_city_mat.set_shader_parameter("rim_color", rim_day.lerp(rim_night, night_factor))

	if DisplayServer.get_name() == "headless":
		return

	if force_props or absf(night_factor - _last_emissive_step) > 0.025:
		_last_emissive_step = night_factor
		var win_emit: float = lerpf(0.2, 1.65, night_factor)
		var lamp_emit: float = lerpf(0.05, 3.4, night_factor)
		for w: MeshInstance3D in _windows:
			if is_instance_valid(w):
				w.set_instance_shader_parameter("instance_emission", win_emit)
		for l: MeshInstance3D in _lamps:
			if is_instance_valid(l):
				l.set_instance_shader_parameter("instance_emission", lamp_emit)
		for ol: OmniLight3D in _plaza_lights:
			if is_instance_valid(ol):
				ol.visible = night_factor > 0.2
				ol.light_energy = maxf(0.0, (night_factor - 0.15) * 4.2)
		var day_cloud := Color(0.98, 0.96, 0.94)
		var eve_cloud := Color(1.0, 0.64, 0.56)
		var night_cloud := Color(0.24, 0.30, 0.48)
		var c_tint: Color = day_cloud.lerp(eve_cloud, clampf(night_factor * 1.6, 0.0, 1.0))
		c_tint = c_tint.lerp(night_cloud, clampf((night_factor - 0.45) * 1.85, 0.0, 1.0))
		for cp: MeshInstance3D in _cloud_parts:
			if is_instance_valid(cp):
				cp.set_instance_shader_parameter("instance_tint", c_tint)
				cp.set_instance_shader_parameter("instance_emission", lerpf(0.18, 0.04, night_factor))
