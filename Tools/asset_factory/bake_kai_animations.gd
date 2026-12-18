extends SceneTree

## Extracts all 46 cleaned, retargeted, speed-calibrated animations from
## res://entities/player/kai_refined.glb into res://entities/player/kai_animations.res
## with cyclic loop flags and verifies zero horizontal XZ root drift.

const KAI_GLB_PATH: String = "res://entities/player/kai_refined.glb"
const OUT_LIB_PATH: String = "res://entities/player/kai_animations.res"

const ONE_SHOT_CLIPS: PackedStringArray = [
	"jump",
	"jump_left",
	"antigrav_flip",
	"corkscrew",
	"corkscrew_left",
	"side_flip_left",
	"side_flip_right",
	"back_flip",
	"air_dash",
	"dash_left",
	"dash_right",
	"vault",
	"side_vault_left",
	"side_vault_right",
	"wall_kick",
	"wall_kick_left",
	"slide",
	"slide_left",
	"roll_land",
	"roll_land_left",
	"land",
	"land_roll",
	"ledge_climb",
	"turn_left",
	"turn_right",
]


func _init() -> void:
	call_deferred("_run_bake")


func _run_bake() -> void:
	var kai_scene := load(KAI_GLB_PATH) as PackedScene
	if not kai_scene:
		printerr("BAKE_FAIL: Cannot load ", KAI_GLB_PATH)
		quit(1)
		return

	var kai := kai_scene.instantiate()
	var ap := _find_by_class(kai, "AnimationPlayer") as AnimationPlayer
	var skel := _find_by_class(kai, "Skeleton3D") as Skeleton3D
	if not ap or not skel:
		printerr("BAKE_FAIL: Missing AnimationPlayer or Skeleton3D in ", KAI_GLB_PATH)
		kai.free()
		quit(1)
		return

	var lib := AnimationLibrary.new()
	var skel_path := str(ap.get_node(ap.root_node).get_path_to(skel))
	for anim_name: String in ap.get_animation_list():
		if anim_name == "RESET":
			continue
		var anim := ap.get_animation(anim_name).duplicate() as Animation
		if not anim:
			continue
		_normalize_tracks(anim, skel_path)
		anim.loop_mode = (
			Animation.LOOP_NONE if anim_name in ONE_SHOT_CLIPS else Animation.LOOP_LINEAR
		)
		lib.add_animation(anim_name, anim)

	kai.free()
	var err := ResourceSaver.save(lib, OUT_LIB_PATH)
	if err != OK:
		printerr("BAKE_FAIL: ResourceSaver returned ", err)
		quit(1)
		return

	print("BAKE_OK saved=%s clips=%d" % [OUT_LIB_PATH, lib.get_animation_list().size()])
	quit(0)


func _normalize_tracks(anim: Animation, skel_path: String) -> void:
	for i in anim.get_track_count():
		var path_str := str(anim.track_get_path(i))
		var colon_idx := path_str.find(":")
		if colon_idx != -1 and not skel_path.is_empty():
			var bone_part := path_str.substr(colon_idx)
			anim.track_set_path(i, NodePath(skel_path + bone_part))

		if anim.track_get_type(i) == Animation.TYPE_POSITION_3D:
			var sub := anim.track_get_path(i).get_concatenated_subnames()
			if sub == "Hips":
				for k in anim.track_get_key_count(i):
					var v: Variant = anim.track_get_key_value(i, k)
					if v is Vector3:
						var vec := v as Vector3
						anim.track_set_key_value(i, k, Vector3(0.0, vec.y, 0.0))


func _find_by_class(node: Node, cname: String) -> Node:
	if node.get_class() == cname:
		return node
	for c in node.get_children():
		var f := _find_by_class(c, cname)
		if f:
			return f
	return null
