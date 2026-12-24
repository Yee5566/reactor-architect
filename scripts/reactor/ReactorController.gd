class_name ReactorController
extends Node
## Central coordinator for ReactorDefinition, CoreState, FuelInventory, ReactorStateMachine,
## ToyCoreSolver, GameKinetics, ThermalModel, and fixed-size real-time trend history.

signal reactor_loaded(reactor_def: ReactorDefinition)
signal reactor_state_changed(old_state: ReactorStateMachine.State, new_state: ReactorStateMachine.State)
signal core_slot_updated(coord: Vector2i, record: FuelAssemblyRecord)
signal analysis_invalidated(new_revision: int)
signal analysis_completed(result: SimulationResult)
signal telemetry_updated()
signal status_feedback(message_key: String, args: Array)
signal sfx_requested(sfx_name: String)

const HISTORY_CAPACITY: int = 180
const HISTORY_SAMPLE_INTERVAL: float = 0.25

@export var initial_reactor_definition: ReactorDefinition

var reactor_definition: ReactorDefinition
var core_state: CoreState = CoreState.new()
var state_machine: ReactorStateMachine = ReactorStateMachine.new()
var fuel_inventory: FuelInventory = FuelInventory.new()
var solver: ToyCoreSolver = ToyCoreSolver.new()
var kinetics: GameKinetics = GameKinetics.new()
var thermal: ThermalModel = ThermalModel.new()

var is_analysis_stale: bool = true
var last_simulation_result: SimulationResult = null
var previous_simulation_result: SimulationResult = null
var current_relative_power_percent: float = 0.0

# Fixed-length ring buffers for real-time Control Room trend charts (zero unbounded memory growth)
var history_power: PackedFloat32Array = PackedFloat32Array()
var history_decay: PackedFloat32Array = PackedFloat32Array()
var history_fuel_temp: PackedFloat32Array = PackedFloat32Array()
var history_coolant_temp: PackedFloat32Array = PackedFloat32Array()
var history_flow: PackedFloat32Array = PackedFloat32Array()
var history_reactivity: PackedFloat32Array = PackedFloat32Array()
var history_write_idx: int = 0
var history_count: int = 0

var _sample_accum: float = 0.0
var _startup_timer: float = 0.0
var _target_startup_rod: float = 0.25
var _warning_alarm_cooldown: float = 0.0


func _init() -> void:
	state_machine.state_changed.connect(_on_state_machine_changed)
	core_state.slot_changed.connect(_on_core_slot_changed)
	core_state.core_modified.connect(_on_core_modified)
	_init_history_buffers()


func _ready() -> void:
	if initial_reactor_definition != null:
		load_reactor_definition(initial_reactor_definition)


func _physics_process(delta: float) -> void:
	if reactor_definition == null:
		return
	var st := state_machine.current_state
	if st in [
		ReactorStateMachine.State.STARTUP,
		ReactorStateMachine.State.OPERATING,
		ReactorStateMachine.State.WARNING,
		ReactorStateMachine.State.SCRAM,
		ReactorStateMachine.State.COOLDOWN,
	]:
		_step_transients(delta)


func load_reactor_definition(p_def: ReactorDefinition) -> void:
	if p_def == null:
		push_error("ReactorController: Attempted to load null ReactorDefinition.")
		return
	reactor_definition = p_def
	state_machine.reset_to_shutdown()
	core_state.configure(reactor_definition.topology)
	fuel_inventory.initialize_from_reactor(reactor_definition)
	kinetics.reset_shutdown(0.0)
	thermal.reset_cold_shutdown()
	_init_history_buffers()
	is_analysis_stale = true
	last_simulation_result = null
	previous_simulation_result = null
	current_relative_power_percent = 0.0
	reactor_loaded.emit(reactor_definition)


func can_modify_core() -> bool:
	return state_machine.can_refuel()


func is_operating() -> bool:
	return state_machine.current_state in [
		ReactorStateMachine.State.STARTUP,
		ReactorStateMachine.State.OPERATING,
		ReactorStateMachine.State.WARNING,
	]


