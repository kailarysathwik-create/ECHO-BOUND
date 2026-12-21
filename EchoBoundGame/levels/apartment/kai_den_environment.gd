extends Node3D
## Manages Kai's Den environment states (Morning/Evening/Night), story atmosphere,
## layered Helios panoramic vista animation, and spatial loft acoustics.

enum TimePreset { MORNING = 0, EVENING = 1, NIGHT = 2 }
enum StoryState { BEFORE_INCIDENT = 0, AFTER_INCIDENT = 1, AFTER_LENA = 2 }

const TURBINE_SCENE := preload("res://assets/city/rooftop_turbine.glb")

var time_preset: int = TimePreset.EVENING
var story_state: int = StoryState.BEFORE_INCIDENT

var _world_env: WorldEnvironment
var _sun_light: DirectionalLight3D
var _desk_light: SpotLight3D
var _ceiling_light: OmniLight3D
var _window_fill_light: OmniLight3D
var _courier_fill_light: OmniLight3D
var _beacon_meshes: Array[MeshInstance3D] = []
var _screen_mats: Array[ShaderMaterial] = []
var _clouds: Array[Node3D] = []
var _maglev: Node3D
var _maglev_x: float = -45.0
var _echo_hum_player: AudioStreamPlayer3D
var _city_hum_player: AudioStreamPlayer3D
var _radio_player: AudioStreamPlayer3D
var _radio_enabled: bool = false
var _flicker_timer: float = 0.0


func setup(
	loft_root: Node3D,
	world_env: WorldEnvironment,
	sun_light: DirectionalLight3D,
	cel_lib: Script
) -> void:
	_world_env = world_env
	_sun_light = sun_light
	_build_interior_lights(loft_root)
	_build_panoramic_vista(loft_root, cel_lib)
	_build_spatial_audio(loft_root)
	apply_atmosphere(time_preset, story_state)


func _build_interior_lights(parent: Node3D) -> void:
	_ceiling_light = OmniLight3D.new()
	_ceiling_light.name = "LoftCeilingFill"
	_ceiling_light.position = Vector3(0.0, 2.35, 0.2)
	_ceiling_light.omni_range = 16.0
	_ceiling_light.omni_attenuation = 0.22
	_ceiling_light.shadow_enabled = false
	parent.add_child(_ceiling_light)

	# Focused warm architect desk lamp shining straight onto keyboard/desk mat (no wall polka dots)
	_desk_light = SpotLight3D.new()
	_desk_light.name = "WorkstationDeskLamp"
	_desk_light.position = Vector3(-3.36, 1.25, -2.02)
	_desk_light.rotation_degrees = Vector3(-72.0, -78.0, 0.0)
	_desk_light.spot_range = 3.2
	_desk_light.spot_angle = 48.0
	_desk_light.spot_attenuation = 0.65
	_desk_light.shadow_enabled = false
	parent.add_child(_desk_light)

	_window_fill_light = OmniLight3D.new()
	_window_fill_light.name = "WindowSkyBounce"
	_window_fill_light.position = Vector3(0.0, 1.75, -1.8)
	_window_fill_light.omni_range = 12.0
	_window_fill_light.omni_attenuation = 0.28
	_window_fill_light.shadow_enabled = false
	parent.add_child(_window_fill_light)

	_courier_fill_light = OmniLight3D.new()
	_courier_fill_light.name = "CourierCornerFill"
	_courier_fill_light.position = Vector3(2.85, 1.95, -1.75)
	_courier_fill_light.omni_range = 5.5
	_courier_fill_light.omni_attenuation = 0.35
	_courier_fill_light.shadow_enabled = false
	parent.add_child(_courier_fill_light)


