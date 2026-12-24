class_name FuelInventory
extends RefCounted
## Unlimited-supply FuelInventory that dynamically mints and recycles unique FuelAssemblyRecord instances.
## Supports single and batch multi-assembly pickup/return while maintaining strict Assembly ID invariants.

signal inventory_changed(fuel_type_id: StringName)

var _catalog: Dictionary = {} ## StringName -> FuelDefinition
var _all_records: Dictionary = {} ## assembly_id (String) -> FuelAssemblyRecord
var _storage_buckets: Dictionary = {} ## fuel_type_id (StringName) -> Array[FuelAssemblyRecord] (recycled pool)
var _mint_counters: Dictionary = {} ## fuel_type_id (StringName) -> int


func initialize_from_reactor(reactor_def: ReactorDefinition) -> void:
	_catalog.clear()
	_all_records.clear()
	_storage_buckets.clear()
	_mint_counters.clear()

	if reactor_def == null:
		return

	for item in reactor_def.fuel_catalog:
		var fuel_def := item as FuelDefinition
		if fuel_def == null:
			continue
		if not fuel_def.is_compatible_with(reactor_def.reactor_category):
			continue
		var ftype := fuel_def.fuel_type_id
		_catalog[ftype] = fuel_def
		_storage_buckets[ftype] = []
		_mint_counters[ftype] = 0


func is_unlimited() -> bool:
	return true


func get_fuel_definitions() -> Array[FuelDefinition]:
	var list: Array[FuelDefinition] = []
	for def in _catalog.values():
		list.append(def as FuelDefinition)
	return list


func get_fuel_definition(fuel_type_id: StringName) -> FuelDefinition:
	return _catalog.get(fuel_type_id, null) as FuelDefinition


func get_record_by_id(assembly_id: String) -> FuelAssemblyRecord:
	return _all_records.get(assembly_id, null) as FuelAssemblyRecord


func has_record(assembly_id: String) -> bool:
	return _all_records.has(assembly_id)


func take_from_storage(fuel_type_id: StringName) -> FuelAssemblyRecord:
	var rec := _take_one_silent(fuel_type_id)
	if rec != null:
		inventory_changed.emit(fuel_type_id)
	return rec


func take_multiple_from_storage(fuel_type_id: StringName, count: int) -> Array[FuelAssemblyRecord]:
	var taken: Array[FuelAssemblyRecord] = []
	if count <= 0 or not _catalog.has(fuel_type_id):
		return taken
	for _i in range(count):
		var rec := _take_one_silent(fuel_type_id)
		if rec != null:
			taken.append(rec)
	if not taken.is_empty():
		inventory_changed.emit(fuel_type_id)
	return taken


func return_to_storage(record: FuelAssemblyRecord) -> bool:
	var ok := _return_one_silent(record)
	if ok:
		inventory_changed.emit(record.fuel_type_id)
	return ok


func return_multiple_to_storage(records: Array[FuelAssemblyRecord]) -> int:
	var returned_types: Dictionary = {}
	var count: int = 0
	for rec in records:
		if _return_one_silent(rec):
			returned_types[rec.fuel_type_id] = true
			count += 1
	for ftype in returned_types.keys():
		inventory_changed.emit(ftype as StringName)
	return count


func _take_one_silent(fuel_type_id: StringName) -> FuelAssemblyRecord:
	if not _catalog.has(fuel_type_id):
		return null
	var bucket: Array = _storage_buckets[fuel_type_id]
	var rec: FuelAssemblyRecord = null
	if not bucket.is_empty():
		rec = bucket.pop_back() as FuelAssemblyRecord
	else:
		var next_num := int(_mint_counters.get(fuel_type_id, 0)) + 1
		_mint_counters[fuel_type_id] = next_num
		var asm_id := "ASM-%s-%03d" % [String(fuel_type_id), next_num]
		rec = FuelAssemblyRecord.new(asm_id, fuel_type_id)
		var fuel_def := _catalog[fuel_type_id] as FuelDefinition
		rec.burnup_state = fuel_def.initial_burnup_state if fuel_def != null else 0.0
		_all_records[asm_id] = rec

	rec.state = FuelAssemblyRecord.AssemblyState.CARRIED
	rec.grid_coord = Vector2i(-1, -1)
	return rec


func _return_one_silent(record: FuelAssemblyRecord) -> bool:
	if record == null:
		return false
	if not _all_records.has(record.assembly_id):
		return false
	if record.state == FuelAssemblyRecord.AssemblyState.IN_STORAGE:
		return false
	var bucket: Array = _storage_buckets.get(record.fuel_type_id, [])
	if record in bucket:
		return false
	record.state = FuelAssemblyRecord.AssemblyState.IN_STORAGE
	record.grid_coord = Vector2i(-1, -1)
	bucket.append(record)
	return true


func verify_accounting_invariants(core_state: CoreState, carried_input: Variant) -> bool:
	## Verifies that every minted assembly exists in exactly one valid location (storage pool, carried stack, or core).
	## Accepts either a single FuelAssemblyRecord, null, or an Array of FuelAssemblyRecord instances.
	var seen_ids: Dictionary = {}
	for ftype in _storage_buckets.keys():
		var bucket: Array = _storage_buckets[ftype]
		for rec in bucket:
			if rec.state != FuelAssemblyRecord.AssemblyState.IN_STORAGE:
				return false
			if seen_ids.has(rec.assembly_id):
				return false
			seen_ids[rec.assembly_id] = true

	var carried_list: Array = []
	if carried_input is Array:
		carried_list = carried_input as Array
	elif carried_input is FuelAssemblyRecord:
		carried_list = [carried_input]

	for item in carried_list:
		var rec := item as FuelAssemblyRecord
		if rec == null:
			return false
		if rec.state != FuelAssemblyRecord.AssemblyState.CARRIED and rec.state != FuelAssemblyRecord.AssemblyState.IN_TRANSFER:
			return false
		if seen_ids.has(rec.assembly_id):
			return false
		seen_ids[rec.assembly_id] = true

	if core_state != null:
		for coord in core_state.get_loaded_coords():
			var rec := core_state.get_assembly_at(coord)
			if rec == null or rec.state != FuelAssemblyRecord.AssemblyState.LOADED:
				return false
			if rec.grid_coord != coord:
				return false
			if seen_ids.has(rec.assembly_id):
				return false
			seen_ids[rec.assembly_id] = true

	return seen_ids.size() == _all_records.size()