func request_load_assembly(coord: Vector2i, record: FuelAssemblyRecord) -> Dictionary:
	if not can_modify_core():
		status_feedback.emit("MSG_CANNOT_REFUEL_STATE", [])
		return {"ok": false, "reason": "REACTOR_STATE_LOCKED"}
	if record == null or not fuel_inventory.has_record(record.assembly_id):
		return {"ok": false, "reason": "UNKNOWN_ASSEMBLY"}
	var check := core_state.can_place_assembly(coord, record)
	if not check["ok"]:
		return check
	if state_machine.current_state != ReactorStateMachine.State.REFUELING:
		state_machine.transition_to(ReactorStateMachine.State.REFUELING)
	var placed := core_state.place_assembly(coord, record)
	return {"ok": placed, "reason": "" if placed else "PLACE_FAILED"}


func request_unload_assembly(coord: Vector2i) -> FuelAssemblyRecord:
	if not can_modify_core():
		status_feedback.emit("MSG_CANNOT_REFUEL_STATE", [])
		return null
	if not core_state.is_slot_occupied(coord):
		return null
	if state_machine.current_state != ReactorStateMachine.State.REFUELING:
		state_machine.transition_to(ReactorStateMachine.State.REFUELING)
	return core_state.remove_assembly(coord)


func request_clear_core_to_storage() -> int:
	if not can_modify_core():
		status_feedback.emit("MSG_CANNOT_REFUEL_STATE", [])
		return 0
	var removed := core_state.clear_all()
	for rec in removed:
		fuel_inventory.return_to_storage(rec)
	if core_state.get_loaded_count() == 0:
		state_machine.transition_to(ReactorStateMachine.State.SHUTDOWN)
	return removed.size()


func request_transition_state(target_state: ReactorStateMachine.State) -> bool:
	return state_machine.transition_to(target_state)


func create_core_snapshot() -> CoreSnapshot:
	return core_state.create_snapshot(reactor_definition)


func run_core_analysis(emit_toast: bool = true) -> SimulationResult:
	## Runs ToyCoreSolver on an immutable snapshot of the current (partial or full) core.
	## Empty valid slots automatically participate as Water Moderator.
	if is_operating():
		return last_simulation_result

	var prev_state := state_machine.current_state
	if state_machine.can_transition_to(ReactorStateMachine.State.ANALYZING):
		state_machine.transition_to(ReactorStateMachine.State.ANALYZING)

	var snap := create_core_snapshot()
	var res := solver.solve(snap)
	if not Engine.is_editor_hint() and PerformanceMonitor != null:
		PerformanceMonitor.record_solver_time_ms(res.calculation_time_ms)

	if res.configuration_revision != core_state.configuration_revision:
		return res

	if last_simulation_result != null and last_simulation_result.is_valid():
		previous_simulation_result = last_simulation_result
	last_simulation_result = res
	is_analysis_stale = false

	if res.is_valid():
		kinetics.set_core_k_effective(res.educational_k_eff)
		state_machine.transition_to(ReactorStateMachine.State.READY)
		sfx_requested.emit("analyze")
		if emit_toast:
			var ppf_str := "%.2f" % res.assembly_ppf if not is_nan(res.assembly_ppf) else "N/A"
			status_feedback.emit("MSG_STAGE2_PREVIEW", [
				snap.configuration_revision,
				snap.loaded_count,
				snap.get_valid_slot_count(),
				res.educational_k_eff,
				ppf_str,
			])
	else:
		var fallback := ReactorStateMachine.State.REFUELING if core_state.get_loaded_count() > 0 else ReactorStateMachine.State.SHUTDOWN
		if state_machine.can_transition_to(fallback):
			state_machine.transition_to(fallback)
		elif state_machine.can_transition_to(prev_state):
			state_machine.transition_to(prev_state)
		if emit_toast and res.status == SimulationResult.Status.ZERO_FISSILE:
			status_feedback.emit("MSG_STARTUP_NO_FUEL", [])

	analysis_completed.emit(res)
	return res


