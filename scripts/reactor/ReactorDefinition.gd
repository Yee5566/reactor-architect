class_name ReactorDefinition
extends Resource
## Modular Reactor Definition allowing new reactor concepts without modifying core game code.

@export var reactor_id: StringName = &"nuscale_smr_edu"
@export var display_name_key: String = "REACTOR_NUSCALE_5X5"
@export var reactor_category: StringName = &"INTEGRAL_PWR"
@export var topology: CoreTopologyDefinition
@export var fuel_catalog: Array[Resource] = []
@export var initial_fuel_quantities: Dictionary = {} ## fuel_type_id (StringName) -> int
@export var reactor_scene_path: String = "res://scenes/reactor/NuScaleReactor3D.tscn"
@export var physics_adapter_id: StringName = &"toy_2d_diffusion_v1"
@export var physics_params: Dictionary = {
	"boundary_leakage": 0.22,
	"max_iterations": 250,
	"tolerance": 1e-6,
}
@export var thermal_adapter_id: StringName = &"lumped_natural_circ_v1"
@export var thermal_params: Dictionary = {
	"nominal_coolant_index": 1.0,
	"decay_heat_fraction": 0.07,
}


func get_fuel_definition(fuel_type_id: StringName) -> FuelDefinition:
	for def in fuel_catalog:
		if def != null and def.fuel_type_id == fuel_type_id:
			return def
	return null


func get_initial_quantity_for(fuel_def: FuelDefinition) -> int:
	if fuel_def == null:
		return 0
	if initial_fuel_quantities.has(fuel_def.fuel_type_id):
		return int(initial_fuel_quantities[fuel_def.fuel_type_id])
	if initial_fuel_quantities.has(String(fuel_def.fuel_type_id)):
		return int(initial_fuel_quantities[String(fuel_def.fuel_type_id)])
	return fuel_def.default_inventory_quantity
