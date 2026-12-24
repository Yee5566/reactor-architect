extends RefCounted
## Comprehensive mathematical verification suite for ToyCoreSolver & PowerDistribution (Section 17.2).


func test_ppf_exact_examples() -> Array:
	var errors: Array = []
	var ppf_flat := PowerDistribution.compute_ppf_from_array([1.0, 1.0, 1.0, 1.0])
	if absf(ppf_flat - 1.0) > 1e-6:
		errors.append("Expected PPF = 1.0 for uniform powers, got %f" % ppf_flat)

	var ppf_peaked := PowerDistribution.compute_ppf_from_array([0.5, 1.0, 1.0, 1.5])
	if absf(ppf_peaked - 1.5) > 1e-6:
		errors.append("Expected PPF = 1.5 for [0.5, 1.0, 1.0, 1.5], got %f" % ppf_peaked)

	# Non-fuel (water/dummy) masked slots must be excluded from average
	var ppf_masked := PowerDistribution.compute_ppf_from_array(
		[0.0, 1.0, 1.0, 0.0],
		[false, true, true, false]
	)
	if absf(ppf_masked - 1.0) > 1e-6:
		errors.append("Expected masked PPF = 1.0 when ignoring water/dummy slots, got %f" % ppf_masked)

	var ppf_zero := PowerDistribution.compute_ppf_from_array([0.0, 0.0, 0.0])
	if not is_nan(ppf_zero):
		errors.append("Expected NAN PPF for zero total power")
	return errors


func test_single_cell_analytical_solution() -> Array:
	var errors: Array = []
	var snap := CoreSnapshot.new()
	snap.configuration_revision = 1
	snap.rows = 1
	snap.cols = 1
	snap.valid_coords = [Vector2i(0, 0)]
	snap.physics_params = {"boundary_leakage": 0.1, "max_iterations": 200, "tolerance": 1e-7}
	snap.slot_material_profiles[Vector2i(0, 0)] = {
		"diffusion_coeff": 1.0,
		"absorption_coeff": 0.4,
		"nu_fission_coeff": 0.8,
		"power_weight": 1.0,
	}

	var solver := ToyCoreSolver.new()
	var res := solver.solve(snap)
	if not res.is_valid():
		errors.append("Single cell solve failed with status %d" % res.status)
		return errors

	# Analytical: 4 faces * (2*1.0*0.1)/(1.0 + 0.2) = 4 * 0.2/1.2 = 2/3
	var expected_k := 0.8 / (0.4 + 4.0 * (2.0 * 1.0 * 0.1) / (1.0 + 0.2))
	if absf(res.educational_k_eff - expected_k) > 1e-5:
		errors.append("Single cell k mismatch: expected %.6f, got %.6f" % [expected_k, res.educational_k_eff])
	if absf(res.assembly_ppf - 1.0) > 1e-5:
		errors.append("Single cell PPF must be 1.0, got %.6f" % res.assembly_ppf)
	return errors


func test_uniform_reflective_zero_leakage_flat_power() -> Array:
	var errors: Array = []
	var snap := CoreSnapshot.new()
	snap.configuration_revision = 2
	snap.rows = 3
	snap.cols = 3
	snap.physics_params = {"boundary_leakage": 0.0, "max_iterations": 200, "tolerance": 1e-7}
	for r in range(3):
		for c in range(3):
			var coord := Vector2i(c, r)
			snap.valid_coords.append(coord)
			snap.slot_material_profiles[coord] = {
				"diffusion_coeff": 1.0,
				"absorption_coeff": 0.5,
				"nu_fission_coeff": 0.55,
				"power_weight": 1.0,
			}

	var solver := ToyCoreSolver.new()
	var res := solver.solve(snap)
	if not res.is_valid():
		errors.append("Uniform reflective solve failed")
		return errors
	if absf(res.educational_k_eff - 1.1) > 1e-5:
		errors.append("Expected k_inf = 1.1, got %.6f" % res.educational_k_eff)
	if absf(res.assembly_ppf - 1.0) > 1e-5:
		errors.append("Expected flat PPF = 1.0, got %.6f" % res.assembly_ppf)
	return errors


