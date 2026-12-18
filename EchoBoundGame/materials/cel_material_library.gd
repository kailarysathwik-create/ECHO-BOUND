class_name CelMaterialLibrary
extends RefCounted
## Shared Phase A Cel-Shading Material Library preventing duplicate ShaderMaterial compilations.

const MAT_ARCHITECTURE := preload("res://materials/cel_architecture.tres")
const MAT_PROP_OUTLINED := preload("res://materials/cel_prop_outlined.tres")
const MAT_PARKOUR_SURFACE := preload("res://materials/cel_parkour_surface.tres")
const MAT_CHARACTER_VERTEX := preload("res://materials/cel_character_vertex.tres")
const MAT_WATER := preload("res://materials/cel_water.tres")


static func architecture() -> ShaderMaterial:
	return MAT_ARCHITECTURE


static func prop_outlined() -> ShaderMaterial:
	return MAT_PROP_OUTLINED


static func parkour_surface() -> ShaderMaterial:
	return MAT_PARKOUR_SURFACE


static func character_vertex() -> ShaderMaterial:
	return MAT_CHARACTER_VERTEX


static func water() -> ShaderMaterial:
	return MAT_WATER


static func set_instance_look(
	mesh_inst: MeshInstance3D, tint: Color, emission: float = 0.0
) -> void:
	if not mesh_inst or DisplayServer.get_name() == "headless":
		return
	mesh_inst.set_instance_shader_parameter("instance_tint", tint)
	mesh_inst.set_instance_shader_parameter("instance_emission", emission)


static func apply_semantic_slots(root: Node, custom_palette: Dictionary = {}) -> void:
	if not root:
		return
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var inst := mi as MeshInstance3D
		if not inst or not inst.mesh:
			continue
		for s_idx in inst.mesh.get_surface_count():
			var surf_mat: Material = inst.mesh.surface_get_material(s_idx)
			var slot_name: String = surf_mat.resource_name if surf_mat else ""
			var target_mat: Material = MAT_PROP_OUTLINED
			if slot_name.begins_with("M_Emissive") or slot_name.contains("Neon"):
				inst.set_surface_override_material(s_idx, MAT_PARKOUR_SURFACE)
			elif slot_name.begins_with("M_Arch") or slot_name.begins_with("M_Wall"):
				inst.set_surface_override_material(s_idx, MAT_ARCHITECTURE)
			else:
				inst.set_surface_override_material(s_idx, target_mat)
			if custom_palette.has(slot_name):
				var entry: Dictionary = custom_palette[slot_name]
				set_instance_look(
					inst,
					entry.get("tint", Color.WHITE),
					float(entry.get("emission", 0.0)),
				)
