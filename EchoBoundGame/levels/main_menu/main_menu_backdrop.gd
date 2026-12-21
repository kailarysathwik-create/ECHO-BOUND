class_name MainMenuBackdrop
extends Node3D
## Live 3D sunset rooftop backdrop matching the ECHOBOUND key-art composition.

const PARKOUR_MODEL_SCENE := preload("res://entities/player/parkour_moves.glb")
const KAI_HERO_SCENE := preload("res://entities/player/kai_hero.glb")
const KAI_ALBEDO_TEX := preload("res://entities/player/kai_albedo.png")
const SCIFI_CRATE_SCENE := preload("res://assets/props/scifi_crate/SciFiCrate.tscn")
const CEL_SHADER := preload("res://shaders/cel_shaded.gdshader")
const ParkourVfxScript := preload("res://entities/player/parkour_vfx.gd")

const TOON_SHADER: String = (
	"shader_type spatial; render_mode specular_disabled;"
	+ " uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;"
	+ " uniform bool use_albedo_tex = false;"
	+ " void fragment(){ALBEDO = use_albedo_tex ? texture(albedo_tex, UV).rgb : COLOR.rgb;"
	+ " EMISSION=ALBEDO*0.14;}"
	+ " void light(){float n=dot(NORMAL,LIGHT);"
	+ " float b=n>0.52?1.0:(n>0.04?0.66:0.30);"
	+ " DIFFUSE_LIGHT+=LIGHT_COLOR*b*ATTENUATION/PI;}"
)
const OUTLINE_SHADER: String = (
	"shader_type spatial; render_mode unshaded, cull_front;"
	+ " void vertex(){VERTEX+=NORMAL*0.011;}"
	+ " void fragment(){ALBEDO=vec3(0.02,0.02,0.06);}"
)

var _cam: Camera3D
var _cam_base: Vector3 = Vector3(-2.35, 2.05, 4.35)
var _cam_target: Vector3 = Vector3(1.15, 2.15, -10.0)
var _halo_ring: MeshInstance3D
var _clouds: Array[Node3D] = []
var _mat: ShaderMaterial
var _box_cache: Dictionary = {}
var _t: float = 0.0


func _ready() -> void:
	_setup_mat()
	_setup_env_and_lights()
	_build_rooftop_overlook()
	_build_kai_hero()
	_build_skyline_and_halo_spire()
	_build_sunset_clouds()


func _process(delta: float) -> void:
	_t += delta
	if _cam and is_instance_valid(_cam):
		var drift := Vector3(sin(_t * 0.32) * 0.08, cos(_t * 0.45) * 0.05, 0.0)
		_cam.position = _cam_base + drift
		_cam.look_at(_cam_target, Vector3.UP)
	if _halo_ring and is_instance_valid(_halo_ring):
		_halo_ring.rotate_y(delta * 0.09)
	for cl: Node3D in _clouds:
		if is_instance_valid(cl):
			cl.position.x += delta * 1.15
			if cl.position.x > 165.0:
				cl.position.x = -155.0


func _setup_mat() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = CEL_SHADER
	_mat.set_shader_parameter("shadow_tint", Color(0.24, 0.22, 0.38))
	_mat.set_shader_parameter("shadow_threshold", 0.08)
	_mat.set_shader_parameter("highlight_threshold", 0.65)
	_mat.set_shader_parameter("band_softness", 0.03)
	_mat.set_shader_parameter("rim_color", Color(1.0, 0.64, 0.38))
	_mat.set_shader_parameter("rim_strength", 0.42)


