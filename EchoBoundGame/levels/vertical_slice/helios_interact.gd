extends RefCounted


# Reusable interaction architecture for objects in the interactable group.
# Each object stores a reach radius, prompt height, and use(game) method.
class Base:
	extends Node3D
	var reach := 2.2
	var prompt_y := 1.8
	var busy := false

	func _init() -> void:
		add_to_group("interactable", true)

	func can_use(_game) -> bool:
		return not busy

	func use(_game) -> void:
		pass


class Terminal:
	extends Base
	var lines: Array[String] = []
	var i := 0

	func use(game) -> void:
		game.say(lines[i % lines.size()], 4.0)
		i += 1


class Vending:
	extends Base
	var screen: Node3D

	func use(game) -> void:
		busy = true
		game.say("Vending unit: item dispensed (1.2 cr)", 2.5)
		var can := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.06
		m.bottom_radius = 0.06
		m.height = 0.2
		can.mesh = m
		can.material_override = game.mat("paint_orange")
		can.position = Vector3(0, 1.1, 0.3)
		add_child(can)
		var tw := create_tween()
		tw.tween_property(can, "position:y", 0.45, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(
			Tween.EASE_IN
		)
		tw.tween_interval(1.0)
		tw.tween_callback(can.queue_free)
		tw.tween_callback(func(): busy = false)


class Door:
	extends Base
	var leaf: AnimatableBody3D
	var open := false
	var locked := false
	var light: MeshInstance3D

	func use(game) -> void:
		if locked:
			game.say("Access denied: Level 3 clearance required", 2.5)
			return
		busy = true
		open = not open
		var tw := create_tween()
		tw.tween_property(leaf, "position:y", 2.3 if open else 0.0, 0.7).set_trans(
			Tween.TRANS_CUBIC
		)
		tw.tween_callback(func(): busy = false)


class Lift:
	extends Base
	var platform: AnimatableBody3D
	var low := 0.0
	var high := 21.0
	var up := false

	func can_use(game) -> bool:
		var d: Vector3 = game.player.global_position - platform.global_position
		return not busy and Vector2(d.x, d.z).length() < 1.7 and absf(d.y) < 1.2

	func use(game) -> void:
		busy = true
		up = not up
		game.say("Service lift: %s" % ("roof level" if up else "ground level"), 2.0)
		var tw := create_tween()
		(
			tw
			. tween_property(platform, "position:y", high if up else low, 5.0)
			. set_trans(Tween.TRANS_SINE)
			. set_ease(Tween.EASE_IN_OUT)
		)
		tw.tween_callback(func(): busy = false)


class EchoTrace:
	extends Base
	var fragment := ""
	var found := false

	func use(game) -> void:
		if found:
			game.say(fragment, 3.0)
			return
		found = true
		game.echoes += 1
		game.pulse_screen(Color(0.3, 0.6, 1.0, 0.35))
		game.say("[ECHO] " + fragment, 6.0)
		var ring := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.9
		t.outer_radius = 1.0
		ring.mesh = t
		ring.material_override = game.mat("echo")
		ring.position.y = 1.0
		add_child(ring)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(ring, "scale", Vector3(5, 5, 5), 1.2)
		tw.tween_property(ring, "position:y", 2.5, 1.2)
		tw.chain().tween_callback(ring.queue_free)


class DialogueNPC:
	extends Base
	var dialogue_ui: CanvasLayer
	var tree: Dictionary = {}

	func use(_game) -> void:
		if dialogue_ui and not tree.is_empty():
			dialogue_ui.call("start_dialogue", tree, "root")
