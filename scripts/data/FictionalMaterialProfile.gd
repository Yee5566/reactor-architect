class_name FictionalMaterialProfile
extends Resource
## Dimensionless fictional educational material profile for ToyCoreSolver.
## NOT engineering-grade nuclear cross-section data.

@export var profile_id: StringName = &""
@export var category: StringName = &"FUEL" ## FUEL, ABSORBER_FUEL, DUMMY, COOLANT_GAP
@export_range(0.05, 5.0, 0.01) var diffusion_coeff: float = 1.0
@export_range(0.01, 5.0, 0.01) var absorption_coeff: float = 0.5
@export_range(0.0, 5.0, 0.01) var nu_fission_coeff: float = 0.0
@export_range(0.0, 5.0, 0.01) var power_weight: float = 0.0


func is_fissile() -> bool:
	return nu_fission_coeff > 0.0 and power_weight > 0.0