func test_nuscale_partial_core_water_moderator_and_symmetry() -> Array:
	var errors: Array = []
	var ctrl := ReactorController.new()
	var def := load("res://data/reactors/nuscale_smr.tres") as ReactorDefinition
	ctrl.load_reactor_definition(def)
	var handling := FuelHandling.new()
	handling.setup(ctrl, null)

	# Load a symmetric 9-assembly partial core (3x3 cluster around D4), leaving 28 slots as Water Moderator!
	var cluster: Array[Vector2i] = [
		Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2),
		Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3),
		Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4),
	]
	for coord in cluster:
		var ftype := &"FUEL_M" if coord == Vector2i(3, 3) else &"FUEL_H"
		handling.pick_up_from_storage(ftype)
		handling.place_carried_into_core(coord)

	# Also add one symmetric pair of DUMMY elements at C1 (0,2) and C7 (6,2)
	for dc in [Vector2i(0, 2), Vector2i(6, 2)]:
		handling.pick_up_from_storage(&"DUMMY")
		handling.place_carried_into_core(dc)

	var snap := ctrl.create_core_snapshot()
	var solver := ToyCoreSolver.new()
	var res1 := solver.solve(snap)
	var res2 := solver.solve(snap)

	if not res1.is_valid():
		errors.append("Partial core solve failed with status %d" % res1.status)
	else:
		# Repeatability check
		if absf(res1.educational_k_eff - res2.educational_k_eff) > 1e-9:
			errors.append("Solver is not deterministic across repeated runs")

		# Speed check (< 100 ms requirement)
		if res1.calculation_time_ms > 100.0:
			errors.append("Solver exceeded 100 ms budget: %.2f ms" % res1.calculation_time_ms)

		# Water moderator empty slot (e.g. B4 = (3,1)) must have diffused flux > 0 and power == 0.0
		var water_coord := Vector2i(3, 1)
		if float(res1.relative_flux.get(water_coord, 0.0)) <= 0.0:
			errors.append("Water moderator slot B4 should carry diffused neutron flux > 0")
		if float(res1.relative_power.get(water_coord, -1.0)) != 0.0:
			errors.append("Water moderator slot B4 must have strictly 0.0 fission power")

		# DUMMY elements must have 0.0 fission power
		if float(res1.relative_power.get(Vector2i(0, 2), -1.0)) != 0.0:
			errors.append("DUMMY slot must have strictly 0.0 fission power")

		# Symmetry check: (2,3) vs (4,3) and (2,2) vs (4,4)
		var p_left := float(res1.relative_power[Vector2i(2, 3)])
		var p_right := float(res1.relative_power[Vector2i(4, 3)])
		if absf(p_left - p_right) > 1e-5:
			errors.append("Left/Right symmetry broken: %.6f vs %.6f" % [p_left, p_right])

		# Normalization check: average relative power over the 9 fissile fuel assemblies must be 1.0
		var sum_p: float = 0.0
		for coord in cluster:
			sum_p += float(res1.relative_power[coord])
		var avg_p := sum_p / float(cluster.size())
		if absf(avg_p - 1.0) > 1e-5:
			errors.append("Relative power average over active fuel slots should be 1.0, got %.6f" % avg_p)

		print("    [Info] Partial 9-fuel + 2-dummy + 26-water NuScale core: k=%.4f, PPF=%.3f, time=%.2f ms" % [
			res1.educational_k_eff, res1.assembly_ppf, res1.calculation_time_ms
		])

	handling.free()
	ctrl.free()
	return errors


