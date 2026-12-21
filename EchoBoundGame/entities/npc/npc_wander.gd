class_name CityNPC
extends CharacterBody3D

## Helios City citizen/courier NPC driven by LimboAI Brain + NavigationAgent3D
## using sculpted Blender GLB humanoid rig + Sculta cel-shaded courier gear.

const CelLib := preload("res://materials/cel_material_library.gd")
const NPC_CITIZEN_SCENE := preload("res://assets/characters/npc_citizen.glb")
const COURIER_PACK_SCENE := preload("res://assets/characters/courier_pack.glb")

const OUTFIT_COLORS: Array[Color] = [
	Color(0.16, 0.76, 0.88),
	Color(0.92, 0.54, 0.18),
	Color(0.82, 0.28, 0.48),
	Color(0.28, 0.50, 0.90),
	Color(0.88, 0.92, 0.96),
]

@export var wander_speed: float = 2.4
@export var turn_speed: float = 8.0
@export var gravity_multiplier: float = 1.5

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var home_position: Vector3 = Vector3.ZERO
var behavior_mode: String = "IDLE"

var _desired_horizontal_vel: Vector3 = Vector3.ZERO
var _visual_rig: Node3D
var _anim_player: AnimationPlayer
var _last_clip: String = ""

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var bt_player: BTPlayer = $BTPlayer


func _ready() -> void:
	add_to_group(&"city_npc")
	home_position = global_position
	_build_citizen_rig()
	if bt_player and bt_player.blackboard:
		bt_player.blackboard.set_var(&"speed", wander_speed)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * gravity_multiplier * delta

	var alpha: float = 1.0 - exp(-10.0 * delta)
	velocity.x = lerpf(velocity.x, _desired_horizontal_vel.x, alpha)
	velocity.z = lerpf(velocity.z, _desired_horizontal_vel.z, alpha)
	move_and_slide()
	_animate_rig()


func move_along(direction: Vector3, speed: float, delta: float) -> void:
	_desired_horizontal_vel = direction * speed
	if direction.length_squared() > 0.01:
		var target_yaw: float = atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))


func look_toward(world_pos: Vector3, delta: float) -> void:
	var dir: Vector3 = world_pos - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.01:
		var target_yaw: float = atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))


func stop_horizontal() -> void:
	_desired_horizontal_vel = Vector3.ZERO


func set_behavior_mode(mode: String) -> void:
	behavior_mode = mode


func _animate_rig() -> void:
	if not _anim_player:
		return
	var horiz: float = Vector2(velocity.x, velocity.z).length()
	var clip: String = "idle"
	var spd: float = 1.0
	if horiz > 0.28:
		clip = "walk"
		spd = clampf(horiz / 2.2, 0.7, 1.45)
	elif behavior_mode == "WAVE" or behavior_mode == "CHEER":
		clip = "wave"
		spd = 1.3 if behavior_mode == "CHEER" else 1.0
	elif behavior_mode == "INSPECT":
		clip = "inspect"

	if _last_clip != clip and _anim_player.has_animation(clip):
		_last_clip = clip
		_anim_player.play(clip, 0.16)
	_anim_player.speed_scale = spd


func _build_citizen_rig() -> void:
	var rig := NPC_CITIZEN_SCENE.instantiate() as Node3D
	if not rig:
		return
	rig.name = "VisualRig"
	add_child(rig)
	_visual_rig = rig

	var p_idx: int = abs(int(home_position.x * 3.0 + home_position.z)) % OUTFIT_COLORS.size()
	var jacket_col: Color = OUTFIT_COLORS[p_idx]

	var base_cel := CelLib.character_vertex()
	var jacket_mat := CelLib.prop_outlined().duplicate() as ShaderMaterial
	if jacket_mat:
		jacket_mat.set_shader_parameter("base_color", jacket_col)
		jacket_mat.set_shader_parameter("use_vertex_color", false)

	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		var inst := mi as MeshInstance3D
		if not inst or not inst.mesh:
			continue
		for s_idx in inst.mesh.get_surface_count():
			var surf := inst.mesh.surface_get_material(s_idx)
			var sname: String = surf.resource_name if surf else ""
			if sname == "Jacket" and jacket_mat:
				inst.set_surface_override_material(s_idx, jacket_mat)
			else:
				inst.set_surface_override_material(s_idx, base_cel)
				if sname == "Visor" and DisplayServer.get_name() != "headless":
					CelLib.set_instance_look(inst, Color.WHITE, 1.8)

	var anims := rig.find_children("*", "AnimationPlayer", true, false)
	if not anims.is_empty():
		_anim_player = anims[0] as AnimationPlayer
		for cname: String in ["idle", "walk", "wave", "inspect"]:
			if _anim_player.has_animation(cname):
				_anim_player.get_animation(cname).loop_mode = Animation.LOOP_LINEAR
		if _anim_player.has_animation("idle"):
			_anim_player.play("idle")
			_last_clip = "idle"

	# Attach Sculta courier cyber-pack to alternate courier/runner citizens
	if p_idx % 2 == 0 and COURIER_PACK_SCENE and DisplayServer.get_name() != "headless":
		var skels := rig.find_children("*", "Skeleton3D", true, false)
		if not skels.is_empty():
			var skel := skels[0] as Skeleton3D
			var chest_idx: int = skel.find_bone("Chest")
			if chest_idx >= 0:
				var attach := BoneAttachment3D.new()
				attach.name = "NPCCourierPack"
				attach.bone_name = "Chest"
				skel.add_child(attach)
				var pack := COURIER_PACK_SCENE.instantiate() as Node3D
				if pack:
					pack.position = Vector3(0.0, 0.14, 0.16)
					pack.scale = Vector3.ONE * 0.78
					attach.add_child(pack)
					CelLib.apply_sculta_cel(pack, Color.WHITE, 1.6)