func request_startup_with_current_core() -> Dictionary:
	## Allows startup with ANY partial or full core configuration (empty slots = water moderator).
	if is_operating():
		return {"ok": true, "reason": "ALREADY_OPERATING"}

	if is_analysis_stale or last_simulation_result == null or last_simulation_result.configuration_revision != core_state.configuration_revision:
		run_core_analysis(false)

	var res := last_simulation_result
	if res == null or res.status == SimulationResult.Status.ZERO_FISSILE:
		status_feedback.emit("MSG_STARTUP_NO_FUEL", [])
		return {"ok": false, "reason": "NO_FISSILE_FUEL"}

	if not res.is_valid():
		return {"ok": false, "reason": "ANALYSIS_INVALID"}

	if res.educational_k_eff < 1.0:
		status_feedback.emit("MSG_STARTUP_SUBCRITICAL", [res.educational_k_eff])
		sfx_requested.emit("warning")
		return {"ok": false, "reason": "SUBCRITICAL", "k_eff": res.educational_k_eff}

	if state_machine.current_state != ReactorStateMachine.State.READY:
		state_machine.transition_to(ReactorStateMachine.State.READY)

	kinetics.set_core_k_effective(res.educational_k_eff)
	# Choose an initial rod insertion slightly below critical withdrawal so startup ramps smoothly
	_target_startup_rod = clampf(kinetics.core_base_reactivity / GameKinetics.MAX_ROD_WORTH * 0.55, 0.12, 0.65)
	_startup_timer = 0.0
	kinetics.begin_startup(0.75)
	state_machine.transition_to(ReactorStateMachine.State.STARTUP)
	sfx_requested.emit("startup")
	_record_history_sample()

	var fuel_count := int(res.solver_diagnostics.get("fissile_slots", core_state.get_loaded_count()))
	var water_count := int(res.solver_diagnostics.get("water_moderator_slots", 0))
	status_feedback.emit("MSG_STARTUP_SUCCESS", [
		fuel_count,
		water_count,
		res.educational_k_eff,
		res.assembly_ppf,
	])
	return {"ok": true, "reason": "", "result": res}


func set_control_rod_insertion(insertion: float) -> void:
	if not is_operating():
		return
	kinetics.set_control_rod_insertion(insertion)
	if state_machine.current_state == ReactorStateMachine.State.STARTUP:
		_target_startup_rod = clampf(insertion, 0.0, 1.0)
	telemetry_updated.emit()


func set_cooling_capability(factor: float) -> void:
	thermal.set_cooling_capability(factor)
	telemetry_updated.emit()


func trigger_cooling_drop_test() -> void:
	## Educational abnormal event: simulates secondary heat-removal degradation to observe temperature feedback & RPS.
	thermal.set_cooling_capability(0.32)
	status_feedback.emit("MSG_COOLING_DROP_EVENT", [])
	sfx_requested.emit("warning")
	telemetry_updated.emit()


func trigger_rod_withdrawal_event() -> void:
	## Educational abnormal event: unexpected 18% rod withdrawal while operating.
	if not is_operating():
		return
	kinetics.set_control_rod_insertion(clampf(kinetics.control_rod_insertion - 0.18, 0.0, 1.0))
	status_feedback.emit("MSG_ROD_PERTURB_EVENT", [])
	sfx_requested.emit("warning")
	telemetry_updated.emit()


func request_scram(reason_key: String = "MSG_SCRAM_TRIGGERED") -> bool:
	if state_machine.current_state in [
		ReactorStateMachine.State.STARTUP,
		ReactorStateMachine.State.OPERATING,
		ReactorStateMachine.State.WARNING,
	]:
		kinetics.trigger_scram()
		state_machine.transition_to(ReactorStateMachine.State.SCRAM)
		state_machine.transition_to(ReactorStateMachine.State.COOLDOWN)
		status_feedback.emit(reason_key, [])
		sfx_requested.emit("scram")
		_record_history_sample()
		telemetry_updated.emit()
		return true
	return false


func request_complete_cooldown_to_shutdown() -> bool:
	if state_machine.current_state == ReactorStateMachine.State.COOLDOWN:
		kinetics.reset_shutdown(last_simulation_result.educational_k_eff if last_simulation_result != null else 0.0)
		thermal.reset_cold_shutdown()
		current_relative_power_percent = 0.0
		var ok := state_machine.transition_to(ReactorStateMachine.State.SHUTDOWN)
		telemetry_updated.emit()
		return ok
	return false


func get_criticality_translation_key() -> String:
	if last_simulation_result == null or not last_simulation_result.is_valid():
		return ""
	var k := last_simulation_result.educational_k_eff
	if absf(k - 1.0) < 0.005:
		return "CRIT_CRITICAL"
	return "CRIT_SUPERCRITICAL" if k > 1.0 else "CRIT_SUBCRITICAL"


