class_name FuelDefinition
extends Resource
## Data definition for an educational fuel assembly or dummy core element.

@export var fuel_type_id: StringName = &""
@export var display_name_key: String = ""
@export var rack_label_key: String = ""
@export var description_key: String = ""
@export_range(0.0, 20.0, 0.1) var educational_enrichment_pct: float = 0.0
@export var display_color: Color = Color.WHITE
@export var accent_color: Color = Color(0.2, 0.2, 0.2, 1.0)
@export var assembly_mesh: Mesh
@export var material_category: StringName = &"FUEL"
@export var material_profile_id: StringName = &""
@export var material_profile: FictionalMaterialProfile
@export var default_inventory_quantity: int = 12
@export var purchase_cost: int = 0
@export var initial_burnup_state: float = 0.0
@export var compatible_reactors: Array[StringName] = [&"INTEGRAL_PWR"]


func is_compatible_with(reactor_category: StringName) -> bool:
	return reactor_category in compatible_reactors