func _build_panoramic_vista(loft_root: Node3D, cel_lib: Script) -> void:
	var vista := Node3D.new()
	vista.name = "HeliosPanoramicVista"
	loft_root.add_child(vista)

	var concrete_fg: Material = _make_vista_mat(cel_lib, Color(0.24, 0.26, 0.31))
	var mid_tower: Material = _make_vista_mat(cel_lib, Color(0.17, 0.21, 0.29))
	var distant_tower: Material = _make_vista_mat(cel_lib, Color(0.12, 0.16, 0.24))
	var glow_cyan := StandardMaterial3D.new()
	glow_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_cyan.albedo_color = Color(0.24, 0.88, 1.0)
	glow_cyan.emission_enabled = true
	glow_cyan.emission = Color(0.24, 0.88, 1.0)
	glow_cyan.emission_energy_multiplier = 2.0

	var glow_amber := StandardMaterial3D.new()
	glow_amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_amber.albedo_color = Color(1.0, 0.62, 0.22)
	glow_amber.emission_enabled = true
	glow_amber.emission = Color(1.0, 0.62, 0.22)
	glow_amber.emission_energy_multiplier = 1.8

	# Foreground neighboring rooftop ledge + parapet + mechanical vents + turbine
	_add_vista_box(
		vista, "FgRoofSlab", Vector3(24.0, 4.0, 8.0), Vector3(0.0, -3.2, -9.5), concrete_fg
	)
	_add_vista_box(
		vista, "FgParapet", Vector3(24.0, 0.55, 0.28), Vector3(0.0, -0.95, -5.8), concrete_fg
	)
	_add_vista_box(
		vista, "FgHVAC", Vector3(2.8, 1.25, 1.8), Vector3(-4.2, -0.58, -8.2), concrete_fg
	)
	_add_vista_box(
		vista, "FgVent", Vector3(1.8, 0.95, 1.4), Vector3(5.2, -0.72, -8.8), concrete_fg
	)
	if TURBINE_SCENE:
		var turb := TURBINE_SCENE.instantiate() as Node3D
		if turb:
			turb.name = "FgTurbine"
			turb.position = Vector3(2.4, -1.2, -10.2)
			turb.scale = Vector3(0.85, 0.85, 0.85)
			cel_lib.call("apply_sculta_cel", turb, Color(0.75, 0.8, 0.88), 1.6)
			vista.add_child(turb)

	# Midground residential towers + elevated skywalk + animated Maglev express
	var mid_towers: Array = [
		[Vector3(-18.0, -6.0, -28.0), Vector3(8.5, 22.0, 7.5), false],
		[Vector3(-6.5, -4.0, -26.0), Vector3(7.0, 26.0, 6.8), true],
		[Vector3(8.0, -7.0, -29.0), Vector3(9.2, 24.0, 7.5), false],
		[Vector3(21.0, -5.0, -31.0), Vector3(8.0, 28.0, 8.0), true],
	]
	for i in mid_towers.size():
		var cfg: Array = mid_towers[i]
		var pos: Vector3 = cfg[0]
		var sz: Vector3 = cfg[1]
		var is_amber: bool = cfg[2]
		_add_vista_box(vista, "MidTower_%d" % i, sz, pos, mid_tower)
		var win_mat: Material = glow_amber if is_amber else glow_cyan
		var band := _add_vista_box(
			vista,
			"MidStrip_%d" % i,
			Vector3(sz.x * 0.72, 0.35, sz.z + 0.14),
			pos + Vector3(0.0, sz.y * 0.34, 0.0),
			win_mat
		)
		_beacon_meshes.append(band)

	_add_vista_box(
		vista, "SkybridgeBeam", Vector3(36.0, 0.9, 1.4), Vector3(0.0, -1.8, -21.5), concrete_fg
	)
	_maglev = Node3D.new()
	_maglev.name = "VistaMaglevShuttle"
	_maglev.position = Vector3(-45.0, -0.95, -21.5)
	_add_vista_box(_maglev, "TrainBody", Vector3(7.6, 0.95, 1.15), Vector3.ZERO, mid_tower)
	var train_glow := _add_vista_box(
		_maglev, "TrainWin", Vector3(6.8, 0.28, 1.2), Vector3(0.0, 0.12, 0.0), glow_cyan
	)
	_beacon_meshes.append(train_glow)
	vista.add_child(_maglev)

	# Background commercial skyline + Helios Spire + Halo Ring
	var bg_towers: Array = [
		[Vector3(-42.0, -12.0, -68.0), Vector3(13.0, 56.0, 12.0)],
		[Vector3(-23.0, -10.0, -72.0), Vector3(14.0, 66.0, 13.0)],
		[Vector3(24.0, -10.0, -70.0), Vector3(15.0, 62.0, 13.0)],
		[Vector3(44.0, -12.0, -66.0), Vector3(12.0, 52.0, 12.0)],
	]
	for j in bg_towers.size():
		var bcfg: Array = bg_towers[j]
		_add_vista_box(vista, "BgSkyscraper_%d" % j, bcfg[1], bcfg[0], distant_tower)

	_add_vista_box(
		vista, "HeliosSpireCore", Vector3(9.5, 92.0, 9.5), Vector3(2.0, 4.0, -86.0), distant_tower
	)
	_add_vista_box(
		vista, "HeliosSpireCrown", Vector3(13.0, 6.0, 13.0), Vector3(2.0, 32.0, -86.0), distant_tower
	)
	_add_vista_box(
		vista, "HeliosSpireNeedle", Vector3(1.4, 24.0, 1.4), Vector3(2.0, 58.0, -86.0), glow_cyan
	)
	var spire_beacon := _add_vista_box(
		vista, "HeliosSpireBeacon", Vector3(9.8, 0.9, 9.8), Vector3(2.0, 46.0, -86.0), glow_cyan
	)
	_beacon_meshes.append(spire_beacon)
	var fg_antenna := _add_vista_box(
		vista, "FgRooftopAntenna", Vector3(0.18, 4.2, 0.18), Vector3(-2.2, 0.9, -9.2), concrete_fg
	)
	_beacon_meshes.append(fg_antenna)
	var halo_mi := MeshInstance3D.new()
	halo_mi.name = "HeliosHaloRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 15.0
	torus.outer_radius = 18.0
	torus.rings = 24
	halo_mi.mesh = torus
	halo_mi.material_override = distant_tower
	halo_mi.position = Vector3(2.0, 38.0, -86.0)
	vista.add_child(halo_mi)

	# Stylized drifting clouds
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud_mat.albedo_color = Color(0.92, 0.94, 0.98, 0.85)
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for c_i in 4:
		var cl := _add_vista_box(
			vista,
			"SkyCloud_%d" % c_i,
			Vector3(16.0 + float(c_i) * 3.0, 2.2, 5.0),
			Vector3(-42.0 + float(c_i) * 26.0, 28.0 + float(c_i % 2) * 5.0, -96.0),
			cloud_mat
		)
		_clouds.append(cl)


