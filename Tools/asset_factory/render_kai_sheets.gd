extends SceneTree
## Render the real Kai mesh in front, side and three-quarter views for every clip.
## Pass an absolute output directory after --. Requires a rendering display.

const MODEL := preload("res://entities/player/kai_refined.glb")
const PLAYER_SCRIPT := preload("res://entities/player/player.gd")
const LIBS := [
	preload("res://entities/player/animations/kai_normal.res"),
	preload("res://entities/player/animations/kai_moderate.res"),
	preload("res://entities/player/animations/kai_hyper.res"),
]
const TIERS := ["normal", "moderate", "hyper"]
const PHASES := [0.25, 0.65]

var _viewport: SubViewport
var _players: Array[AnimationPlayer] = []

func _initialize() -> void:
	call_deferred("_render")

func _render() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Provide an output directory and a rendering display")
		quit(1)
		return
	var output: String = args[0]
	var limit := int(args[1]) if args.size() > 1 else 1000
	DirAccess.make_dir_recursive_absolute(output)
	_setup_stage()
	var records: Array[Dictionary] = []
	for tier in LIBS.size():
		var lib: AnimationLibrary = LIBS[tier]
		for ap: AnimationPlayer in _players:
			if ap.has_animation_library(""):
				ap.remove_animation_library("")
			ap.add_animation_library("", lib.duplicate() as AnimationLibrary)
		var names := lib.get_animation_list()
		names.sort()
		for index in mini(names.size(), limit):
			var name: String = names[index]
			var clip := lib.get_animation(name)
			for phase in PHASES.size():
				for ap: AnimationPlayer in _players:
					ap.play(name, 0.0)
					ap.seek(clip.length * PHASES[phase], true)
					ap.pause()
				await RenderingServer.frame_post_draw
				var image := _viewport.get_texture().get_image()
				var file := "%s_%03d_%d.png" % [TIERS[tier], index, phase]
				image.save_png(output.path_join(file))
			records.append({"tier": TIERS[tier], "index": index, "clip": name})
		print("Rendered ", TIERS[tier], " clips: ", mini(names.size(), limit))
	var file := FileAccess.open(output.path_join("index.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(records, "\t"))
	quit()

func _setup_stage() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(720, 220)
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	var world := Node3D.new()
	_viewport.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.075, 0.10, 0.16)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.65, 0.72, 0.90)
	env.environment.ambient_light_energy = 0.65
	world.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48, -30, 0)
	light.light_energy = 1.2
	world.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.25
	world.add_child(camera)
	camera.position = Vector3(0, 1.05, 5)
	camera.look_at(Vector3(0, 0.88, 0))
	camera.current = true
	var shader := Shader.new()
	shader.code = PLAYER_SCRIPT.TOON
	var outline := ShaderMaterial.new()
	outline.shader = Shader.new()
	outline.shader.code = PLAYER_SCRIPT.OUTLINE
	for i in 3:
		var model := MODEL.instantiate() as Node3D
		world.add_child(model)
		model.position.x = float(i - 1) * 2.1
		model.rotation.y = [0.0, PI * 0.5, PI * 0.25][i]
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			var original := mesh.get_active_material(0) as BaseMaterial3D
			var material := ShaderMaterial.new()
			material.shader = shader
			if original and original.albedo_texture:
				material.set_shader_parameter("albedo_tex", original.albedo_texture)
				material.set_shader_parameter("use_albedo_tex", true)
			material.next_pass = outline
			mesh.material_override = material
		var ap := AnimationPlayer.new()
		model.add_child(ap)
		ap.root_node = NodePath("..")
		_players.append(ap)