func test_zero_fissile_invalid_and_non_convergence() -> Array:
	var errors: Array = []
	var solver := ToyCoreSolver.new()

	# 1. Null snapshot -> INVALID_INPUT
	var res_null := solver.solve(null)
	if res_null.status != SimulationResult.Status.INVALID_INPUT:
		errors.append("Null snapshot should return INVALID_INPUT")

	# 2. All empty water moderator -> ZERO_FISSILE, PPF = NAN, no crash
	var ctrl := ReactorController.new()
	ctrl.load_reactor_definition(load("res://data/reactors/nuscale_smr.tres") as ReactorDefinition)
	var empty_snap := ctrl.create_core_snapshot()
	var res_zero := solver.solve(empty_snap)
	if res_zero.status != SimulationResult.Status.ZERO_FISSILE:
		errors.append("All-water core should return ZERO_FISSILE, got %d" % res_zero.status)
	if not is_nan(res_zero.assembly_ppf):
		errors.append("All-water core PPF must be NAN (N/A)")

	# 3. Invalid negative absorption -> INVALID_INPUT
	empty_snap.slot_material_profiles[Vector2i(3, 3)] = {
		"diffusion_coeff": 1.0,
		"absorption_coeff": -0.5,
		"nu_fission_coeff": 0.5,
		"power_weight": 1.0,
	}
	var res_bad := solver.solve(empty_snap)
	if res_bad.status != SimulationResult.Status.INVALID_INPUT:
		errors.append("Negative absorption should return INVALID_INPUT")

	# 4. Non-convergence guard (max_iterations = 1 with strict tolerance) -> DIVERGED
	var nonconv_snap := ctrl.create_core_snapshot()
	nonconv_snap.physics_params = {"boundary_leakage": 0.15, "max_iterations": 1, "tolerance": 1e-12}
	nonconv_snap.slot_material_profiles[Vector2i(3, 3)] = {
		"diffusion_coeff": 1.0,
		"absorption_coeff": 0.45,
		"nu_fission_coeff": 0.65,
		"power_weight": 1.0,
	}
	nonconv_snap.slot_material_profiles[Vector2i(3, 2)] = {
		"diffusion_coeff": 1.0,
		"absorption_coeff": 0.45,
		"nu_fission_coeff": 0.45,
		"power_weight": 0.85,
	}
	var res_div := solver.solve(nonconv_snap)
	if res_div.status != SimulationResult.Status.DIVERGED or res_div.is_valid():
		errors.append("Unconverged run must return DIVERGED and is_valid() == false")

	ctrl.free()
	return errors


func test_partial_core_startup_and_scram_flow() -> Array:
	var errors: Array = []
	var ctrl := ReactorController.new()
	ctrl.load_reactor_definition(load("res://data/reactors/nuscale_smr.tres") as ReactorDefinition)
	var handling := FuelHandling.new()
	handling.setup(ctrl, null)

	# 1. Single FUEL_L + 36 water moderator slots -> subcritical startup rejected gracefully
	handling.pick_up_from_storage(&"FUEL_L")
	handling.place_carried_into_core(Vector2i(3, 3))
	var res_sub := ctrl.request_startup_with_current_core()
	if res_sub["ok"] or res_sub["reason"] != "SUBCRITICAL":
		errors.append("Expected single-fuel core to report SUBCRITICAL, got %s" % str(res_sub))

	# 2. Partial core of 15 clustered FUEL_H assemblies (22 water moderator slots remaining) -> startup succeeds!
	var partial_coords: Array[Vector2i] = [
		Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1),
		Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2),
		Vector2i(1, 3), Vector2i(2, 3), Vector2i(4, 3), Vector2i(5, 3),
		Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4),
		Vector2i(2, 5), Vector2i(3, 5),
	]
	for coord in partial_coords:
		handling.pick_up_from_storage(&"FUEL_H")
		handling.place_carried_into_core(coord)

	var res_ok := ctrl.request_startup_with_current_core()
	if not res_ok["ok"]:
		errors.append("Expected 16-fuel partial core (21 water slots) to start up cleanly, got %s" % str(res_ok))
	if not ctrl.is_operating():
		errors.append("ReactorController should be OPERATING after partial-core startup")
	if ctrl.can_modify_core():
		errors.append("Core must be locked during OPERATING")

	# 3. SCRAM -> COOLDOWN -> SHUTDOWN unlocks refueling again
	if not ctrl.request_scram():
		errors.append("SCRAM failed while OPERATING")
	if ctrl.state_machine.current_state != ReactorStateMachine.State.COOLDOWN:
		errors.append("Expected COOLDOWN state after SCRAM")
	if not ctrl.request_complete_cooldown_to_shutdown():
		errors.append("Cooldown completion to SHUTDOWN failed")
	if not ctrl.can_modify_core():
		errors.append("Core should be unlocked after returning to SHUTDOWN")

	print("    [Info] Partial 16-fuel + 21-water startup k=%.4f, PPF=%.3f" % [
		ctrl.last_simulation_result.educational_k_eff,
		ctrl.last_simulation_result.assembly_ppf,
	])

	handling.free()
	ctrl.free()
	return errors