func _build_spatial_audio(loft_root: Node3D) -> void:
	var sm := get_node_or_null("/root/SoundManager")
	var wind_stream: AudioStream = sm.get("_streams").get("wind_loop") if sm else null
	var echo_stream: AudioStream = sm.get("_streams").get("echo") if sm else null
	var music_stream: AudioStream = sm.get("_streams").get("music_loop") if sm else null

	_city_hum_player = AudioStreamPlayer3D.new()
	_city_hum_player.name = "WindowCityAmbience"
	_city_hum_player.position = Vector3(0.0, 1.8, -2.9)
	_city_hum_player.unit_size = 4.5
	_city_hum_player.max_distance = 12.0
	_city_hum_player.volume_db = -18.0
	loft_root.add_child(_city_hum_player)
	if wind_stream:
		_city_hum_player.stream = wind_stream
		if DisplayServer.get_name() != "headless":
			_city_hum_player.play()

	_radio_player = AudioStreamPlayer3D.new()
	_radio_player.name = "BedsideRadioAudio"
	_radio_player.position = Vector3(-2.45, 0.65, 2.65)
	_radio_player.unit_size = 3.0
	_radio_player.max_distance = 9.0
	_radio_player.volume_db = -14.0
	if music_stream:
		_radio_player.stream = music_stream
	loft_root.add_child(_radio_player)

	_echo_hum_player = AudioStreamPlayer3D.new()
	_echo_hum_player.name = "PostIncidentEchoHum"
	_echo_hum_player.position = Vector3(-3.3, 1.2, -1.6)
	_echo_hum_player.unit_size = 2.5
	_echo_hum_player.max_distance = 8.0
	_echo_hum_player.volume_db = -24.0
	if echo_stream:
		_echo_hum_player.stream = echo_stream
	loft_root.add_child(_echo_hum_player)


