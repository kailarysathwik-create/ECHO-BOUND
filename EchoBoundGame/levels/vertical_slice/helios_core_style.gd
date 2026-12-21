extends Node3D
## Animated blue hour signs, pools, steam and a quiet synthetic city bed.

const LED_SCREEN := (
	"shader_type spatial; render_mode unshaded; uniform vec3 tint : source_color;"
	+ " void fragment(){vec2 uv=UV; float scan=0.82+0.18*sin(uv.y*118.0-TIME*8.0);"
	+ " float band=step(0.62,fract(uv.x*5.0+TIME*0.12));"
	+ " float pulse=0.72+0.28*sin(TIME*1.4+uv.y*3.0);"
	+ " vec3 c=mix(tint,vec3(0.94,0.26,0.62),band*0.55);"
	+ " ALBEDO=c*scan*pulse; EMISSION=c*(1.2+band*1.8)*pulse;}"
)
const LIGHT_POOL := (
	"shader_type spatial; render_mode unshaded, cull_disabled, blend_add;"
	+ " uniform vec4 tint : source_color; void fragment(){"
	+ " float r=length(UV-vec2(0.5))*2.0;"
	+ " float a=smoothstep(1.0,0.05,r)*0.16; ALBEDO=tint.rgb; ALPHA=a;}"
)

var _city: Node3D
var _screen_lights: Array[OmniLight3D] = []
var _ambient_player: AudioStreamPlayer


func setup(city: Node3D) -> void:
	_city = city
	_blue_hour_environment()
	_street_signs_and_leds()
	_light_pools_and_steam()
	_build_ambient_audio()


func get_screen_lights() -> Array[OmniLight3D]:
	return _screen_lights


func _blue_hour_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("182542")
	sky_material.sky_horizon_color = Color("a15f78")
	sky_material.ground_horizon_color = Color("554762")
	sky_material.ground_bottom_color = Color("141a2b")
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_strength = 1.05
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.55
	env.fog_enabled = true
	env.fog_light_color = Color("596b94")
	env.fog_density = 0.0028
	var world_env := _city.get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env:
		world_env.environment = env
	var sun := _city.get_parent().get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.rotation_degrees = Vector3(-18.0, -38.0, 0.0)
		sun.light_color = Color("95a9e4")
		sun.light_energy = 0.48
	var fill := _city.get_parent().get_node_or_null("FillLight") as DirectionalLight3D
	if fill:
		fill.light_color = Color("6176c2")
		fill.light_energy = 0.42


func _add_led_panel(
	pos: Vector3, size: Vector2, title: String, tint: Color, rotation_y: float = 0.0
) -> void:
	var panel := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size.x, size.y, 0.2)
	panel.mesh = box
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = LED_SCREEN
	material.shader = shader
	material.set_shader_parameter("tint", tint)
	panel.material_override = material
	panel.position = pos
	panel.rotation.y = rotation_y
	add_child(panel)
	var label := Label3D.new()
	label.text = title
	label.font_size = 64
	label.pixel_size = 0.006
	label.position = pos + Vector3(0.0, 0.0, 0.16).rotated(Vector3.UP, rotation_y)
	label.rotation.y = rotation_y
	label.modulate = Color("f4f5ff")
	label.outline_size = 8
	label.outline_modulate = Color("121426")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(label)


