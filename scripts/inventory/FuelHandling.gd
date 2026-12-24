class_name FuelHandling
extends Node
## Manages player fuel pick-up, carrying, core loading, unloading, and storage return.
## Strictly enforces single-carry limit, unique Assembly IDs, valid slots, and reactor state locks.

signal carried_changed(record: FuelAssemblyRecord)
signal action_feedback(message_key: String, args: Array)

var reactor_controller: ReactorController
var player_controller: PlayerController

var carried_record: FuelAssemblyRecord = null
var _carried_visual: FuelAssembly = null


func setup(p_reactor_controller: ReactorController, p_player: PlayerController = null) -> void:
	reactor_controller = p_reactor_controller
	player_controller = p_player
	_clear_carried_visual()
	carried_record = null
	if player_controller != null:
		player_controller.is_carrying_fuel = false
	carried_changed.emit(null)


func is_carrying() -> bool:
	return carried_record != null


func get_carried_definition() -> FuelDefinition:
	if carried_record == null or reactor_controller == null:
		return null
	return reactor_controller.fuel_inventory.get_fuel_definition(carried_record.fuel_type_id)


func pick_up_from_storage(fuel_type_id: StringName) -> Dictionary:
	if reactor_controller == null:
		return {"ok": false, "reason": "NO_CONTROLLER"}
	if carried_record != null:
		action_feedback.emit("PROMPT_CARRY_FULL", [])
		return {"ok": false, "reason": "ALREADY_CARRYING"}
	if not reactor_controller.can_modify_core():
		action_feedback.emit("MSG_CANNOT_REFUEL_STATE", [])
		return {"ok": false, "reason": "REACTOR_STATE_LOCKED"}

	var rec := reactor_controller.fuel_inventory.take_from_storage(fuel_type_id)
	if rec == null:
		action_feedback.emit("MSG_NO_FUEL_IN_STOCK", [])
		return {"ok": false, "reason": "OUT_OF_STOCK"}

	carried_record = rec
	_attach_carried_visual(rec)
	if player_controller != null:
		player_controller.is_carrying_fuel = true
		player_controller.play_interact_animation()
	carried_changed.emit(carried_record)
	return {"ok": true, "reason": "", "record": rec}


func return_carried_to_storage() -> Dictionary:
	if reactor_controller == null or carried_record == null:
		return {"ok": false, "reason": "NOT_CARRYING"}
	var rec := carried_record
	var ok := reactor_controller.fuel_inventory.return_to_storage(rec)
	if not ok:
		return {"ok": false, "reason": "RETURN_FAILED"}
	carried_record = null
	_clear_carried_visual()
	if player_controller != null:
		player_controller.is_carrying_fuel = false
		player_controller.play_interact_animation()
	carried_changed.emit(null)
	return {"ok": true, "reason": "", "record": rec}


func place_carried_into_core(coord: Vector2i) -> Dictionary:
	if reactor_controller == null:
		return {"ok": false, "reason": "NO_CONTROLLER"}
	if carried_record == null:
		return {"ok": false, "reason": "NOT_CARRYING"}
	if not reactor_controller.can_modify_core():
		action_feedback.emit("MSG_CANNOT_REFUEL_STATE", [])
		return {"ok": false, "reason": "REACTOR_STATE_LOCKED"}

	var rec := carried_record
	rec.state = FuelAssemblyRecord.AssemblyState.IN_TRANSFER
	var res := reactor_controller.request_load_assembly(coord, rec)
	if not res["ok"]:
		rec.state = FuelAssemblyRecord.AssemblyState.CARRIED
		if res["reason"] == "SLOT_OCCUPIED" and reactor_controller.core_state.topology != null:
			var label := reactor_controller.core_state.topology.get_slot_label(coord)
			action_feedback.emit("PROMPT_SLOT_OCCUPIED", [label])
		return res

	carried_record = null
	_clear_carried_visual()
	if player_controller != null:
		player_controller.is_carrying_fuel = false
		player_controller.play_interact_animation()
	carried_changed.emit(null)
	return {"ok": true, "reason": "", "record": rec}


func unload_from_core_to_hands(coord: Vector2i) -> Dictionary:
	if reactor_controller == null:
		return {"ok": false, "reason": "NO_CONTROLLER"}
	if carried_record != null:
		action_feedback.emit("PROMPT_CARRY_FULL", [])
		return {"ok": false, "reason": "ALREADY_CARRYING"}
	if not reactor_controller.can_modify_core():
		action_feedback.emit("MSG_CANNOT_REFUEL_STATE", [])
		return {"ok": false, "reason": "REACTOR_STATE_LOCKED"}

	var rec := reactor_controller.request_unload_assembly(coord)
	if rec == null:
		return {"ok": false, "reason": "SLOT_EMPTY"}

	carried_record = rec
	_attach_carried_visual(rec)
	if player_controller != null:
		player_controller.is_carrying_fuel = true
		player_controller.play_interact_animation()
	carried_changed.emit(carried_record)
	return {"ok": true, "reason": "", "record": rec}


func _attach_carried_visual(rec: FuelAssemblyRecord) -> void:
	_clear_carried_visual()
	if player_controller == null or reactor_controller == null:
		return
	var fdef := reactor_controller.fuel_inventory.get_fuel_definition(rec.fuel_type_id)
	if fdef == null:
		return
	var vis := FuelAssembly.new()
	vis.name = "Carried_%s" % rec.assembly_id
	vis.setup(rec.assembly_id, fdef)
	vis.set_carried_mode(true)
	vis.position = Vector3(0.0, -0.35, 0.0)
	player_controller.get_carry_socket().add_child(vis)
	_carried_visual = vis


func _clear_carried_visual() -> void:
	if is_instance_valid(_carried_visual):
		_carried_visual.queue_free()
	_carried_visual = null
