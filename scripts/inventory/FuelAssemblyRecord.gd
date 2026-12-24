class_name FuelAssemblyRecord
extends RefCounted
## Runtime identity and lifecycle state of a single unique fuel assembly instance.

enum AssemblyState {
	IN_STORAGE,
	CARRIED,
	IN_TRANSFER,
	LOADED,
}

var assembly_id: String = ""
var fuel_type_id: StringName = &""
var state: AssemblyState = AssemblyState.IN_STORAGE
var grid_coord: Vector2i = Vector2i(-1, -1)
var burnup_state: float = 0.0


func _init(p_assembly_id: String = "", p_fuel_type_id: StringName = &"") -> void:
	assembly_id = p_assembly_id
	fuel_type_id = p_fuel_type_id


func duplicate_readonly() -> Dictionary:
	return {
		"assembly_id": assembly_id,
		"fuel_type_id": fuel_type_id,
		"state": state,
		"grid_coord": grid_coord,
		"burnup_state": burnup_state,
	}
