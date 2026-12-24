class_name CoreState
extends RefCounted
## Authoritative core occupancy state with strict duplicate-assembly and topology invariants.

signal slot_changed(coord: Vector2i, assembly: FuelAssemblyRecord)
signal core_modified(new_revision: int)

var topology: CoreTopologyDefinition
var configuration_revision: int = 0

var _slot_to_assembly: Dictionary = {} ## Vector2i -> FuelAssemblyRecord
var _assembly_id_to_slot: Dictionary = {} ## String -> Vector2i


func configure(p_topology: CoreTopologyDefinition) -> void:
	topology = p_topology
	_slot_to_assembly.clear()
	_assembly_id_to_slot.clear()
	configuration_revision = 0


func is_valid_slot(coord: Vector2i) -> bool:
	return topology != null and topology.is_valid_slot(coord)


func is_slot_occupied(coord: Vector2i) -> bool:
	return _slot_to_assembly.has(coord)


func has_assembly_id(assembly_id: String) -> bool:
	return _assembly_id_to_slot.has(assembly_id)


func get_assembly_at(coord: Vector2i) -> FuelAssemblyRecord:
	return _slot_to_assembly.get(coord, null) as FuelAssemblyRecord


func get_loaded_coords() -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	for c in _slot_to_assembly.keys():
		coords.append(c as Vector2i)
	return coords


func get_loaded_count() -> int:
	return _slot_to_assembly.size()


func get_valid_slot_count() -> int:
	if topology == null:
		return 0
	return topology.get_valid_slot_count()


func can_place_assembly(coord: Vector2i, record: FuelAssemblyRecord) -> Dictionary:
	if topology == null:
		return {"ok": false, "reason": "TOPOLOGY_UNINITIALIZED"}
	if record == null or record.assembly_id.is_empty():
		return {"ok": false, "reason": "INVALID_ASSEMBLY"}
	if not topology.is_valid_slot(coord):
		return {"ok": false, "reason": "INVALID_SLOT"}
	if _slot_to_assembly.has(coord):
		return {"ok": false, "reason": "SLOT_OCCUPIED"}
	if _assembly_id_to_slot.has(record.assembly_id):
		return {"ok": false, "reason": "DUPLICATE_ASSEMBLY_ID"}
	return {"ok": true, "reason": ""}


func place_assembly(coord: Vector2i, record: FuelAssemblyRecord) -> bool:
	var check := can_place_assembly(coord, record)
	if not check["ok"]:
		return false
	record.state = FuelAssemblyRecord.AssemblyState.LOADED
	record.grid_coord = coord
	_slot_to_assembly[coord] = record
	_assembly_id_to_slot[record.assembly_id] = coord
	configuration_revision += 1
	slot_changed.emit(coord, record)
	core_modified.emit(configuration_revision)
	return true


func remove_assembly(coord: Vector2i) -> FuelAssemblyRecord:
	if not _slot_to_assembly.has(coord):
		return null
	var record := _slot_to_assembly[coord] as FuelAssemblyRecord
	_slot_to_assembly.erase(coord)
	_assembly_id_to_slot.erase(record.assembly_id)
	record.grid_coord = Vector2i(-1, -1)
	record.state = FuelAssemblyRecord.AssemblyState.CARRIED
	configuration_revision += 1
	slot_changed.emit(coord, null)
	core_modified.emit(configuration_revision)
	return record


func clear_all() -> Array[FuelAssemblyRecord]:
	var removed: Array[FuelAssemblyRecord] = []
	var coords := get_loaded_coords()
	for coord in coords:
		var rec := _slot_to_assembly[coord] as FuelAssemblyRecord
		_slot_to_assembly.erase(coord)
		_assembly_id_to_slot.erase(rec.assembly_id)
		rec.grid_coord = Vector2i(-1, -1)
		removed.append(rec)
		slot_changed.emit(coord, null)
	if not removed.is_empty():
		configuration_revision += 1
		core_modified.emit(configuration_revision)
	return removed


func create_snapshot(reactor_def: ReactorDefinition) -> CoreSnapshot:
	var snap := CoreSnapshot.new()
	snap.configuration_revision = configuration_revision
	if reactor_def != null:
		snap.reactor_id = reactor_def.reactor_id
		snap.physics_params = reactor_def.physics_params.duplicate(true)
	if topology != null:
		snap.rows = topology.rows
		snap.cols = topology.cols
		snap.valid_coords = topology.get_valid_coords()
	snap.loaded_count = _slot_to_assembly.size()
	for coord in snap.valid_coords:
		var rec := get_assembly_at(coord)
		if rec != null:
			snap.slot_fuel_types[coord] = rec.fuel_type_id
			snap.slot_assembly_ids[coord] = rec.assembly_id
			if reactor_def != null:
				var fdef := reactor_def.get_fuel_definition(rec.fuel_type_id)
				if fdef != null and fdef.material_profile != null:
					snap.slot_material_profiles[coord] = {
						"profile_id": fdef.material_profile.profile_id,
						"diffusion_coeff": fdef.material_profile.diffusion_coeff,
						"absorption_coeff": fdef.material_profile.absorption_coeff,
						"nu_fission_coeff": fdef.material_profile.nu_fission_coeff,
						"power_weight": fdef.material_profile.power_weight,
					}
	return snap
