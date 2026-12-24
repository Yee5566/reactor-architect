class_name CoreSnapshot
extends RefCounted
## Immutable core configuration snapshot passed to Simulation Layer solvers.

var reactor_id: StringName = &""
var configuration_revision: int = 0
var rows: int = 0
var cols: int = 0
var valid_coords: Array[Vector2i] = []
var slot_fuel_types: Dictionary = {} ## Vector2i -> StringName (empty if unloaded)
var slot_assembly_ids: Dictionary = {} ## Vector2i -> String
var slot_material_profiles: Dictionary = {} ## Vector2i -> Dictionary (fictional dimensionless params)
var physics_params: Dictionary = {}
var loaded_count: int = 0


func get_valid_slot_count() -> int:
	return valid_coords.size()