func toggle_radio() -> bool:
	_radio_enabled = not _radio_enabled
	if _radio_player and DisplayServer.get_name() != "headless":
		if _radio_enabled and _radio_player.stream:
			_radio_player.play()
		else:
			_radio_player.stop()
	return _radio_enabled


func is_radio_playing() -> bool:
	return _radio_enabled


func register_screen_materials(root_node: Node) -> void:
	_screen_mats.clear()
	_collect_screen_mats(root_node)


func apply_atmosphere(new_time: int, new_story: int) -> void:
	time_preset = clampi(new_time, 0, 2)
	story_state = clampi(new_story, 0, 2)

	var sky_top := Color(0.28, 0.56, 0.88)
	var sky_horizon := Color(0.76, 0.85, 0.96)
	var sun_col := Color(1.0, 0.97, 0.9)
	var sun_energy: float = 1.45
	var sun_pitch: float = -40.0
	var ambient_col := Color(0.75, 0.83, 0.94)
	var ambient_e: float = 0.78
	var ceiling_e: float = 0.45
	var desk_e: float = 0.65
	var win_e: float = 1.35
	var win_col := Color(0.84, 0.93, 1.0)
	var bed_e: float = 0.15

	match time_preset:
		TimePreset.MORNING:
			sky_top = Color(0.32, 0.64, 0.94)
			sky_horizon = Color(0.82, 0.9, 0.98)
			sun_col = Color(1.0, 0.98, 0.92)
			sun_energy = 1.65
			sun_pitch = -42.0
			ambient_col = Color(0.78, 0.86, 0.96)
			ambient_e = 0.86
			ceiling_e = 0.38
			desk_e = 0.42
			win_e = 1.55
			win_col = Color(0.88, 0.95, 1.0)
			bed_e = 0.10
		TimePreset.EVENING:
			sky_top = Color(0.24, 0.27, 0.48)
			sky_horizon = Color(0.88, 0.56, 0.4)
			sun_col = Color(1.0, 0.72, 0.46)
			sun_energy = 1.15
			sun_pitch = -18.0
			ambient_col = Color(0.58, 0.64, 0.8)
			ambient_e = 0.64
			ceiling_e = 0.55
			desk_e = 1.25
			win_e = 0.95
			win_col = Color(0.58, 0.78, 1.0)
			bed_e = 0.35
		TimePreset.NIGHT:
			sky_top = Color(0.05, 0.08, 0.18)
			sky_horizon = Color(0.14, 0.22, 0.38)
			sun_col = Color(0.42, 0.6, 0.9)
			sun_energy = 0.32
			sun_pitch = -58.0
			ambient_col = Color(0.3, 0.4, 0.58)
			ambient_e = 0.46
			ceiling_e = 0.32
			desk_e = 1.55
			win_e = 0.72
			win_col = Color(0.34, 0.64, 0.96)
			bed_e = 0.58

	# Story-driven subtle atmospheric shift (never excessive neon!)
	if story_state == StoryState.AFTER_INCIDENT:
		win_col = win_col.lerp(Color(0.26, 0.82, 1.0), 0.32)
		ambient_col = ambient_col.lerp(Color(0.38, 0.68, 0.92), 0.22)
		win_e += 0.18
	elif story_state == StoryState.AFTER_LENA:
		win_col = win_col.lerp(Color(0.32, 0.88, 1.0), 0.36)
		desk_e += 0.15

	if _world_env and _world_env.environment:
		var env := _world_env.environment
		env.ambient_light_color = ambient_col
		env.ambient_light_energy = ambient_e
		if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
			var psky := env.sky.sky_material as ProceduralSkyMaterial
			psky.sky_top_color = sky_top
			psky.sky_horizon_color = sky_horizon
			psky.ground_horizon_color = sky_horizon.darkened(0.42)
	if _sun_light:
		_sun_light.light_color = sun_col
		_sun_light.light_energy = sun_energy
		_sun_light.rotation_degrees.x = sun_pitch
	if _ceiling_light:
		_ceiling_light.light_color = Color(0.95, 0.94, 0.92)
		_ceiling_light.light_energy = ceiling_e
	if _desk_light:
		_desk_light.light_color = Color(1.0, 0.82, 0.56)
		_desk_light.light_energy = desk_e
	if _window_fill_light:
		_window_fill_light.light_color = win_col
		_window_fill_light.light_energy = win_e
	if _courier_fill_light:
		_courier_fill_light.light_color = Color(0.92, 0.94, 1.0)
		_courier_fill_light.light_energy = clampf(0.45 + bed_e, 0.35, 0.9)

	var beacon_e: float = 1.8
	if time_preset == TimePreset.MORNING:
		beacon_e = 0.9
	elif time_preset == TimePreset.NIGHT:
		beacon_e = 2.4
	for bmi: MeshInstance3D in _beacon_meshes:
		if is_instance_valid(bmi) and bmi.material_override is StandardMaterial3D:
			(bmi.material_override as StandardMaterial3D).emission_energy_multiplier = beacon_e


