class_name GameKinetics
extends RefCounted
## Educational dimensionless 1-delayed-group reactor kinetics surrogate model.
## Demonstrates control rod reactivity, delayed neutron inertia, negative temperature feedback,
## and SCRAM shutdown dynamics. Completely decoupled from SceneTree/UI.
## NOT an engineering-grade point-kinetics code.

## Dimensionless educational constants (tuned for responsive real-time gameplay feel)
const BETA_EFF: float = 0.0065           # Delayed neutron fraction concept
const LAMBDA_DELAY: float = 0.14         # Effective delayed precursor decay rate (1/s)
const GEN_TIME_EFF: float = 0.045        # Game-scaled effective prompt response time (s)
const MAX_ROD_WORTH: float = 0.24        # Max negative reactivity at 100% rod insertion
const SCRAM_WORTH: float = 0.40          # Extra emergency shutdown reactivity
const ALPHA_FUEL: float = 0.055          # Negative fuel (Doppler-like) temperature feedback
const ALPHA_COOLANT: float = 0.035       # Negative moderator/coolant temperature feedback
const SOURCE_TERM: float = 0.0012        # Small intrinsic/external startup neutron source
const REF_TEMP_FUEL: float = 0.45        # Reference fuel temperature index
const REF_TEMP_COOLANT: float = 0.35     # Reference coolant temperature index
const MIN_POWER: float = 0.0
const MAX_POWER: float = 2.5

var core_base_reactivity: float = 0.0    # Static rho_core = (k_sim - 1) / k_sim
var control_rod_insertion: float = 1.0   # 0.0 = fully withdrawn, 1.0 = fully inserted
var is_scrammed: bool = false
var fission_power: float = 0.0           # Normalized relative fission power (1.0 = nominal 100%)
var precursor_conc: float = 0.0          # Dimensionless delayed neutron precursor pool
var effective_reactivity: float = 0.0    # Net rho_eff including rods & temperature feedback


func reset_shutdown(k_sim: float = 0.0) -> void:
	set_core_k_effective(k_sim)
	control_rod_insertion = 1.0
	is_scrammed = false
	fission_power = 0.0
	precursor_conc = 0.0
	effective_reactivity = _compute_reactivity(0.15, 0.15)


func set_core_k_effective(k_sim: float) -> void:
	if k_sim <= 1e-6 or is_nan(k_sim) or is_inf(k_sim):
		core_base_reactivity = -0.35
	else:
		core_base_reactivity = clampf((k_sim - 1.0) / k_sim, -0.5, 0.35)


func set_control_rod_insertion(insertion: float) -> void:
	control_rod_insertion = clampf(insertion, 0.0, 1.0)


func begin_startup(initial_rod_insertion: float = 0.35) -> void:
	is_scrammed = false
	control_rod_insertion = clampf(initial_rod_insertion, 0.0, 1.0)
	fission_power = maxf(fission_power, 0.03)
	precursor_conc = maxf(precursor_conc, fission_power * (BETA_EFF / (GEN_TIME_EFF * LAMBDA_DELAY)))


func trigger_scram() -> void:
	is_scrammed = true
	control_rod_insertion = 1.0


func step(dt_total: float, fuel_temp: float, coolant_temp: float, active_source: bool = true) -> void:
	if dt_total <= 0.0 or is_nan(dt_total):
		return
	# Sub-step for unconditional numerical stability even on web tab lag spikes
	var clamped_dt := minf(dt_total, 0.5)
	var sub_steps := maxi(1, int(ceil(clamped_dt / 0.025)))
	var h := clamped_dt / float(sub_steps)

	for _i in range(sub_steps):
		var rho := _compute_reactivity(fuel_temp, coolant_temp)
		effective_reactivity = rho

		# Semi-implicit backward-Euler style update for stiff prompt-jump stability:
		# (P_next - P)/h = ((rho - beta)/Lambda) * P_next + lambda * C + S
		# (C_next - C)/h = (beta / Lambda) * P_next - lambda * C_next
		var src := SOURCE_TERM if (active_source and not is_scrammed) else 0.0
		var denom_c := 1.0 + h * LAMBDA_DELAY
		var coeff_p_in_c := (h * BETA_EFF / GEN_TIME_EFF) / denom_c
		var a := 1.0 - h * ((rho - BETA_EFF) / GEN_TIME_EFF) - h * LAMBDA_DELAY * coeff_p_in_c

		# Prevent numerical sign flip if supercritical prompt reactivity is huge
		var safe_a := maxf(a, 0.25)
		var rhs := fission_power + h * (LAMBDA_DELAY * (precursor_conc / denom_c) + src)
		var next_p := clampf(rhs / safe_a, MIN_POWER, MAX_POWER)
		var next_c := maxf(0.0, (precursor_conc + (h * BETA_EFF / GEN_TIME_EFF) * next_p) / denom_c)

		# Clean floor to 0 when deeply scrammed and negligible
		if is_scrammed and next_p < 1e-4:
			next_p = 0.0

		fission_power = next_p
		precursor_conc = next_c


func _compute_reactivity(fuel_temp: float, coolant_temp: float) -> float:
	var rod_neg := MAX_ROD_WORTH * control_rod_insertion
	var temp_fb := ALPHA_FUEL * (fuel_temp - REF_TEMP_FUEL) + ALPHA_COOLANT * (coolant_temp - REF_TEMP_COOLANT)
	var scram_neg := SCRAM_WORTH if is_scrammed else 0.0
	return clampf(core_base_reactivity - rod_neg - temp_fb - scram_neg, -0.85, 0.04)
