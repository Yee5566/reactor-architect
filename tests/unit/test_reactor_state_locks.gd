extends RefCounted
## Unit tests for ReactorStateMachine transitions and refueling lock enforcement.


func test_state_transitions_and_refuel_locks() -> Array:
	var errors: Array = []
	var ctrl := ReactorController.new()
	var def := load("res://data/reactors/nuscale_smr.tres") as ReactorDefinition
	ctrl.load_reactor_definition(def)
	var handling := FuelHandling.new()
	handling.setup(ctrl, null)

	# Illegal jump directly from SHUTDOWN to OPERATING must be blocked
	if ctrl.request_transition_state(ReactorStateMachine.State.OPERATING):
		errors.append("Should not allow direct transition SHUTDOWN -> OPERATING")

	# Valid startup path: SHUTDOWN -> ANALYZING -> READY -> STARTUP -> OPERATING
	if not ctrl.request_transition_state(ReactorStateMachine.State.ANALYZING):
		errors.append("Failed SHUTDOWN -> ANALYZING")
	# Refueling must be locked during ANALYZING
	var during_analyze := handling.pick_up_from_storage(&"FUEL_L")
	if during_analyze["ok"] or during_analyze["reason"] != "REACTOR_STATE_LOCKED":
		errors.append("Refueling must be locked during ANALYZING")

	if not ctrl.request_transition_state(ReactorStateMachine.State.READY):
		errors.append("Failed ANALYZING -> READY")
	if not ctrl.request_transition_state(ReactorStateMachine.State.STARTUP):
		errors.append("Failed READY -> STARTUP")
	if not ctrl.request_transition_state(ReactorStateMachine.State.OPERATING):
		errors.append("Failed STARTUP -> OPERATING")

	# Refueling must be strictly locked during OPERATING
	var during_op := handling.pick_up_from_storage(&"FUEL_M")
	if during_op["ok"] or during_op["reason"] != "REACTOR_STATE_LOCKED":
		errors.append("Refueling must be locked during OPERATING")

	# SCRAM -> COOLDOWN -> SHUTDOWN unlocks refueling again
	if not ctrl.request_transition_state(ReactorStateMachine.State.SCRAM):
		errors.append("Failed OPERATING -> SCRAM")
	if ctrl.can_modify_core():
		errors.append("Core modification must remain locked during SCRAM")
	if not ctrl.request_transition_state(ReactorStateMachine.State.COOLDOWN):
		errors.append("Failed SCRAM -> COOLDOWN")
	if ctrl.can_modify_core():
		errors.append("Core modification must remain locked during COOLDOWN")
	if not ctrl.request_transition_state(ReactorStateMachine.State.SHUTDOWN):
		errors.append("Failed COOLDOWN -> SHUTDOWN")
	if not ctrl.can_modify_core():
		errors.append("Core modification should be allowed again in SHUTDOWN")

	handling.free()
	ctrl.free()
	return errors
