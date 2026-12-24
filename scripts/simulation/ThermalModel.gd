class_name ThermalModel
extends RefCounted
## Lumped-parameter educational thermal-hydraulic surrogate for a Natural Circulation SMR.
## Tracks fuel temperature, coolant temperature, natural circulation buoyancy flow,
## heat removal capability, and post-shutdown Decay Heat (which persists after SCRAM).
## NOT real NuScale thermal-hydraulic engineering correlations.

const AMBIENT_TEMP: float = 0.15          # Cold shutdown baseline temperature index
const SINK_TEMP: float = 0.14             # Secondary steam generator / pool heat sink index
const FUEL_TAU: float = 2.6               # Fuel thermal time constant (s)
const COOLANT_TAU: float = 5.2            # Coolant loop thermal inertia (s)
const DECAY_BUILDUP_TAU: float = 14.0     # Fission-product decay heat buildup time constant (s)
const DECAY_COOLDOWN_TAU: float = 28.0    # Post-shutdown decay heat decay constant (s)
const DECAY_HEAT_FRACTION: float = 0.075  # ~7.5% nominal decay heat equilibrium concept

const WARNING_FUEL_TEMP: float = 1.32
const SCRAM_FUEL_TEMP: float = 1.62
const WARNING_COOLANT_TEMP: float = 1.02
const SCRAM_COOLANT_TEMP: float = 1.24
const COLD_SHUTDOWN_TEMP: float = 0.24

var fuel_temp_index: float = AMBIENT_TEMP
var coolant_temp_index: float = AMBIENT_TEMP
var decay_heat_index: float = 0.0
var total_thermal_power: float = 0.0
var heat_removal_index: float = 0.0
var natural_circ_flow: float = 0.12       # Dimensionless natural circulation flow (0..1.5)
var cooling_capability: float = 1.0       # Secondary cooling / SG valve factor (0.2..1.5)


func reset_cold_shutdown() -> void:
	fuel_temp_index = AMBIENT_TEMP
	coolant_temp_index = AMBIENT_TEMP
	decay_heat_index = 0.0
	total_thermal_power = 0.0
	heat_removal_index = 0.0
	natural_circ_flow = 0.12
	cooling_capability = 1.0


func set_cooling_capability(factor: float) -> void:
	cooling_capability = clampf(factor, 0.2, 1.5)


func step(dt_total: float, fission_power: float, ppf: float = 1.0) -> void:
	if dt_total <= 0.0 or is_nan(dt_total):
		return
	var clamped_dt := minf(dt_total, 0.5)
	var sub_steps := maxi(1, int(ceil(clamped_dt / 0.05)))
	var h := clamped_dt / float(sub_steps)

	var safe_fission := maxf(0.0, fission_power)
	var peaking_penalty := 1.0 + maxf(0.0, (ppf if not is_nan(ppf) else 1.0) - 1.0) * 0.22

	for _i in range(sub_steps):
		# 1. Decay heat reservoir builds during sustained fission & persists after shutdown/SCRAM
		var target_decay := safe_fission * DECAY_HEAT_FRACTION
		var decay_tau := DECAY_BUILDUP_TAU if target_decay >= decay_heat_index else DECAY_COOLDOWN_TAU
		decay_heat_index += (target_decay - decay_heat_index) * (h / decay_tau)
		decay_heat_index = maxf(0.0, decay_heat_index)

		total_thermal_power = safe_fission + decay_heat_index

		# 2. Natural circulation flow driven qualitatively by buoyancy sqrt(max(0, T_c - T_sink))
		var delta_t_sink := maxf(0.0, coolant_temp_index - SINK_TEMP)
		natural_circ_flow = clampf(0.14 + 1.18 * sqrt(delta_t_sink), 0.12, 1.65)

		# 3. Heat transfer from Fuel -> Coolant (scales with flow) & Coolant -> Secondary Sink
		var h_fc := 1.85 * (0.45 + 0.55 * natural_circ_flow)
		var q_fuel_to_coolant := h_fc * (fuel_temp_index - coolant_temp_index)
		heat_removal_index = maxf(0.0, 1.90 * cooling_capability * natural_circ_flow * delta_t_sink)

		# 4. Lumped thermal energy balance with realistic time lag
		var dfuel := (total_thermal_power * peaking_penalty - q_fuel_to_coolant) / FUEL_TAU
		var dcoolant := (q_fuel_to_coolant - heat_removal_index) / COOLANT_TAU

		fuel_temp_index = clampf(fuel_temp_index + dfuel * h, AMBIENT_TEMP, 2.5)
		coolant_temp_index = clampf(coolant_temp_index + dcoolant * h, AMBIENT_TEMP, 2.0)


func is_warning_condition() -> bool:
	return fuel_temp_index >= WARNING_FUEL_TEMP or coolant_temp_index >= WARNING_COOLANT_TEMP


func is_auto_scram_condition() -> bool:
	return fuel_temp_index >= SCRAM_FUEL_TEMP or coolant_temp_index >= SCRAM_COOLANT_TEMP


func is_cooled_down() -> bool:
	return fuel_temp_index <= COLD_SHUTDOWN_TEMP and coolant_temp_index <= COLD_SHUTDOWN_TEMP and decay_heat_index < 0.015


func get_slot_temperature_proxy(relative_power: float) -> float:
	## Maps lumped core fuel/coolant temperature + local radial relative power into a per-slot temperature proxy.
	if relative_power <= 1e-6:
		return coolant_temp_index
	var delta_t := maxf(0.0, fuel_temp_index - coolant_temp_index)
	return coolant_temp_index + delta_t * (0.35 + 0.65 * relative_power)
