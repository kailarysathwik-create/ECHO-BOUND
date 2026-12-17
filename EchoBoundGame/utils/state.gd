class_name FSMState
extends Node

## Base FSMState class for the StateMachine.
## Keep physics transitions and velocity mutations inside physics_update(delta).

var state_machine: StateMachine


## Called when the state machine enters this state.
func enter() -> void:
	pass


## Called when the state machine exits this state.
func exit() -> void:
	pass


## Called every visual frame when this state is active (non-physics updates only).
func update(_delta: float) -> void:
	pass


## Called every physics frame when this state is active.
func physics_update(_delta: float) -> void:
	pass
