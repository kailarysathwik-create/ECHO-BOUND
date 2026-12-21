class_name FocusManager
extends Node
## Centralized, resource-driven Parkour Focus system for Kai Vance.
## Rewards clean traversal chains without restricting basic parkour movement.

signal focus_changed(current: float, max_value: float, delta: float)
signal focus_depleted

@export var max_focus: float = 100.0
@export var start_focus: float = 35.0
@export var idle_decay_per_sec: float = 2.0
@export var surge_cost_per_sec: float = 22.0
@export var dash_bonus_cost: float = 14.0

var current_focus: float = 35.0
var last_change_time: float = 0.0
var _drain_active: bool = false


func _ready() -> void:
	current_focus = clampf(start_focus, 0.0, max_focus)
	focus_changed.emit(current_focus, max_focus, 0.0)


func gain(amount: float) -> void:
	if amount <= 0.0:
		return
	var prev: float = current_focus
	current_focus = minf(max_focus, current_focus + amount)
	var diff: float = current_focus - prev
	if diff > 0.01:
		last_change_time = Time.get_ticks_msec() * 0.001
		focus_changed.emit(current_focus, max_focus, diff)


func spend(amount: float) -> bool:
	if amount <= 0.0 or current_focus < amount:
		return false
	current_focus = maxf(0.0, current_focus - amount)
	last_change_time = Time.get_ticks_msec() * 0.001
	focus_changed.emit(current_focus, max_focus, -amount)
	if current_focus <= 0.01:
		focus_depleted.emit()
	return true


func drain(delta: float, surge_active: bool) -> bool:
	_drain_active = surge_active
	if surge_active:
		var cost: float = surge_cost_per_sec * delta
		if current_focus <= cost:
			current_focus = 0.0
			focus_changed.emit(current_focus, max_focus, -cost)
			focus_depleted.emit()
			return false
		current_focus -= cost
		focus_changed.emit(current_focus, max_focus, -cost)
		return true
	if current_focus > 0.0:
		var prev: float = current_focus
		current_focus = maxf(0.0, current_focus - idle_decay_per_sec * delta)
		if absf(current_focus - prev) > 0.01:
			focus_changed.emit(current_focus, max_focus, current_focus - prev)
	return true


func get_ratio() -> float:
	return clampf(current_focus / maxf(max_focus, 1.0), 0.0, 1.0)


func reward_combo(tag: String) -> void:
	var upper: String = tag.to_upper()
	if "VAULT" in upper:
		gain(16.0)
	elif "WALL RUN" in upper:
		gain(14.0)
	elif "WALL JUMP" in upper or "WALL LEAP" in upper:
		gain(18.0)
	elif "MANTLE" in upper or "PULL-UP" in upper:
		gain(12.0)
	elif "LEDGE HANG" in upper:
		gain(8.0)
	elif "POWER SLIDE" in upper or "SLIDE" in upper:
		gain(10.0)
	elif "ROLL" in upper or "PRECISION" in upper or "MAGLEV DODGE" in upper:
		gain(20.0)
	elif "FLOW" in upper or "FLIP" in upper:
		gain(12.0)
