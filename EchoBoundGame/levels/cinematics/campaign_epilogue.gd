extends Node3D
## Refined 3D Campaign Epilogue — cel-shaded twilight rooftop overlooking the Helios Spire,
## Halo Ring, and drifting skyline clouds, opening free roam across the city.

const KAI_HERO_SCENE := preload("res://entities/player/kai_hero.glb")
const PARKOUR_MODEL_SCENE := preload("res://entities/player/parkour_moves.glb")
const KAI_ALBEDO_TEX := preload("res://entities/player/kai_albedo.png")
const ParkourVfxScript := preload("res://entities/player/parkour_vfx.gd")

const TOON_SHADER: String = (
	"shader_type spatial; render_mode specular_disabled;"
	+ " uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;"
	+ " uniform bool use_albedo_tex = false;"
	+ " void fragment(){ALBEDO = use_albedo_tex ? texture(albedo_tex, UV).rgb : COLOR.rgb;"
	+ " EMISSION=ALBEDO*0.16;}"
	+ " void light(){float n=dot(NORMAL,LIGHT);"
	+ " float b=n>0.55?1.0:(n>0.05?0.64:0.28);"
	+ " DIFFUSE_LIGHT+=LIGHT_COLOR*b*ATTENUATION/PI;}"
)
const OUTLINE_SHADER: String = (
	"shader_type spatial; render_mode unshaded, cull_front;"
	+ " void vertex(){VERTEX+=NORMAL*0.012;}"
	+ " void fragment(){ALBEDO=vec3(0.02,0.02,0.06);}"
)

var _elapsed: float = 0.0
var _clouds: Array[MeshInstance3D] = []

@onready var stage_root: Node3D = $StageRoot
@onready var cam: Camera3D = $EpilogueCamera
@onready var explore_button: Button = %ExploreButton
@onready var menu_button: Button = %MenuButton


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.current_state = gm.GameState.CUTSCENE
	_build_epilogue_scene()
	explore_button.pressed.connect(_explore_city)
	menu_button.pressed.connect(_return_to_menu)
	explore_button.grab_focus()


func _process(delta: float) -> void:
	_elapsed += delta
	if cam:
		var ang: float = sin(_elapsed * 0.22) * 0.16
		cam.position = Vector3(-1.4 + sin(ang) * 1.4, 2.05 + sin(_elapsed * 0.35) * 0.08, 4.4)
		cam.look_at(Vector3(1.4, 1.85, -18.0), Vector3.UP)
	for i in _clouds.size():
		_clouds[i].position.x += delta * (0.4 + float(i % 2) * 0.25)
		if _clouds[i].position.x > 48.0:
			_clouds[i].position.x = -48.0


func _build_epilogue_scene() -> void:
	# Rooftop terrace & parapet
	_add_box(Vector3(14.0, 1.0, 10.0), Vector3(0.0, -0.5, 0.0), Color(0.14, 0.16, 0.24))
	_add_box(Vector3(14.0, 0.85, 0.32), Vector3(0.0, 0.42, -4.8), Color(0.1, 0.12, 0.19))
	_add_box(Vector3(3.2, 0.12, 0.18), Vector3(0.6, 0.1, -4.55), Color(1.0, 0.68, 0.24), 2.2)

	# Stylized distant twilight skyline with glowing window strips, Helios Spire & Halo Ring
	var towers: Array = [
		[Vector3(-24.0, -6.0, -34.0), Vector3(11.0, 32.0, 9.0), false],
		[Vector3(-10.0, -4.0, -38.0), Vector3(9.0, 26.0, 8.0), true],
		[Vector3(14.0, -5.0, -36.0), Vector3(10.0, 34.0, 9.0), false],
		[Vector3(28.0, -6.0, -32.0), Vector3(12.0, 29.0, 9.0), true],
	]
	for t: Array in towers:
		var pos: Vector3 = t[0]
		var sz: Vector3 = t[1]
		_add_box(sz, pos, Color(0.09, 0.12, 0.22))
		var wc: Color = Color(1.0, 0.72, 0.34) if bool(t[2]) else Color(0.24, 0.88, 1.0)
		for row: float in [0.12, 0.26, 0.38]:
			_add_box(
				Vector3(sz.x * 0.62, 0.35, sz.z + 0.15),
				pos + Vector3(0.0, sz.y * row, 0.0),
				wc,
				1.7
			)

	_add_box(Vector3(7.0, 62.0, 7.0), Vector3(3.0, 6.0, -56.0), Color(0.08, 0.11, 0.2))
	_add_box(Vector3(1.1, 18.0, 1.1), Vector3(3.0, 42.0, -56.0), Color(0.26, 0.9, 1.0), 2.8)
	var halo := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 11.0
	torus.outer_radius = 13.0
	torus.rings = 28
	halo.mesh = torus
	halo.position = Vector3(3.0, 26.0, -56.0)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.14, 0.24, 0.38)
	hmat.emission_enabled = true
	hmat.emission = Color(0.18, 0.78, 1.0)
	hmat.emission_energy_multiplier = 0.65
	hmat.roughness = 0.85
	halo.material_override = hmat
	stage_root.add_child(halo)

	# Drifting sunset-lit clouds
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud_mat.albedo_color = Color(0.95, 0.62, 0.56, 0.62)
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for ci in 4:
		var cl := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(14.0 + float(ci) * 3.0, 1.8, 4.0)
		cl.mesh = bm
		cl.material_override = cloud_mat
		cl.position = Vector3(-34.0 + float(ci) * 22.0, 19.0 + float(ci % 2) * 4.0, -68.0)
		stage_root.add_child(cl)
		_clouds.append(cl)

	# Hero Kai gazing out across Helios
	_spawn_kai_silhouette()


