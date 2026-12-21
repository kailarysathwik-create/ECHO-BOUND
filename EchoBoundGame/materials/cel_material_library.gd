class_name CelMaterialLibrary
extends RefCounted
## Shared Phase A Cel-Shading Material Library preventing duplicate ShaderMaterial compilations.

const MAT_ARCHITECTURE := preload("res://materials/cel_architecture.tres")
const MAT_PROP_OUTLINED := preload("res://materials/cel_prop_outlined.tres")
const MAT_PARKOUR_SURFACE := preload("res://materials/cel_parkour_surface.tres")
const MAT_CHARACTER_VERTEX := preload("res://materials/cel_character_vertex.tres")
const MAT_WATER := preload("res://materials/cel_water.tres")

static var _sculta_mat_cache: Dictionary = {}


static func _get_cached_cel_mat(
	tint: Color,
	use_vtx: bool,
	emit_col: Color,
	emit_energy: float,
	spec_strength: float = 0.24,
	albedo_tex: Texture2D = null,
) -> ShaderMaterial:
	var tex_key: String = albedo_tex.resource_path if albedo_tex else "none"
	var key := "%s|%s|%s|%.2f|%.2f|%s" % [
		tint.to_html(), str(use_vtx), emit_col.to_html(), emit_energy, spec_strength, tex_key
	]
	if _sculta_mat_cache.has(key):
		return _sculta_mat_cache[key] as ShaderMaterial
	var dup := MAT_PROP_OUTLINED.duplicate() as ShaderMaterial
	dup.set_shader_parameter("base_color", tint)
	dup.set_shader_parameter("use_vertex_color", use_vtx)
	dup.set_shader_parameter("emission_color", emit_col)
	dup.set_shader_parameter("emission_energy", emit_energy)
	dup.set_shader_parameter("specular_strength", spec_strength)
	if albedo_tex:
		dup.set_shader_parameter("albedo_texture", albedo_tex)
		dup.set_shader_parameter("has_albedo_texture", true)
	else:
		dup.set_shader_parameter("has_albedo_texture", false)
	_sculta_mat_cache[key] = dup
	return dup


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


static func apply_sculta_cel(
	root: Node, body_tint: Color = Color.WHITE, emissive_boost: float = 2.0
) -> void:
	if not root:
		return
	var rname: String = root.name.to_lower()
	var name_glows: bool = (
		"glow" in rname or "beacon" in rname or "screen" in rname or "core" in rname
	)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var inst := mi as MeshInstance3D
		if not inst or not inst.mesh:
			continue
		var mname: String = inst.name.to_lower()
		var inst_glows: bool = (
			name_glows or "glow" in mname or "beacon" in mname or "screen" in mname
		)
		var scount: int = inst.mesh.get_surface_count()
		for s_idx in scount:
			var surf_mat: Material = inst.mesh.surface_get_material(s_idx)
			var std := surf_mat as BaseMaterial3D
			var sname: String = surf_mat.resource_name if surf_mat else ""
			var use_vtx: bool = std != null and std.vertex_color_use_as_albedo
			var col: Color = std.albedo_color if std else Color.WHITE
			var is_char_slot: bool = (
				"Skin" in sname or "Jacket" in sname or "Coat" in sname
				or "Pants" in sname or "Hair" in sname or "Shoes" in sname
				or "Eye" in sname
			)
			var is_coat: bool = (
				"Jacket" in sname or "Coat" in sname or "Body" in sname
				or "Paint" in sname or "Hull" in sname or sname == "ScultaMat"
				or (scount == 1 and sname.is_empty())
			)
			if body_tint != Color.WHITE and is_coat:
				col = body_tint
			var alb_tex: Texture2D = std.albedo_texture if std else null
			var spec: float = 0.0 if is_char_slot else 0.24
			var slot_glows: bool = (
				inst_glows
				or sname.begins_with("M_Emissive")
				or "Visor" in sname
				or "Glow" in sname
				or "Screen" in sname
				or "Core" in sname
				or (std != null and std.emission_enabled)
			)
			var e_col: Color = std.emission if (std and std.emission_enabled) else col
			var e_energy: float = (
				maxf(std.emission_energy_multiplier if std else 0.0, emissive_boost)
				if slot_glows else 0.0
			)
			var cel := _get_cached_cel_mat(col, use_vtx, e_col, e_energy, spec, alb_tex)
			inst.set_surface_override_material(s_idx, cel)
		set_instance_look(inst, Color.WHITE, 0.0)
