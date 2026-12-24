class_name PowerDistribution
extends RefCounted
## Pure educational math helper computing normalized assembly relative power and Assembly-level Radial PPF.
## Non-fuel slots (water moderator empty slots and DUMMY elements) strictly produce 0.0 fission power
## and are excluded from the PPF average denominator.


static func compute_from_flux(
	valid_coords: Array[Vector2i],
	flux_map: Dictionary,
	power_weights: Dictionary
) -> Dictionary:
	var raw_powers: Dictionary = {}
	var sum_fissile_power: float = 0.0
	var fissile_count: int = 0

	for coord in valid_coords:
		var w := float(power_weights.get(coord, 0.0))
		var phi := float(flux_map.get(coord, 0.0))
		if w > 0.0 and phi > 0.0 and not is_nan(phi) and not is_inf(phi):
			var q := w * phi
			raw_powers[coord] = q
			sum_fissile_power += q
			fissile_count += 1
		else:
			raw_powers[coord] = 0.0

	var relative_power: Dictionary = {}
	if fissile_count == 0 or sum_fissile_power <= 1e-15:
		for coord in valid_coords:
			relative_power[coord] = 0.0
		return {
			"relative_power": relative_power,
			"ppf": NAN,
			"fissile_count": 0,
			"max_power": 0.0,
		}

	var mean_power := sum_fissile_power / float(fissile_count)
	var max_rel_power: float = 0.0
	for coord in valid_coords:
		var q := float(raw_powers[coord])
		if q > 0.0:
			var rel := q / mean_power
			relative_power[coord] = rel
			if rel > max_rel_power:
				max_rel_power = rel
		else:
			relative_power[coord] = 0.0

	return {
		"relative_power": relative_power,
		"ppf": max_rel_power,
		"fissile_count": fissile_count,
		"max_power": max_rel_power,
	}


static func compute_ppf_from_array(powers: Array[float], active_fuel_mask: Array[bool] = []) -> float:
	## Direct Assembly-level Radial PPF = Max(P_i) / Avg(P_i) over active fuel slots.
	## Returns NAN when no active fuel slots or zero total power.
	if powers.is_empty():
		return NAN
	var use_mask := active_fuel_mask.size() == powers.size()
	var sum_p: float = 0.0
	var max_p: float = 0.0
	var count: int = 0

	for i in range(powers.size()):
		if use_mask and not active_fuel_mask[i]:
			continue
		var p := powers[i]
		if is_nan(p) or is_inf(p) or p < 0.0:
			return NAN
		sum_p += p
		if p > max_p:
			max_p = p
		count += 1

	if count == 0 or sum_p <= 1e-15:
		return NAN
	var avg_p := sum_p / float(count)
	return max_p / avg_p


static func compute_educational_reactivity(k_eff: float) -> float:
	## Educational formula: rho = (k - 1) / k (game surrogate model only).
	if k_eff <= 1e-9 or is_nan(k_eff) or is_inf(k_eff):
		return NAN
	return (k_eff - 1.0) / k_eff