func _add_box(sz: Vector3, pos: Vector3, tint: Color, emit: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	stage_root.add_child(mi)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = tint
	sm.roughness = 0.96
	if emit > 0.0:
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.emission_enabled = true
		sm.emission = tint
		sm.emission_energy_multiplier = emit
	mi.material_override = sm


func _spawn_kai_silhouette() -> void:
	var use_hero: bool = KAI_HERO_SCENE != null
	var kai := (KAI_HERO_SCENE if use_hero else PARKOUR_MODEL_SCENE).instantiate() as Node3D
	if not kai:
		return
	kai.position = Vector3(0.95, 0.0, -2.55)
	kai.rotation_degrees.y = 195.0
	stage_root.add_child(kai)

	var toon := ParkourVfxScript.make_shader(TOON_SHADER)
	if use_hero and KAI_ALBEDO_TEX:
		toon.set_shader_parameter("albedo_tex", KAI_ALBEDO_TEX)
		toon.set_shader_parameter("use_albedo_tex", true)
	toon.next_pass = ParkourVfxScript.make_shader(OUTLINE_SHADER)
	for mi in kai.find_children("*", "MeshInstance3D", true, false):
		if mi is MeshInstance3D:
			(mi as MeshInstance3D).material_override = toon

	var src := PARKOUR_MODEL_SCENE.instantiate()
	var sap := src.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	if use_hero:
		var skel := kai.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var ap := AnimationPlayer.new()
		kai.add_child(ap)
		var spath := str(kai.get_path_to(skel))
		var lib := AnimationLibrary.new()
		for aname: String in ["idle_relaxed", "idle"]:
			if sap.has_animation(aname):
				var dup := sap.get_animation(aname).duplicate(true) as Animation
				for ti in dup.get_track_count():
					var pstr := str(dup.track_get_path(ti))
					var ci := pstr.find(":")
					if ci != -1:
						dup.track_set_path(ti, NodePath(spath + pstr.substr(ci)))
				dup.loop_mode = Animation.LOOP_LINEAR
				lib.add_animation(aname, dup)
		ap.add_animation_library("", lib)
		if ap.has_animation("idle_relaxed"):
			ap.play("idle_relaxed")
		elif ap.has_animation("idle"):
			ap.play("idle")
	src.free()


func _explore_city() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.advance_campaign(gm.CampaignStage.EPILOGUE):
		return
	if gm:
		gm.start_standalone(gm.VERTICAL_SLICE_SCENE, true)
	else:
		get_tree().change_scene_to_file("res://levels/vertical_slice/VerticalSliceLevel.tscn")


func _return_to_menu() -> void:
	get_tree().change_scene_to_file("res://ui/MainMenu.tscn")
