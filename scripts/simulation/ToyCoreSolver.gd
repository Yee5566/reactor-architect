class_name ToyCoreSolver
extends RefCounted
## Pure GDScript 2D single-group diffusion-inspired educational spatial core solver.
## Completely decoupled from SceneTree / Node3D / UI.
## Unloaded valid slots are treated as fictional Water Moderator (zero fission power, diffusive moderator).

const MODEL_VERSION: String = "toy_2d_diffusion_v1_educational"

## Fictional dimensionless Water Moderator / Reflector coefficients for empty (unloaded) valid core slots.
const WATER_MODERATOR_PROFILE: Dictionary = {
	"profile_id": &"EMPTY_WATER_MODERATOR",
	"diffusion_coeff": 0.72,
	"absorption_coeff": 0.04,
	"nu_fission_coeff": 0.0,
	"power_weight": 0.0,
}

const DEFAULT_BOUNDARY_LEAKAGE: float = 0.16
const DEFAULT_MAX_ITERATIONS: int = 250
const DEFAULT_TOLERANCE: float = 1e-6


func solve(snapshot: CoreSnapshot) -> SimulationResult:
	var start_usec := Time.get_ticks_usec()
	var result := SimulationResult.new()
	result.model_version = MODEL_VERSION

	if snapshot == null or snapshot.valid_coords.is_empty():
		result.status = SimulationResult.Status.INVALID_INPUT
		result.solver_diagnostics = {"error": "Empty or null CoreSnapshot"}
		result.calculation_time_ms = float(Time.get_ticks_usec() - start_usec) / 1000.0
		return result

	result.configuration_revision = snapshot.configuration_revision
	var n := snapshot.valid_coords.size()
	var coord_to_idx: Dictionary = {}
	for i in range(n):
		coord_to_idx[snapshot.valid_coords[i]] = i

	var boundary_leak := float(snapshot.physics_params.get("boundary_leakage", DEFAULT_BOUNDARY_LEAKAGE))
	var max_iter := int(snapshot.physics_params.get("max_iterations", DEFAULT_MAX_ITERATIONS))
	var tol := float(snapshot.physics_params.get("tolerance", DEFAULT_TOLERANCE))
	if boundary_leak < 0.0 or max_iter <= 0 or tol <= 0.0:
		result.status = SimulationResult.Status.INVALID_INPUT
		result.solver_diagnostics = {"error": "Invalid solver parameters"}
		result.calculation_time_ms = float(Time.get_ticks_usec() - start_usec) / 1000.0
		return result

	# Extract fictional dimensionless material coefficients; empty slots become WATER_MODERATOR_PROFILE
	var d_arr := PackedFloat64Array()
	var sa_arr := PackedFloat64Array()
	var nsf_arr := PackedFloat64Array()
	var pw_map: Dictionary = {}
	d_arr.resize(n)
	sa_arr.resize(n)
	nsf_arr.resize(n)

	var total_fissile_coeff: float = 0.0
	var water_slot_count: int = 0
	var fuel_slot_count: int = 0

	for i in range(n):
		var coord := snapshot.valid_coords[i]
		var prof: Dictionary
		if snapshot.slot_material_profiles.has(coord):
			prof = snapshot.slot_material_profiles[coord]
			fuel_slot_count += 1
		else:
			prof = WATER_MODERATOR_PROFILE
			water_slot_count += 1

		var d_val := float(prof.get("diffusion_coeff", -1.0))
		var sa_val := float(prof.get("absorption_coeff", -1.0))
		var nsf_val := float(prof.get("nu_fission_coeff", -1.0))
		var pw_val := float(prof.get("power_weight", 0.0))

		if d_val <= 0.0 or sa_val <= 0.0 or nsf_val < 0.0 or pw_val < 0.0 or is_nan(d_val) or is_nan(sa_val) or is_nan(nsf_val):
			result.status = SimulationResult.Status.INVALID_INPUT
			result.solver_diagnostics = {"error": "Invalid material coefficient at %s" % str(coord)}
			result.calculation_time_ms = float(Time.get_ticks_usec() - start_usec) / 1000.0
			return result

		d_arr[i] = d_val
		sa_arr[i] = sa_val
		nsf_arr[i] = nsf_val
		pw_map[coord] = pw_val
		total_fissile_coeff += nsf_val

	# Zero fissile fuel (all water moderator or all DUMMY): return clean ZERO_FISSILE result
	if total_fissile_coeff <= 1e-12:
		result.status = SimulationResult.Status.ZERO_FISSILE
		result.educational_k_eff = 0.0
		result.assembly_ppf = NAN
		for coord in snapshot.valid_coords:
			result.relative_flux[coord] = 0.0
			result.relative_power[coord] = 0.0
		result.solver_diagnostics = {
			"iterations": 0,
			"water_moderator_slots": water_slot_count,
			"loaded_slots": fuel_slot_count,
			"note": "No fissile assemblies present",
		}
		result.calculation_time_ms = float(Time.get_ticks_usec() - start_usec) / 1000.0
		return result

	# Assemble symmetric positive-definite loss+leakage M-matrix (N x N)
	var m_mat := PackedFloat64Array()
	m_mat.resize(n * n)
	const DIRS: Array[Vector2i] = [
		Vector2i(1, 0),
		Vector2i(-1, 0),
		Vector2i(0, 1),
		Vector2i(0, -1),
	]

	for i in range(n):
		var coord := snapshot.valid_coords[i]
		var di := d_arr[i]
		var diag := sa_arr[i]
		var ext_faces: int = 0

		for dir in DIRS:
			var nb := coord + dir
			if coord_to_idx.has(nb):
				var j := int(coord_to_idx[nb])
				var dj := d_arr[j]
				var coupling := (2.0 * di * dj) / (di + dj)
				diag += coupling
				m_mat[i * n + j] = -coupling
			else:
				ext_faces += 1

		if ext_faces > 0 and boundary_leak > 0.0:
			var leak_term := float(ext_faces) * (2.0 * di * boundary_leak) / (di + 2.0 * boundary_leak)
			diag += leak_term

		m_mat[i * n + i] = diag

	# Cholesky factorization M = L * L^T (guaranteed SPD for M-matrix) + precomputed inverse diagonals
	var l_mat := PackedFloat64Array()
	var inv_diag := PackedFloat64Array()
	l_mat.resize(n * n)
	inv_diag.resize(n)
	for i in range(n):
		var row_i := i * n
		for j in range(i + 1):
			var row_j := j * n
			var sum_val: float = m_mat[row_i + j]
			for k in range(j):
				sum_val -= l_mat[row_i + k] * l_mat[row_j + k]
			if i == j:
				if sum_val <= 1e-15 or is_nan(sum_val):
					result.status = SimulationResult.Status.DIVERGED
					result.solver_diagnostics = {"error": "Cholesky breakdown at index %d" % i}
					result.calculation_time_ms = float(Time.get_ticks_usec() - start_usec) / 1000.0
					return result
				var diag_val := sqrt(sum_val)
				l_mat[row_i + j] = diag_val
				inv_diag[i] = 1.0 / diag_val
			else:
				l_mat[row_i + j] = sum_val * inv_diag[j]

	# Power Iteration: M * phi = (1/k) * F * phi
	var phi := PackedFloat64Array()
	var source := PackedFloat64Array()
	var y_vec := PackedFloat64Array()
	var next_phi := PackedFloat64Array()
	phi.resize(n)
	source.resize(n)
	y_vec.resize(n)
	next_phi.resize(n)

	var init_s_sum: float = 0.0
	for i in range(n):
		phi[i] = 1.0
		source[i] = nsf_arr[i]
		init_s_sum += source[i]
	var inv_init_sum := 1.0 / init_s_sum
	for i in range(n):
		source[i] *= inv_init_sum

	var k_curr: float = 1.0
	var converged := false
	var iter_used: int = 0
	var last_dk: float = INF
	var last_dphi: float = INF

	for iter in range(1, max_iter + 1):
		iter_used = iter
		# Forward substitution: L * y = source (hoisted row offsets & inverse diagonal multiply)
		for i in range(n):
			var row_i := i * n
			var s := source[i]
			for k in range(i):
				s -= l_mat[row_i + k] * y_vec[k]
			y_vec[i] = s * inv_diag[i]

		# Backward substitution: L^T * next_phi = y
		for i in range(n - 1, -1, -1):
			var s := y_vec[i]
			var k_row := (i + 1) * n + i
			for k in range(i + 1, n):
				s -= l_mat[k_row] * next_phi[k]
				k_row += n
			next_phi[i] = maxf(0.0, s * inv_diag[i])

		var new_s_sum: float = 0.0
		var max_phi: float = 0.0
		for i in range(n):
			new_s_sum += nsf_arr[i] * next_phi[i]
			if next_phi[i] > max_phi:
				max_phi = next_phi[i]

		if new_s_sum <= 1e-15 or max_phi <= 1e-15 or is_nan(new_s_sum) or is_inf(new_s_sum):
			result.status = SimulationResult.Status.DIVERGED
			result.solver_diagnostics = {"error": "Fission source vanished", "iterations": iter}
			result.calculation_time_ms = float(Time.get_ticks_usec() - start_usec) / 1000.0
			return result

		var k_next := new_s_sum
		var inv_max_phi := 1.0 / max_phi
		var inv_new_s_sum := 1.0 / new_s_sum
		last_dk = absf(k_next - k_curr)
		last_dphi = 0.0

		for i in range(n):
			var norm_phi := next_phi[i] * inv_max_phi
			var diff := absf(norm_phi - phi[i])
			if diff > last_dphi:
				last_dphi = diff
			phi[i] = norm_phi
			source[i] = (nsf_arr[i] * next_phi[i]) * inv_new_s_sum

		k_curr = k_next
		if last_dk < tol and last_dphi < tol:
			converged = true
			break

	if not converged:
		result.status = SimulationResult.Status.DIVERGED
		result.educational_k_eff = NAN
		result.assembly_ppf = NAN
		result.solver_diagnostics = {
			"iterations": iter_used,
			"max_iterations": max_iter,
			"residual_k": last_dk,
			"residual_flux": last_dphi,
			"error": "Did not converge within max_iterations",
		}
		result.calculation_time_ms = float(Time.get_ticks_usec() - start_usec) / 1000.0
		return result

	# Populate normalized flux & assembly relative power / PPF
	var flux_map: Dictionary = {}
	for i in range(n):
		flux_map[snapshot.valid_coords[i]] = phi[i]

	var p_data := PowerDistribution.compute_from_flux(snapshot.valid_coords, flux_map, pw_map)
	result.status = SimulationResult.Status.CONVERGED
	result.educational_k_eff = k_curr
	result.relative_flux = flux_map
	result.relative_power = p_data["relative_power"]
	result.assembly_ppf = float(p_data["ppf"])
	result.solver_diagnostics = {
		"iterations": iter_used,
		"residual_k": last_dk,
		"residual_flux": last_dphi,
		"water_moderator_slots": water_slot_count,
		"loaded_slots": fuel_slot_count,
		"fissile_slots": int(p_data["fissile_count"]),
		"educational_reactivity": PowerDistribution.compute_educational_reactivity(k_curr),
	}
	result.calculation_time_ms = float(Time.get_ticks_usec() - start_usec) / 1000.0
	return result