func _setup_env_and_lights() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.11, 0.16, 0.40)
	sky_mat.sky_horizon_color = Color(0.98, 0.56, 0.36)
	sky_mat.sky_curve = 0.22
	sky_mat.ground_bottom_color = Color(0.10, 0.09, 0.18)
	sky_mat.ground_horizon_color = Color(0.86, 0.44, 0.38)
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.08

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.54, 0.42, 0.64)
	env.ambient_light_sky_contribution = 0.65
	env.ambient_light_energy = 0.78
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.38
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.45
	env.fog_enabled = true
	env.fog_light_color = Color(0.84, 0.50, 0.48)
	env.fog_density = 0.0042
	env.fog_sky_affect = 0.52

	var we := WorldEnvironment.new()
	we.name = "MenuWorldEnv"
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "SunsetKeyLight"
	sun.rotation_degrees = Vector3(-9.0, 152.0, 0.0)
	sun.light_color = Color(1.0, 0.68, 0.38)
	sun.light_energy = 2.65
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "SkyFillLight"
	fill.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	fill.light_color = Color(0.44, 0.58, 0.96)
	fill.light_energy = 0.55
	add_child(fill)

	_cam = Camera3D.new()
	_cam.name = "MenuCamera"
	_cam.fov = 52.0
	_cam.far = 600.0
	_cam.position = _cam_base
	add_child(_cam)
	_cam.look_at(_cam_target, Vector3.UP)
	_cam.make_current()


func _box(
	bname: String,
	size: Vector3,
	pos: Vector3,
	color: Color,
	parent: Node3D = self,
	emit: float = 0.0,
	rot_deg: Vector3 = Vector3.ZERO,
) -> MeshInstance3D:
	var key := "%.2f_%.2f_%.2f" % [size.x, size.y, size.z]
	var mesh := _box_cache.get(key) as BoxMesh
	if not mesh:
		mesh = BoxMesh.new()
		mesh.size = size
		_box_cache[key] = mesh
	var inst := MeshInstance3D.new()
	inst.name = bname
	inst.mesh = mesh
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.material_override = _mat
	parent.add_child(inst)
	if DisplayServer.get_name() != "headless":
		inst.set_instance_shader_parameter("instance_tint", color)
		inst.set_instance_shader_parameter("instance_emission", emit)
	return inst


func _build_rooftop_overlook() -> void:
	var roof := Node3D.new()
	roof.name = "RooftopOverlook"
	add_child(roof)

	var deck_col := Color(0.26, 0.24, 0.34)
	var trim_col := Color(0.20, 0.19, 0.28)
	var rail_col := Color(0.14, 0.16, 0.22)
	var amber := Color(1.0, 0.66, 0.24)

	_box("MainDeck", Vector3(13.0, 1.4, 9.5), Vector3(-0.8, -0.7, 0.5), deck_col, roof)
	_box("LowerStep", Vector3(6.5, 1.0, 3.6), Vector3(3.4, -0.95, 3.4), trim_col, roof)
	_box("BackCurb", Vector3(13.2, 0.35, 0.5), Vector3(-0.8, 0.12, -3.9), trim_col, roof)
	_box("RightCurb", Vector3(0.55, 0.35, 5.2), Vector3(4.2, 0.12, -1.5), trim_col, roof)

	# Back & right steel guardrails + amber safety strips matching mockup
	for rx: float in [-4.5, -2.5, -0.5, 1.5, 3.5]:
		_box(
			"BackPost_%d" % int(rx * 10), Vector3(0.1, 1.15, 0.1),
			Vector3(rx, 0.6, -3.9), rail_col, roof
		)
	_box("BackRailTop", Vector3(8.4, 0.08, 0.1), Vector3(-0.5, 1.12, -3.9), rail_col, roof)
	_box("BackRailMid", Vector3(8.4, 0.06, 0.08), Vector3(-0.5, 0.65, -3.9), rail_col, roof)
	_box("LeftAmberBar", Vector3(0.42, 0.11, 0.14), Vector3(-1.85, 0.96, -3.86), amber, roof, 2.2)

	for rz: float in [-3.4, -1.4, 0.6]:
		_box(
			"RightPost_%d" % int(rz * 10), Vector3(0.1, 1.15, 0.1),
			Vector3(4.2, 0.6, rz), rail_col, roof
		)
	_box("RightRailTop", Vector3(0.1, 0.09, 4.4), Vector3(4.2, 1.12, -1.4), rail_col, roof)
	_box("RightEdgeLamp", Vector3(0.85, 0.14, 0.24), Vector3(2.2, -0.36, 1.85), amber, roof, 2.3)

	# Courier crates on left & SciFiCrate
	_box(
		"WoodCrateA", Vector3(1.15, 0.92, 1.05), Vector3(-2.75, 0.46, -2.75),
		Color(0.38, 0.26, 0.22), roof
	)
	_box(
		"WoodCrateB", Vector3(0.95, 0.85, 0.95), Vector3(-1.65, 0.42, -2.95),
		Color(0.32, 0.23, 0.20), roof
	)
	if SCIFI_CRATE_SCENE:
		var crate := SCIFI_CRATE_SCENE.instantiate() as Node3D
		if crate:
			crate.position = Vector3(-4.2, 0.0, -1.4)
			crate.rotation_degrees.y = 22.0
			roof.add_child(crate)

	# Right foreground crimson Courier flag banner matching key art
	_box("BannerPole", Vector3(0.16, 4.4, 0.16), Vector3(3.35, 1.3, 2.05), rail_col, roof)
	_box("BannerCross", Vector3(0.12, 0.12, 1.5), Vector3(3.35, 2.8, 2.45), rail_col, roof)
	_box(
		"CrimsonCloth", Vector3(0.06, 2.4, 1.2), Vector3(3.35, 1.55, 2.45),
		Color(0.68, 0.14, 0.18), roof
	)
	_box(
		"BannerEmblem", Vector3(0.08, 0.52, 0.52), Vector3(3.32, 1.75, 2.45),
		Color(0.95, 0.95, 0.98), roof, 0.4, Vector3(45, 0, 0)
	)