func _street_signs_and_leds() -> void:
	_add_led_panel(Vector3(-20.0, 4.6, -11.7), Vector2(7.2, 3.0), "ECHO / LIVE", Color("21c8f4"))
	_add_led_panel(Vector3(24.0, 8.4, 11.7), Vector2(8.4, 3.8), "NIGHT MARKET", Color("ff4f9a"), PI)
	_add_led_panel(Vector3(4.0, 13.2, 2.25), Vector2(6.5, 4.4), "HELIOS", Color("48d9ff"))
	_add_led_panel(Vector3(24.0, 6.6, 6.15), Vector2(6.0, 2.8), "CITY / 24H", Color("ffae55"), PI)
	var sign_data: Array[Dictionary] = [
		{"pos": Vector3(-7.8, 3.2, 10.1), "text": "NOVA", "color": Color("ff4f9a")},
		{"pos": Vector3(13.3, 3.4, 9.8), "text": "ECHO", "color": Color("21c8f4")},
		{"pos": Vector3(-7.2, 3.0, -10.2), "text": "NIGHT", "color": Color("ffae55")},
		{"pos": Vector3(12.8, 3.6, -10.5), "text": "OPEN", "color": Color("91ed9a")},
	]
	for sign_data_row: Dictionary in sign_data:
		var base: Vector3 = sign_data_row["pos"]
		var support := MeshInstance3D.new()
		var support_mesh := BoxMesh.new()
		support_mesh.size = Vector3(0.16, 0.9, 0.16)
		support.mesh = support_mesh
		support.material_override = _city.call("mat", "metal_brushed") as Material
		support.position = base + Vector3(0.0, 0.9, 0.0)
		add_child(support)
		var sign := MeshInstance3D.new()
		var sign_mesh := BoxMesh.new()
		sign_mesh.size = Vector3(0.34, 1.5, 1.05)
		sign.mesh = sign_mesh
		var sign_material := StandardMaterial3D.new()
		sign_material.albedo_color = sign_data_row["color"]
		sign_material.emission_enabled = true
		sign_material.emission = sign_data_row["color"]
		sign_material.emission_energy_multiplier = 2.8
		sign.material_override = sign_material
		sign.position = base + Vector3(0.0, 2.05, 0.0)
		add_child(sign)
		var lettering := Label3D.new()
		lettering.text = str(sign_data_row["text"])
		lettering.font_size = 42
		lettering.pixel_size = 0.004
		lettering.rotation.y = PI * 0.5
		lettering.position = sign.position + Vector3(0.2, 0.0, 0.0)
		lettering.modulate = Color.WHITE
		lettering.outline_size = 6
		add_child(lettering)


func _add_light_pool(pos: Vector3, tint: Color, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos + Vector3.UP * 4.6
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = 11.0
	light.shadow_enabled = false
	add_child(light)
	_screen_lights.append(light)
	var pool := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(7.0, 7.0)
	pool.mesh = plane
	var pool_material := ShaderMaterial.new()
	var pool_shader := Shader.new()
	pool_shader.code = LIGHT_POOL
	pool_material.shader = pool_shader
	pool_material.set_shader_parameter("tint", Color(tint.r, tint.g, tint.b, 1.0))
	pool.material_override = pool_material
	pool.position = pos + Vector3.UP * 0.025
	add_child(pool)


func _light_pools_and_steam() -> void:
	_add_light_pool(Vector3(-6.0, 0.0, 11.0), Color("ffae62"), 2.2)
	_add_light_pool(Vector3(12.0, 0.0, 10.0), Color("3fc9ff"), 2.4)
	_add_light_pool(Vector3(-8.0, 0.0, -10.0), Color("f04cba"), 1.8)
	_add_light_pool(Vector3(12.0, 0.0, -12.0), Color("ffcf75"), 2.0)
	for steam_pos: Vector3 in [
		Vector3(2.0, 0.05, 10.0),
		Vector3(-9.5, 0.05, 14.0),
		Vector3(-30.0, 0.05, 34.0),
		Vector3(32.0, 0.05, -33.0)
	]:
		var steam := CPUParticles3D.new()
		steam.amount = 12
		steam.lifetime = 2.8
		steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		steam.emission_box_extents = Vector3(0.8, 0.1, 0.8)
		steam.direction = Vector3(0.0, 1.0, 0.0)
		steam.spread = 22.0
		steam.gravity = Vector3(0.0, 0.35, 0.0)
		steam.initial_velocity_min = 0.25
		steam.initial_velocity_max = 0.75
		steam.scale_amount_min = 0.3
		steam.scale_amount_max = 0.75
		steam.color = Color(0.74, 0.81, 0.93, 0.28)
		var puff := QuadMesh.new()
		var puff_material := StandardMaterial3D.new()
		puff_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		puff_material.albedo_color = Color(0.82, 0.87, 0.96, 0.28)
		puff.material = puff_material
		steam.mesh = puff
		steam.position = steam_pos
		add_child(steam)


func _build_ambient_audio() -> void:
	var sample_rate: int = 22050
	var sample_count: int = sample_rate * 2
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = sample_rate
	audio.stereo = false
	audio.loop_mode = AudioStreamWAV.LOOP_FORWARD
	audio.loop_end = sample_count
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	for sample_index: int in sample_count:
		var time: float = float(sample_index) / float(sample_rate)
		var low: float = sin(TAU * 55.0 * time) * 0.035
		var high: float = sin(TAU * 110.0 * time) * 0.012
		samples.encode_s16(sample_index * 2, int((low + high) * 32767.0))
	audio.data = samples
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.stream = audio
	_ambient_player.volume_db = -18.0
	_ambient_player.bus = "Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else "Master"
	add_child(_ambient_player)
	if DisplayServer.get_name() != "headless":
		_ambient_player.play()
