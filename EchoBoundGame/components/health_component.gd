class_name HealthComponent
extends Node

signal health_changed(current_health: float, max_health: float)
signal died

@export var max_health: float = 100.0
@export var default_invuln_sec: float = 0.0

var current_health: float = 100.0
var is_dead: bool = false
var _invuln_t: float = 0.0


func _ready() -> void:
	current_health = max_health


func _process(delta: float) -> void:
	if _invuln_t > 0.0:
		_invuln_t = maxf(0.0, _invuln_t - delta)


func is_invulnerable() -> bool:
	return _invuln_t > 0.0


func take_damage(amount: float, invuln_sec: float = -1.0) -> void:
	if is_dead or amount <= 0.0 or _invuln_t > 0.0:
		return
	current_health = clampf(current_health - amount, 0.0, max_health)
	var grace: float = default_invuln_sec if invuln_sec < 0.0 else invuln_sec
	if grace > 0.0:
		_invuln_t = grace
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		is_dead = true
		died.emit()


func heal(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	current_health = clampf(current_health + amount, 0.0, max_health)
	health_changed.emit(current_health, max_health)


func heal_full() -> void:
	is_dead = false
	_invuln_t = 0.0
	current_health = max_health
	health_changed.emit(current_health, max_health)