func _build_kai_hero() -> void:
	var use_hero: bool = KAI_HERO_SCENE != null
	var kai := (KAI_HERO_SCENE if use_hero else PARKOUR_MODEL_SCENE).instantiate() as Node3D
	if not kai:
		return
	kai.name = "KaiHero"
	kai.position = Vector3(-0.05, 0.0, 0.15)
	kai.rotation_degrees.y = 172.0
	add_child(kai)

	var toon := ParkourVfxScript.make_shader(TOON_SHADER)
	if use_hero and KAI_ALBEDO_TEX:
		toon.set_shader_parameter("albedo_tex", KAI_ALBEDO_TEX)
		toon.set_shader_parameter("use_albedo_tex", true)
	toon.next_pass = ParkourVfxScript.make_shader(OUTLINE_SHADER)
	for mi in kai.find_children("*", "MeshInstance3D", true, false):
		if mi is MeshInstance3D:
			(mi as MeshInstance3D).material_override = toon

	if use_hero:
		var skel := kai.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var ap := AnimationPlayer.new()
		kai.add_child(ap)
		var spath := str(kai.get_path_to(skel))
		var src := PARKOUR_MODEL_SCENE.instantiate()
		var sap := src.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var lib := AnimationLibrary.new()
		var clip := "idle_relaxed" if sap.has_animation("idle_relaxed") else "idle"
		var dup := sap.get_animation(clip).duplicate(true) as Animation
		for ti in dup.get_track_count():
			var pstr := str(dup.track_get_path(ti))
			var ci := pstr.find(":")
			if ci != -1:
				dup.track_set_path(ti, NodePath(spath + pstr.substr(ci)))
		dup.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation(clip, dup)
		ap.add_animation_library("", lib)
		src.free()
		ap.play(clip)
		ap.speed_scale = 0.85
	else:
		var anims := kai.find_children("*", "AnimationPlayer", true, false)
		if not anims.is_empty():
			var ap := anims[0] as AnimationPlayer
			var clip := "idle_relaxed" if ap.has_animation("idle_relaxed") else "idle"
			if ap.has_animation(clip):
				ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
				ap.play(clip)
				ap.speed_scale = 0.85


