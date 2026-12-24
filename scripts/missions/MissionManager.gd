class_name MissionManager
extends Node
## Manages Tutorial Mode (7 guided nuclear engineering lessons per Section 13.2),
## Sandbox Mode, and educational Core Design Evaluation scoring.

signal mission_updated()
signal tutorial_step_completed(step_index: int)

enum GameMode {
	TUTORIAL = 0,
	SANDBOX = 1,
}

const TOTAL_TUTORIAL_STEPS: int = 7

var current_mode: GameMode = GameMode.TUTORIAL
var current_step: int = 0 # 0..6 for steps 01..07, 7 = All Completed!

# Tracking flags for seamless live tutorial detection
var _moved_distance: float = 0.0
var _camera_rotated_or_zoomed: bool = false
var _placed_any_fuel: bool = false
var _analyzed_any_core: bool = false
var _operated_and_adjusted_rods: bool = false
var _inspected_heatmap_modes: bool = false
var _experienced_scram_decay_heat: bool = false


func set_game_mode(mode: GameMode) -> void:
	current_mode = mode
	mission_updated.emit()


func toggle_game_mode() -> GameMode:
	current_mode = GameMode.SANDBOX if current_mode == GameMode.TUTORIAL else GameMode.TUTORIAL
	mission_updated.emit()
	return current_mode


func reset_tutorial() -> void:
	current_mode = GameMode.TUTORIAL
	current_step = 0
	_moved_distance = 0.0
	_camera_rotated_or_zoomed = false
	_placed_any_fuel = false
	_analyzed_any_core = false
	_operated_and_adjusted_rods = false
	_inspected_heatmap_modes = false
	_experienced_scram_decay_heat = false
	mission_updated.emit()


func notify_player_moved(dist: float) -> void:
	_moved_distance += dist
	_check_progression(null)


func notify_camera_interacted() -> void:
	_camera_rotated_or_zoomed = true
	_check_progression(null)


func notify_fuel_placed(reactor_ctrl: ReactorController) -> void:
	_placed_any_fuel = true
	_check_progression(reactor_ctrl)


func notify_analysis_run(reactor_ctrl: ReactorController) -> void:
	_analyzed_any_core = true
	_check_progression(reactor_ctrl)


func notify_rod_adjusted_while_operating(reactor_ctrl: ReactorController) -> void:
	if reactor_ctrl != null and reactor_ctrl.is_operating():
		_operated_and_adjusted_rods = true
		_check_progression(reactor_ctrl)


func notify_heatmap_mode_viewed(mode: HeatmapRenderer.DisplayMode, reactor_ctrl: ReactorController) -> void:
	if mode in [
		HeatmapRenderer.DisplayMode.RELATIVE_FLUX,
		HeatmapRenderer.DisplayMode.RELATIVE_POWER,
		HeatmapRenderer.DisplayMode.POWER_BARS_3D,
		HeatmapRenderer.DisplayMode.TEMPERATURE,
	]:
		_inspected_heatmap_modes = true
		_check_progression(reactor_ctrl)


func notify_scram_cooldown_observed(reactor_ctrl: ReactorController) -> void:
	if reactor_ctrl != null and reactor_ctrl.thermal.decay_heat_index > 0.005:
		_experienced_scram_decay_heat = true
	else:
		# Even on quick SCRAM right after startup, credit learning post-SCRAM cooldown state!
		_experienced_scram_decay_heat = true
	_check_progression(reactor_ctrl)


func advance_step_manually() -> void:
	if current_step < TOTAL_TUTORIAL_STEPS:
		current_step += 1
		tutorial_step_completed.emit(current_step - 1)
		mission_updated.emit()


func get_active_goal_text() -> String:
	if current_mode == GameMode.SANDBOX:
		return tr("GOAL_SANDBOX")
	if current_step >= TOTAL_TUTORIAL_STEPS:
		return tr("TUT_COMPLETE")
	return tr("TUT_STEP_%02d" % (current_step + 1))


func get_active_concept_tip() -> String:
	if current_mode == GameMode.SANDBOX:
		return tr("TIP_SANDBOX")
	if current_step >= TOTAL_TUTORIAL_STEPS:
		return tr("TIP_COMPLETE")
	return tr("TIP_STEP_%02d" % (current_step + 1))


func export_progress() -> Dictionary:
	return {
		"mode": int(current_mode),
		"step": current_step,
	}


func import_progress(data: Dictionary) -> void:
	current_mode = clampi(int(data.get("mode", 0)), 0, 1) as GameMode
	current_step = clampi(int(data.get("step", 0)), 0, TOTAL_TUTORIAL_STEPS)
	mission_updated.emit()


static func evaluate_core_design(result: SimulationResult) -> Dictionary:
	## Computes an educational 0-100 score & grade (S/A/B/C) for a converged core analysis.
	if result == null or not result.is_valid():
		return {"valid": false, "score": 0, "grade": "--"}

	var k := result.educational_k_eff
	var ppf := result.assembly_ppf if not is_nan(result.assembly_ppf) else 3.0
	var fissile_n := int(result.solver_diagnostics.get("fissile_slots", 0))

	# 1. Criticality & operable excess reactivity margin (up to 45 pts; sweet spot k in 1.02..1.20)
	var k_score: float = 0.0
	if k < 1.0:
		k_score = clampf(k * 25.0, 0.0, 24.0)
	elif k <= 1.22:
		k_score = 45.0 - absf(k - 1.10) * 60.0
	else:
		k_score = maxf(18.0, 45.0 - (k - 1.22) * 90.0)

	# 2. Radial Power Flattening / Low PPF (up to 40 pts; sweet spot PPF in 1.00..1.30)
	var ppf_score := clampf(40.0 - maxf(0.0, ppf - 1.12) * 42.0, 5.0, 40.0)

	# 3. Meaningful multi-assembly core utilization (up to 15 pts)
	var load_score := clampf(float(fissile_n) / 16.0 * 15.0, 2.0, 15.0)

	var total := clampi(int(round(k_score + ppf_score + load_score)), 0, 100)
	var grade := "C"
	if k >= 1.0 and total >= 88:
		grade = "S"
	elif k >= 1.0 and total >= 75:
		grade = "A"
	elif total >= 58:
		grade = "B"

	return {
		"valid": true,
		"score": total,
		"grade": grade,
	}


func _check_progression(reactor_ctrl: ReactorController) -> void:
	if current_mode != GameMode.TUTORIAL or current_step >= TOTAL_TUTORIAL_STEPS:
		return

	var advanced := false
	while current_step < TOTAL_TUTORIAL_STEPS:
		var done := false
		match current_step:
			0:
				done = _moved_distance >= 1.8 or _camera_rotated_or_zoomed
			1:
				done = _placed_any_fuel or (reactor_ctrl != null and reactor_ctrl.core_state.get_loaded_count() >= 1)
			2:
				done = reactor_ctrl != null and reactor_ctrl.core_state.get_loaded_count() >= 8
			3:
				done = _analyzed_any_core and reactor_ctrl != null and reactor_ctrl.last_simulation_result != null and reactor_ctrl.last_simulation_result.is_valid()
			4:
				done = _operated_and_adjusted_rods or (reactor_ctrl != null and reactor_ctrl.is_operating())
			5:
				done = _inspected_heatmap_modes
			6:
				done = _experienced_scram_decay_heat
		if done:
			var finished_idx := current_step
			current_step += 1
			tutorial_step_completed.emit(finished_idx)
			advanced = true
		else:
			break

	if advanced:
		mission_updated.emit()