func update_vista(delta: float) -> void:
	if _maglev:
		_maglev_x += delta * 14.0
		if _maglev_x > 45.0:
			_maglev_x = -45.0
		_maglev.position.x = _maglev_x
	for i in _clouds.size():
		var cl: Node3D = _clouds[i]
		cl.position.x += delta * (0.45 + float(i % 2) * 0.25)
		if cl.position.x > 55.0:
			cl.position.x = -55.0

	if story_state >= StoryState.AFTER_INCIDENT:
		_flicker_timer += delta * 7.5
		var pulse: float = 1.0
		if fmod(_flicker_timer, 12.0) < 0.35:
			pulse = 0.55 if int(_flicker_timer * 10.0) % 2 == 0 else 1.35
		for mat: ShaderMaterial in _screen_mats:
			if is_instance_valid(mat):
				mat.set_shader_parameter("emission_energy", 1.2 * pulse)
		if _echo_hum_player and DisplayServer.get_name() != "headless":
			if not _echo_hum_player.playing and fmod(_flicker_timer, 18.0) < 0.15:
				_echo_hum_player.play()
	else:
		for mat: ShaderMaterial in _screen_mats:
			if is_instance_valid(mat):
				mat.set_shader_parameter("emission_energy", 1.2)


func get_time_label() -> String:
	match time_preset:
		TimePreset.MORNING:
			return "Morning"
		TimePreset.NIGHT:
			return "Night"
		_:
			return "Evening"


func get_story_label() -> String:
	match story_state:
		StoryState.AFTER_INCIDENT:
			return "After the Silence"
		StoryState.AFTER_LENA:
			return "After Lena's Discovery"
		_:
			return "Before the Incident"


func _make_vista_mat(cel_lib: Script, tint: Color) -> ShaderMaterial:
	var base_mat: ShaderMaterial = cel_lib.call("architecture") as ShaderMaterial
	var dup := base_mat.duplicate() as ShaderMaterial
	dup.set_shader_parameter("base_color", tint)
	return dup


func _collect_screen_mats(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				var sm: Material = mi.get_surface_override_material(s)
				if not sm:
					sm = mi.mesh.surface_get_material(s)
				if sm is ShaderMaterial:
					var base: Variant = (sm as ShaderMaterial).get_shader_parameter("base_color")
					if base is Color and (base as Color).b > 0.7:
						_screen_mats.append(sm as ShaderMaterial)
	for c in n.get_children():
		_collect_screen_mats(c)


func _add_vista_box(
	parent: Node3D, node_name: String, sz: Vector3, pos: Vector3, mat: Material
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = sz
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
