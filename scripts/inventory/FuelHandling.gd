class_name FuelHandling
extends Node
## Manages player multi-assembly fuel pick-up, batch carrying (up to MAX_CARRY_CAPACITY = 37),
## rapid continuous core loading, unloading, and batch storage return with strict Assembly ID invariants.

signal carried_changed(record: FuelAssemblyRecord)
signal action_feedback(message_key: String, args: Array)

const MAX_CARRY_CAPACITY: int = 37
const MAX_VISUAL_CARRY_BUNDLES: int = 6

var reactor_controller: ReactorController
var player_controller: PlayerController

var carried_records: Array[FuelAssemblyRecord] = []
var _carried_visuals: Array[FuelAssembly] = []

## Active (top-of-stack) carried fuel record for backward compatibility and next-to-place reference.
var carried_record: FuelAssemblyRecord:
	get:
		return carried_records[-1] if not carried_records.is_empty() else null


func setup(p_reactor_controller: ReactorController, p_player: PlayerController = null) -> void:
	reactor_controller = p_reactor_controller
	player_controller = p_player
	_clear_carried_visuals()
	carried_records.clear()
	if player_controller != null:
		player_controller.is_carrying_fuel = false
	carried_changed.emit(null)


func is_carrying() -> bool:
	return not carried_records.is_empty()


func get_carried_count() -> int:
	return carried_records.size()


func get_remaining_capacity() -> int:
	return maxi(0, MAX_CARRY_CAPACITY - carried_records.size())


func get_carried_records() -> Array[FuelAssemblyRecord]:
	return carried_records.duplicate()


func get_carried_count_for_type(fuel_type_id: StringName) -> int:
	var c: int = 0
	for rec in carried_records:
		if rec.fuel_type_id == fuel_type_id:
			c += 1
	return c


func get_carried_summary() -> Dictionary:
	## Returns Dictionary[StringName -> int] counts of each carried fuel type.
	var summary: Dictionary = {}
	for rec in carried_records:
		summary[rec.fuel_type_id] = int(summary.get(rec.fuel_type_id, 0)) + 1
	return summary


func get_carried_definition() -> FuelDefinition:
	var top := carried_record
	if top == null or reactor_controller == null:
		return null
	return reactor_controller.fuel_inventory.get_fuel_definition(top.fuel_type_id)


func pick_up_from_storage(fuel_type_id: StringName) -> Dictionary:
	return pick_up_multiple_from_storage(fuel_type_id, 1)


func pick_up_multiple_from_storage(fuel_type_id: StringName, count: int) -> Dictionary:
	if reactor_controller == null:
		return {"ok": false, "reason": "NO_CONTROLLER", "taken_count": 0}
	if count <= 0:
		return {"ok": false, "reason": "INVALID_COUNT", "taken_count": 0}
	if not reactor_controller.can_modify_core():
		action_feedback.emit("MSG_CANNOT_REFUEL_STATE", [])
		return {"ok": false, "reason": "REACTOR_STATE_LOCKED", "taken_count": 0}

	var space := get_remaining_capacity()
	if space <= 0:
		action_feedback.emit("PROMPT_CARRY_FULL", [MAX_CARRY_CAPACITY])
		return {"ok": false, "reason": "CARRY_CAPACITY_FULL", "taken_count": 0}

	var to_take := mini(count, space)
	var batch := reactor_controller.fuel_inventory.take_multiple_from_storage(fuel_type_id, to_take)
	if batch.is_empty():
		action_feedback.emit("MSG_NO_FUEL_IN_STOCK", [])
		return {"ok": false, "reason": "OUT_OF_STOCK", "taken_count": 0}

	for rec in batch:
		carried_records.append(rec)

	_sync_carried_visuals()
	if player_controller != null:
		player_controller.is_carrying_fuel = true
		player_controller.play_interact_animation()
	carried_changed.emit(carried_record)
	return {"ok": true, "reason": "", "record": carried_record, "taken_count": batch.size()}


func return_carried_to_storage() -> Dictionary:
	if reactor_controller == null or carried_records.is_empty():
		return {"ok": false, "reason": "NOT_CARRYING"}
	var rec := carried_records.pop_back() as FuelAssemblyRecord
	var ok := reactor_controller.fuel_inventory.return_to_storage(rec)
	if not ok:
		carried_records.append(rec)
		return {"ok": false, "reason": "RETURN_FAILED"}
	_sync_carried_visuals()
	if player_controller != null:
		player_controller.is_carrying_fuel = is_carrying()
		player_controller.play_interact_animation()
	carried_changed.emit(carried_record)
	return {"ok": true, "reason": "", "record": rec}


