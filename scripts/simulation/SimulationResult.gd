class_name SimulationResult
extends RefCounted
## Standardized educational simulation output contract for Stage 2 (Phase 4+) solvers.

enum Status {
	NOT_RUN,
	CONVERGED,
	ZERO_FISSILE,
	INVALID_INPUT,
	DIVERGED,
	CANCELLED,
}

var configuration_revision: int = 0
var status: Status = Status.NOT_RUN
var educational_k_eff: float = 0.0
var relative_flux: Dictionary = {} ## Vector2i -> float
var relative_power: Dictionary = {} ## Vector2i -> float
var assembly_ppf: float = NAN
var solver_diagnostics: Dictionary = {}
var calculation_time_ms: float = 0.0
var model_version: String = "toy_2d_diffusion_v1_educational"


func is_valid() -> bool:
	return status == Status.CONVERGED and not is_nan(educational_k_eff) and not is_inf(educational_k_eff)
