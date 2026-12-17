extends SceneTree

## Headless Godot 4.6 Asset Factory importer & reusable scene builder for SciFiCrate.
## Run:
##   Godot.exe --headless --path "S:\ECHO BOUND\EchoBoundGame"
##     --script "S:\ECHO BOUND\Tools\asset_factory\import_and_wrap_crate.gd"

const GLB_PATH: String = "res://assets/props/scifi_crate/scifi_crate.glb"
const SCENE_OUT: String = "res://assets/props/scifi_crate/SciFiCrate.tscn"
const CEL_SHADER_PATH: String = "res://shaders/cel_shaded.gdshader"
const OUTLINE_SHADER_PATH: String = "res://shaders/cel_outline.gdshader"


func _initialize() -> void:
	var exit_code: int = _run()
	quit(exit_code)


func _run() -> int:
	if not ResourceLoader.exists(GLB_PATH):
		printerr("ASSET_FACTORY_FAIL: GLB missing or not imported: ", GLB_PATH)
		return 1

	var glb_scene: PackedScene = ResourceLoader.load(GLB_PATH, "PackedScene")
	var cel_shader: Shader = ResourceLoader.load(CEL_SHADER_PATH, "Shader")
	var outline_shader: Shader = ResourceLoader.load(OUTLINE_SHADER_PATH, "Shader")
	if glb_scene == null or cel_shader == null:
		printerr("ASSET_FACTORY_FAIL: Failed loading GLB or cel shader.")
		return 1

	var build_res: Dictionary = _build_crate_body(glb_scene, cel_shader, outline_shader)
	var root := build_res.get("root") as StaticBody3D
	if root == null:
		return 1

	var packed := PackedScene.new()
	var pack_err := packed.pack(root)
	var aabb_size: Vector3 = build_res.get("aabb_size", Vector3.ZERO)
	var surf_count: int = build_res.get("mesh_count", 0)
	root.free()

	if pack_err != OK or ResourceSaver.save(packed, SCENE_OUT) != OK:
		printerr("ASSET_FACTORY_FAIL: Failed packing or saving ", SCENE_OUT)
		return 1

	if not _verify_saved_scene():
		return 1

	print(
		"GODOT_ASSET_OK scene=%s aabb_size=%s surfaces_checked=%d"
		% [SCENE_OUT, str(aabb_size), surf_count]
	)
	return 0


func _build_crate_body(
	glb_scene: PackedScene, cel_shader: Shader, outline_shader: Shader
) -> Dictionary:
	var outline_mat: ShaderMaterial = null
	if outline_shader != null:
		outline_mat = ShaderMaterial.new()
		outline_mat.shader = outline_shader
		outline_mat.set_shader_parameter("outline_color", Color(0.03, 0.03, 0.06, 1.0))
		outline_mat.set_shader_parameter("outline_width", 0.004)
		outline_mat.set_shader_parameter("max_width", 0.025)

	var root := StaticBody3D.new()
	root.name = "SciFiCrate"
	var model_root := glb_scene.instantiate()
	model_root.name = "VisualModel"
	root.add_child(model_root)
	_assign_owner(model_root, root)

	var mesh_instances: Array[MeshInstance3D] = []
	_collect_meshes(model_root, mesh_instances)
	if mesh_instances.is_empty():
		printerr("ASSET_FACTORY_FAIL: No MeshInstance3D found inside imported GLB!")
		root.free()
		return {}

	var combined_aabb := _apply_cel_overrides(mesh_instances, cel_shader, outline_mat)
	var col_shape := CollisionShape3D.new()
	col_shape.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = combined_aabb.size
	col_shape.shape = box
	col_shape.position = combined_aabb.get_center()
	root.add_child(col_shape)
	col_shape.owner = root

	return {"root": root, "aabb_size": combined_aabb.size, "mesh_count": mesh_instances.size()}


func _apply_cel_overrides(
	mesh_instances: Array[MeshInstance3D], cel_shader: Shader, outline_mat: ShaderMaterial
) -> AABB:
	var combined := AABB()
	var first := true
	for mi in mesh_instances:
		if mi.mesh == null:
			continue
		var aabb := mi.mesh.get_aabb()
		combined = aabb if first else combined.merge(aabb)
		first = false
		for i in range(mi.mesh.get_surface_count()):
			var mat := mi.mesh.surface_get_material(i)
			var mat_name := mat.resource_name if mat != null else ""
			mi.set_surface_override_material(
				i, _create_slot_material(mat_name, cel_shader, outline_mat)
			)
	return combined


func _create_slot_material(
	mat_name: String, cel_shader: Shader, outline_mat: ShaderMaterial
) -> ShaderMaterial:
	var cel := ShaderMaterial.new()
	cel.shader = cel_shader
	if "Trim" in mat_name:
		cel.set_shader_parameter("base_color", Color(0.11, 0.13, 0.18, 1.0))
		cel.set_shader_parameter("rim_strength", 0.25)
	elif "Emissive" in mat_name:
		cel.set_shader_parameter("base_color", Color(0.12, 0.88, 1.0, 1.0))
		cel.set_shader_parameter("emission_color", Color(0.15, 0.90, 1.0, 1.0))
		cel.set_shader_parameter("emission_energy", 1.8)
		cel.set_shader_parameter("rim_strength", 0.6)
	else:
		cel.set_shader_parameter("base_color", Color(0.24, 0.30, 0.40, 1.0))
		cel.set_shader_parameter("rim_strength", 0.35)
		if outline_mat != null:
			cel.next_pass = outline_mat
	return cel


func _verify_saved_scene() -> bool:
	var verify_scene: PackedScene = ResourceLoader.load(
		SCENE_OUT, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE
	)
	if verify_scene == null:
		printerr("ASSET_FACTORY_FAIL: Failed to reload saved scene ", SCENE_OUT)
		return false
	var instance := verify_scene.instantiate()
	if instance == null:
		printerr("ASSET_FACTORY_FAIL: Failed to instantiate saved scene ", SCENE_OUT)
		return false
	var child_col := instance.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var ok := child_col != null and child_col.shape != null
	if not ok:
		printerr("ASSET_FACTORY_FAIL: Saved scene missing CollisionShape3D!")
	instance.free()
	return ok


func _assign_owner(node: Node, owner_root: Node) -> void:
	node.owner = owner_root
	for child in node.get_children():
		_assign_owner(child, owner_root)


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		_collect_meshes(child, out)