func return_all_carried_to_storage() -> Dictionary:
	if reactor_controller == null or carried_records.is_empty():
		return {"ok": false, "reason": "NOT_CARRYING", "returned_count": 0}
	var to_return := carried_records.duplicate()
	carried_records.clear()
	var returned := reactor_controller.fuel_inventory.return_multiple_to_storage(to_return)
	_clear_carried_visuals()
	if player_controller != null:
		player_controller.is_carrying_fuel = false
		player_controller.play_interact_animation()
	carried_changed.emit(null)
	return {"ok": returned > 0, "reason": "", "returned_count": returned}


func place_carried_into_core(coord: Vector2i) -> Dictionary:
	if reactor_controller == null:
		return {"ok": false, "reason": "NO_CONTROLLER"}
	if carried_records.is_empty():
		return {"ok": false, "reason": "NOT_CARRYING"}
	if not reactor_controller.can_modify_core():
		action_feedback.emit("MSG_CANNOT_REFUEL_STATE", [])
		return {"ok": false, "reason": "REACTOR_STATE_LOCKED"}

	var rec := carried_records.back() as FuelAssemblyRecord
	rec.state = FuelAssemblyRecord.AssemblyState.IN_TRANSFER
	var res := reactor_controller.request_load_assembly(coord, rec)
	if not res["ok"]:
		rec.state = FuelAssemblyRecord.AssemblyState.CARRIED
		if res["reason"] == "SLOT_OCCUPIED" and reactor_controller.core_state.topology != null:
			var label := reactor_controller.core_state.topology.get_slot_label(coord)
			action_feedback.emit("PROMPT_SLOT_OCCUPIED", [label])
		return res

	carried_records.pop_back()
	_sync_carried_visuals()
	if player_controller != null:
		player_controller.is_carrying_fuel = is_carrying()
		player_controller.play_interact_animation()
	carried_changed.emit(carried_record)
	return {"ok": true, "reason": "", "record": rec}


func unload_from_core_to_hands(coord: Vector2i) -> Dictionary:
	if reactor_controller == null:
		return {"ok": false, "reason": "NO_CONTROLLER"}
	if get_remaining_capacity() <= 0:
		action_feedback.emit("PROMPT_CARRY_FULL", [MAX_CARRY_CAPACITY])
		return {"ok": false, "reason": "CARRY_CAPACITY_FULL"}
	if not reactor_controller.can_modify_core():
		action_feedback.emit("MSG_CANNOT_REFUEL_STATE", [])
		return {"ok": false, "reason": "REACTOR_STATE_LOCKED"}

	var rec := reactor_controller.request_unload_assembly(coord)
	if rec == null:
		return {"ok": false, "reason": "SLOT_EMPTY"}

	carried_records.append(rec)
	_sync_carried_visuals()
	if player_controller != null:
		player_controller.is_carrying_fuel = true
		player_controller.play_interact_animation()
	carried_changed.emit(carried_record)
	return {"ok": true, "reason": "", "record": rec}


func _sync_carried_visuals() -> void:
	_clear_carried_visuals()
	if player_controller == null or reactor_controller == null or carried_records.is_empty():
		return
	var socket := player_controller.get_carry_socket()
	var total := carried_records.size()
	var vis_count := mini(total, MAX_VISUAL_CARRY_BUNDLES)
	var start_idx := total - vis_count

	for i in range(vis_count):
		var rec := carried_records[start_idx + i]
		var fdef := reactor_controller.fuel_inventory.get_fuel_definition(rec.fuel_type_id)
		if fdef == null:
			continue
		var vis := FuelAssembly.new()
		vis.name = "Carried_%d_%s" % [i, rec.assembly_id]
		vis.setup(rec.assembly_id, fdef)
		if vis_count == 1:
			vis.set_carried_mode(true)
			vis.position = Vector3(0.0, -0.35, 0.0)
		else:
			vis.scale = Vector3(0.46, 0.46, 0.46)
			var cols := mini(vis_count, 3)
			var col_i := i % 3
			var row_i := i / 3
			var x_off := (float(col_i) - float(cols - 1) * 0.5) * 0.21
			var z_off := -float(row_i) * 0.19
			vis.position = Vector3(x_off, -0.26, z_off)
		socket.add_child(vis)
		_carried_visuals.append(vis)


func _clear_carried_visuals() -> void:
	for vis in _carried_visuals:
		if is_instance_valid(vis):
			vis.queue_free()
	_carried_visuals.clear()