func _step_transients(delta: float) -> void:
	var st := state_machine.current_state
	var ppf := 1.0
	if last_simulation_result != null and last_simulation_result.is_valid() and not is_nan(last_simulation_result.assembly_ppf):
		ppf = last_simulation_result.assembly_ppf

	if st == ReactorStateMachine.State.STARTUP:
		_startup_timer += delta
		var cur_rod := lerpf(kinetics.control_rod_insertion, _target_startup_rod, clampf(delta * 1.4, 0.0, 1.0))
		kinetics.set_control_rod_insertion(cur_rod)
		kinetics.step(delta, thermal.fuel_temp_index, thermal.coolant_temp_index, true)
		thermal.step(delta, kinetics.fission_power, ppf)
		if kinetics.fission_power >= 0.25 or _startup_timer >= 3.2:
			state_machine.transition_to(ReactorStateMachine.State.OPERATING)
	elif st in [ReactorStateMachine.State.OPERATING, ReactorStateMachine.State.WARNING]:
		kinetics.step(delta, thermal.fuel_temp_index, thermal.coolant_temp_index, true)
		thermal.step(delta, kinetics.fission_power, ppf)
		_evaluate_protection_system(delta, ppf)
	elif st == ReactorStateMachine.State.COOLDOWN:
		kinetics.step(delta, thermal.fuel_temp_index, thermal.coolant_temp_index, false)
		thermal.step(delta, kinetics.fission_power, ppf)
		if thermal.is_cooled_down():
			current_relative_power_percent = 0.0
			state_machine.transition_to(ReactorStateMachine.State.SHUTDOWN)

	current_relative_power_percent = clampf(thermal.total_thermal_power * 100.0, 0.0, 260.0)

	_sample_accum += delta
	if _sample_accum >= HISTORY_SAMPLE_INTERVAL:
		_sample_accum -= HISTORY_SAMPLE_INTERVAL
		_record_history_sample()
		telemetry_updated.emit()


func _evaluate_protection_system(delta: float, ppf: float) -> void:
	_warning_alarm_cooldown = maxf(0.0, _warning_alarm_cooldown - delta)
	if thermal.is_auto_scram_condition():
		request_scram("MSG_AUTO_SCRAM_OVERTEMP")
		return

	var high_peaking_warn := ppf > 1.85 and kinetics.fission_power >= 0.95
	var warn_now := thermal.is_warning_condition() or kinetics.fission_power >= 1.50 or high_peaking_warn
	if warn_now:
		if state_machine.current_state != ReactorStateMachine.State.WARNING:
			state_machine.transition_to(ReactorStateMachine.State.WARNING)
			status_feedback.emit("MSG_REACTOR_WARNING", [])
		if _warning_alarm_cooldown <= 0.0:
			sfx_requested.emit("warning")
			_warning_alarm_cooldown = 2.4
	elif state_machine.current_state == ReactorStateMachine.State.WARNING:
		state_machine.transition_to(ReactorStateMachine.State.OPERATING)


func _init_history_buffers() -> void:
	history_power.resize(HISTORY_CAPACITY)
	history_decay.resize(HISTORY_CAPACITY)
	history_fuel_temp.resize(HISTORY_CAPACITY)
	history_coolant_temp.resize(HISTORY_CAPACITY)
	history_flow.resize(HISTORY_CAPACITY)
	history_reactivity.resize(HISTORY_CAPACITY)
	history_write_idx = 0
	history_count = 0


func _record_history_sample() -> void:
	history_power[history_write_idx] = thermal.total_thermal_power
	history_decay[history_write_idx] = thermal.decay_heat_index
	history_fuel_temp[history_write_idx] = thermal.fuel_temp_index
	history_coolant_temp[history_write_idx] = thermal.coolant_temp_index
	history_flow[history_write_idx] = thermal.natural_circ_flow
	history_reactivity[history_write_idx] = kinetics.effective_reactivity
	history_write_idx = (history_write_idx + 1) % HISTORY_CAPACITY
	history_count = mini(history_count + 1, HISTORY_CAPACITY)


func _on_state_machine_changed(old_state: ReactorStateMachine.State, new_state: ReactorStateMachine.State) -> void:
	reactor_state_changed.emit(old_state, new_state)


func _on_core_slot_changed(coord: Vector2i, record: FuelAssemblyRecord) -> void:
	core_slot_updated.emit(coord, record)


func _on_core_modified(new_revision: int) -> void:
	is_analysis_stale = true
	analysis_invalidated.emit(new_revision)