func _build_skyline_and_halo_spire() -> void:
	var sky_node := Node3D.new()
	sky_node.name = "HeliosSkyline"
	add_child(sky_node)

	# Glowing sunset solar disc in canyon gap on right-center horizon
	var sun_mesh := SphereMesh.new()
	sun_mesh.radius = 10.5
	sun_mesh.height = 21.0
	var sun_orb := MeshInstance3D.new()
	sun_orb.name = "HorizonSunOrb"
	sun_orb.mesh = sun_mesh
	sun_orb.material_override = _mat
	sun_orb.position = Vector3(24.0, 2.0, -210.0)
	sun_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky_node.add_child(sun_orb)
	if DisplayServer.get_name() != "headless":
		sun_orb.set_instance_shader_parameter("instance_tint", Color(1.0, 0.92, 0.62))
		sun_orb.set_instance_shader_parameter("instance_emission", 3.8)

	var rng := RandomNumberGenerator.new()
	rng.seed = 2077
	var tower_near := Color(0.18, 0.16, 0.30)
	var tower_far := Color(0.24, 0.20, 0.36)
	var win_amber := Color(1.0, 0.72, 0.32)
	var win_cyan := Color(0.26, 0.88, 1.0)

	for i in range(44):
		var tx: float = lerpf(-95.0, 130.0, float(i) / 43.0) + rng.randf_range(-2.0, 2.0)
		var tz: float = -40.0 - rng.randf_range(0.0, 135.0)
		var h: float = rng.randf_range(24.0, 74.0) * (1.0 + maxf(0.0, (-tz - 60.0) / 150.0))
		# Carve open skyline gaps in front of the Sun (X~24) and Orbital Halo Spire (X~68)
		if absf(tx - 24.0) < 12.0 or absf(tx - 68.0) < 16.0:
			h = minf(h, 46.0)
		var w: float = rng.randf_range(7.0, 15.0)
		var base_y: float = -42.0 + h * 0.5
		var col := tower_near if tz > -85.0 else tower_far
		var t_inst := _box(
			"SkyTower_%d" % i, Vector3(w, h, w), Vector3(tx, base_y, tz), col, sky_node
		)
		t_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i % 2 == 0:
			var wc := win_amber if (i % 4 == 0) else win_cyan
			var strip := _box(
				"WinStrip_%d" % i, Vector3(w * 0.65, 0.8, 0.4),
				Vector3(tx, base_y + h * 0.36, tz + w * 0.52), wc, sky_node, 1.4
			)
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Iconic Twin-Pylon Orbital Halo Spire cleanly framed in upper-right open sky
	var spire_pos := Vector3(68.0, -56.0, -148.0)
	var spire := Node3D.new()
	spire.name = "OrbitalHaloSpire"
	spire.position = spire_pos
	sky_node.add_child(spire)

	_box("SpirePylonL", Vector3(6.5, 118.0, 6.5), Vector3(-4.2, 59.0, 0), tower_near, spire)
	_box("SpirePylonR", Vector3(5.2, 132.0, 5.2), Vector3(4.2, 66.0, -1.5), tower_near, spire)
	_box("SpireNeedle", Vector3(1.1, 24.0, 1.1), Vector3(4.2, 138.0, -1.5), win_cyan, spire, 1.9)
	_box("SpireBridge", Vector3(11.0, 3.2, 4.4), Vector3(0.0, 92.0, 0), tower_far, spire)

	var torus := TorusMesh.new()
	torus.inner_radius = 23.0
	torus.outer_radius = 27.5
	torus.rings = 32
	torus.ring_segments = 12
	_halo_ring = MeshInstance3D.new()
	_halo_ring.name = "HaloOrbitalRing"
	_halo_ring.mesh = torus
	_halo_ring.material_override = _mat
	_halo_ring.position = Vector3(0.0, 102.0, 0.0)
	_halo_ring.rotation_degrees = Vector3(12.0, 0.0, -10.0)
	_halo_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spire.add_child(_halo_ring)
	if DisplayServer.get_name() != "headless":
		_halo_ring.set_instance_shader_parameter("instance_tint", Color(0.55, 0.64, 0.84))
		_halo_ring.set_instance_shader_parameter("instance_emission", 0.9)


func _build_sunset_clouds() -> void:
	var cl_root := Node3D.new()
	cl_root.name = "MenuSkyClouds"
	add_child(cl_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 8088
	var cloud_col := Color(0.98, 0.68, 0.56)
	for ci in range(16):
		var cl := Node3D.new()
		cl.position = Vector3(
			rng.randf_range(-145.0, 155.0),
			rng.randf_range(46.0, 82.0),
			rng.randf_range(-195.0, -75.0),
		)
		cl_root.add_child(cl)
		_clouds.append(cl)
		for pi in range(3):
			var p := _box(
				"Cloud_%d_%d" % [ci, pi],
				Vector3(rng.randf_range(12.0, 24.0), rng.randf_range(2.6, 5.2), 6.0),
				Vector3((float(pi) - 1.0) * 9.0, rng.randf_range(-1.2, 1.5), 0.0),
				cloud_col, cl, 0.25
			)
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
