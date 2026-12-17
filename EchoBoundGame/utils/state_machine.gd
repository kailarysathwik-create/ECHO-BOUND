class_name StateMachine
extends Node

## Generic State Machine to handle player and entity states.
## Tracks previous_state and emits state_changed for HUD/audio/VFX hooks.

signal state_changed(previous_name: String, current_name: String)

@export var initial_state: FSMState

var current_state: FSMState
var previous_state: FSMState
var states: Dictionary = {}


func _ready() -> void:
	if owner and not owner.is_node_ready():
		await owner.ready

	for child in get_children():
		if child is FSMState:
			states[child.name.to_lower()] = child
			child.state_machine = self

	if initial_state:
		current_state = initial_state
		initial_state.enter()


func _process(delta: float) -> void:
	if current_state:
		current_state.update(delta)


func _physics_process(delta: float) -> void:
	if current_state:
		current_state.physics_update(delta)


func change_state(state_name: String) -> void:
	var lower_name: String = state_name.to_lower()
	if not states.has(lower_name):
		push_error("State Machine: State not found - " + state_name)
		return

	var next_state: FSMState = states[lower_name]
	if next_state == current_state:
		return

	var prev_name: String = current_state.name if current_state else ""
	if current_state:
		current_state.exit()
		previous_state = current_state

	current_state = next_state
	current_state.enter()
	state_changed.emit(prev_name, current_state.name)


func get_current_state_name() -> String:
	return current_state.name if current_state else ""


func is_in_state(state_name: String) -> bool:
	return current_state != null and current_state.name.to_lower() == state_name.to_lower()
