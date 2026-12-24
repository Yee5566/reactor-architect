class_name ReactorStateMachine
extends RefCounted
## Authoritative Reactor State Machine managing all operational state transitions.

signal state_changed(old_state: State, new_state: State)

enum State {
	SHUTDOWN,
	REFUELING,
	ANALYZING,
	READY,
	STARTUP,
	OPERATING,
	WARNING,
	SCRAM,
	COOLDOWN,
	GAME_FAILURE,
}

const VALID_TRANSITIONS: Dictionary = {
	State.SHUTDOWN: [State.REFUELING, State.ANALYZING],
	State.REFUELING: [State.SHUTDOWN, State.ANALYZING],
	State.ANALYZING: [State.READY, State.REFUELING, State.SHUTDOWN],
	State.READY: [State.REFUELING, State.ANALYZING, State.STARTUP, State.SHUTDOWN],
	State.STARTUP: [State.OPERATING, State.WARNING, State.SCRAM, State.SHUTDOWN],
	State.OPERATING: [State.WARNING, State.SCRAM, State.COOLDOWN, State.SHUTDOWN],
	State.WARNING: [State.OPERATING, State.SCRAM, State.GAME_FAILURE],
	State.SCRAM: [State.COOLDOWN, State.GAME_FAILURE],
	State.COOLDOWN: [State.SHUTDOWN, State.WARNING, State.GAME_FAILURE],
	State.GAME_FAILURE: [State.SHUTDOWN],
}

const STATE_TRANSLATION_KEYS: Dictionary = {
	State.SHUTDOWN: "STATE_SHUTDOWN",
	State.REFUELING: "STATE_REFUELING",
	State.ANALYZING: "STATE_ANALYZING",
	State.READY: "STATE_READY",
	State.STARTUP: "STATE_STARTUP",
	State.OPERATING: "STATE_OPERATING",
	State.WARNING: "STATE_WARNING",
	State.SCRAM: "STATE_SCRAM",
	State.COOLDOWN: "STATE_COOLDOWN",
	State.GAME_FAILURE: "STATE_GAME_FAILURE",
}

var current_state: State = State.SHUTDOWN


func can_transition_to(target_state: State) -> bool:
	if target_state == current_state:
		return true
	var allowed: Array = VALID_TRANSITIONS.get(current_state, [])
	return target_state in allowed


func transition_to(target_state: State) -> bool:
	if target_state == current_state:
		return true
	if not can_transition_to(target_state):
		return false
	var old_state := current_state
	current_state = target_state
	state_changed.emit(old_state, current_state)
	return true


func can_refuel() -> bool:
	return current_state in [State.SHUTDOWN, State.REFUELING, State.READY]


func get_state_translation_key() -> String:
	return String(STATE_TRANSLATION_KEYS.get(current_state, "STATE_SHUTDOWN"))


func reset_to_shutdown() -> void:
	var old_state := current_state
	current_state = State.SHUTDOWN
	if old_state != current_state:
		state_changed.emit(old_state, current_state)
