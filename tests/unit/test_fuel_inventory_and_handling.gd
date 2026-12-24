extends RefCounted
## Unit tests for unlimited FuelInventory accounting, unique Assembly IDs,
## batch multi-carry stacking (up to 37 assemblies), single-fuel full-core loading, and FuelHandling invariants.

var _ctrl: ReactorController
var _handling: FuelHandling


func before_each() -> void:
	if _ctrl != null:
		_ctrl.free()
	if _handling != null:
		_handling.free()
	_ctrl = ReactorController.new()
	var def := load("res://data/reactors/nuscale_smr.tres") as ReactorDefinition
	_ctrl.load_reactor_definition(def)
	_handling = FuelHandling.new()
	_handling.setup(_ctrl, null)


func test_five_fuel_types_and_unlimited_flag() -> Array:
	var errors: Array = []
	if not _ctrl.fuel_inventory.is_unlimited():
		errors.append("Expected FuelInventory.is_unlimited() == true")
	var defs := _ctrl.fuel_inventory.get_fuel_definitions()
	if defs.size() != 5:
		errors.append("Expected 5 fuel types, got %d" % defs.size())
	for required_id in [&"FUEL_L", &"FUEL_M", &"FUEL_H", &"FUEL_BA", &"DUMMY"]:
		if _ctrl.fuel_inventory.get_fuel_definition(required_id) == null:
			errors.append("Missing required fuel definition: %s" % String(required_id))
	if not _ctrl.fuel_inventory.verify_accounting_invariants(_ctrl.core_state, _handling.carried_records):
		errors.append("Initial inventory invariants failed")
	_cleanup()
	return errors


func test_pickup_place_unload_return_and_guards() -> Array:
	var errors: Array = []

	# Pick up FUEL_L (dynamically minted)
	var r1 := _handling.pick_up_from_storage(&"FUEL_L")
	if not r1["ok"] or _handling.get_carried_count() != 1:
		errors.append("Expected pick up FUEL_L to succeed")

	# Prevent placing into masked invalid corner (0,0)
	var r_invalid := _handling.place_carried_into_core(Vector2i(0, 0))
	if r_invalid["ok"] or r_invalid["reason"] != "INVALID_SLOT":
		errors.append("Should reject loading into invalid corner slot (0,0)")
	if not _handling.is_carrying():
		errors.append("Assembly should remain carried after rejected invalid placement")

	# Place into valid center slot D4 (3,3)
	var placed_id: String = _handling.carried_record.assembly_id
	var r_place := _handling.place_carried_into_core(Vector2i(3, 3))
	if not r_place["ok"]:
		errors.append("Expected placement into D4 (3,3) to succeed")
	if _handling.is_carrying():
		errors.append("Hands should be empty after placing last bundle into core")
	if _ctrl.core_state.configuration_revision != 1:
		errors.append("Expected configuration_revision == 1, got %d" % _ctrl.core_state.configuration_revision)

	# Prevent duplicate Assembly ID in a second slot
	var same_record := _ctrl.core_state.get_assembly_at(Vector2i(3, 3))
	var r_dup := _ctrl.core_state.can_place_assembly(Vector2i(3, 4), same_record)
	if r_dup["ok"] or r_dup["reason"] != "DUPLICATE_ASSEMBLY_ID":
		errors.append("CoreState must prevent same Assembly ID in two slots")

	# Prevent double-loading occupied slot D4
	_handling.pick_up_from_storage(&"FUEL_M")
	var r_occ := _handling.place_carried_into_core(Vector2i(3, 3))
	if r_occ["ok"] or r_occ["reason"] != "SLOT_OCCUPIED":
		errors.append("Should reject loading into already occupied slot (3,3)")

	# Return FUEL_M to storage, then unload FUEL_L from D4 and return it
	var r_ret_m := _handling.return_carried_to_storage()
	if not r_ret_m["ok"]:
		errors.append("Failed to return FUEL_M to storage")
	var r_unload := _handling.unload_from_core_to_hands(Vector2i(3, 3))
	if not r_unload["ok"] or _handling.carried_record.assembly_id != placed_id:
		errors.append("Failed to unload exact assembly ID from D4")
	var r_ret_l := _handling.return_carried_to_storage()
	if not r_ret_l["ok"]:
		errors.append("Failed to return unloaded FUEL_L to storage")

	# Verify recycled assembly ID is reused cleanly on next pickup
	var r_reuse := _handling.pick_up_from_storage(&"FUEL_L")
	if not r_reuse["ok"] or _handling.carried_record.assembly_id != placed_id:
		errors.append("Expected recycled FUEL_L assembly ID %s to be reused" % placed_id)
	_handling.return_carried_to_storage()

	if not _ctrl.fuel_inventory.verify_accounting_invariants(_ctrl.core_state, _handling.carried_records):
		errors.append("Accounting invariants broken after full lifecycle")

	_cleanup()
	return errors


func test_batch_multi_carry_mixed_types_and_capacity_limit() -> Array:
	## Verifies picking up multiple fuel types in batches, LIFO placement order,
	## 37-assembly carry capacity cap, batch unloading, and return_all_carried_to_storage invariants.
	var errors: Array = []

	var b1 := _handling.pick_up_multiple_from_storage(&"FUEL_H", 5)
	if not b1["ok"] or int(b1["taken_count"]) != 5 or _handling.get_carried_count() != 5:
		errors.append("Expected 5 FUEL_H carried, got %s" % str(b1))

	var b2 := _handling.pick_up_multiple_from_storage(&"FUEL_BA", 10)
	if not b2["ok"] or int(b2["taken_count"]) != 10 or _handling.get_carried_count() != 15:
		errors.append("Expected 15 total carried (5 FUEL_H + 10 FUEL_BA), got %d" % _handling.get_carried_count())

	var summary := _handling.get_carried_summary()
	if int(summary.get(&"FUEL_H", 0)) != 5 or int(summary.get(&"FUEL_BA", 0)) != 10:
		errors.append("Carried summary mismatch: %s" % str(summary))

	# LIFO order: top of stack should be FUEL_BA
	if _handling.carried_record.fuel_type_id != &"FUEL_BA":
		errors.append("Expected top-of-stack fuel to be FUEL_BA")

	# Fill remaining capacity (37 - 15 = 22) by requesting 30 -> clamped cleanly to 22
	var b3 := _handling.pick_up_multiple_from_storage(&"FUEL_M", 30)
	if not b3["ok"] or int(b3["taken_count"]) != 22 or _handling.get_carried_count() != 37:
		errors.append("Expected clamped pickup of 22 to reach cap 37, got %s (count=%d)" % [str(b3), _handling.get_carried_count()])

	# Attempting 38th must reject cleanly with CARRY_CAPACITY_FULL
	var b_over := _handling.pick_up_from_storage(&"FUEL_L")
	if b_over["ok"] or b_over["reason"] != "CARRY_CAPACITY_FULL":
		errors.append("Expected CARRY_CAPACITY_FULL at 37 cap, got %s" % str(b_over))

	if not _ctrl.fuel_inventory.verify_accounting_invariants(_ctrl.core_state, _handling.carried_records):
		errors.append("Accounting invariants failed while carrying 37 mixed assemblies")

	# Place 2 from top of stack (FUEL_M), then unload both right back into hands
	_handling.place_carried_into_core(Vector2i(3, 3))
	_handling.place_carried_into_core(Vector2i(3, 4))
	if _handling.get_carried_count() != 35 or _ctrl.core_state.get_loaded_count() != 2:
		errors.append("Expected 35 carried and 2 loaded after placing 2")
	_handling.unload_from_core_to_hands(Vector2i(3, 3))
	_handling.unload_from_core_to_hands(Vector2i(3, 4))
	if _handling.get_carried_count() != 37 or _ctrl.core_state.get_loaded_count() != 0:
		errors.append("Expected 37 carried after unloading both back to hands")

	# Return all 37 in one batch call
	var ret_all := _handling.return_all_carried_to_storage()
	if not ret_all["ok"] or int(ret_all["returned_count"]) != 37 or _handling.is_carrying():
		errors.append("Expected return_all_carried_to_storage to return 37, got %s" % str(ret_all))

	if not _ctrl.fuel_inventory.verify_accounting_invariants(_ctrl.core_state, _handling.carried_records):
		errors.append("Accounting invariants broken after return_all_carried_to_storage")

	_cleanup()
	return errors


func test_single_fuel_type_full_37_slot_loading() -> Array:
	## Verifies a player can pick up ALL 37 FUEL_BA assemblies in one single batch
	## and continuously load all 37 NuScale core slots with 37 strictly unique Assembly IDs.
	var errors: Array = []
	var valid_coords := _ctrl.core_state.topology.get_valid_coords()
	var seen_ids: Dictionary = {}

	var batch_res := _handling.pick_up_multiple_from_storage(&"FUEL_BA", 37)
	if not batch_res["ok"] or int(batch_res["taken_count"]) != 37:
		errors.append("Failed single-batch pickup of 37 FUEL_BA: %s" % str(batch_res))
		_cleanup()
		return errors

	for i in range(valid_coords.size()):
		var aid: String = _handling.carried_record.assembly_id
		if seen_ids.has(aid):
			errors.append("Duplicate assembly_id minted: %s" % aid)
		seen_ids[aid] = true
		var l := _handling.place_carried_into_core(valid_coords[i])
		if not l["ok"]:
			errors.append("Failed load at coord %s" % str(valid_coords[i]))
			break

	if _ctrl.core_state.get_loaded_count() != 37 or _handling.is_carrying():
		errors.append("Expected 37 loaded & 0 carried, got loaded=%d carried=%d" % [_ctrl.core_state.get_loaded_count(), _handling.get_carried_count()])
	if seen_ids.size() != 37:
		errors.append("Expected 37 unique FUEL_BA Assembly IDs, got %d" % seen_ids.size())

	var snap := _ctrl.create_core_snapshot()
	if snap.loaded_count != 37 or snap.get_valid_slot_count() != 37:
		errors.append("CoreSnapshot counts mismatch: %d / %d" % [snap.loaded_count, snap.get_valid_slot_count()])
	if not _ctrl.fuel_inventory.verify_accounting_invariants(_ctrl.core_state, _handling.carried_records):
		errors.append("Accounting invariants failed when all 37 slots loaded with single fuel type")

	var cleared := _ctrl.request_clear_core_to_storage()
	if cleared != 37 or _ctrl.core_state.get_loaded_count() != 0:
		errors.append("Clear core failed: cleared=%d remaining=%d" % [cleared, _ctrl.core_state.get_loaded_count()])
	if not _ctrl.fuel_inventory.verify_accounting_invariants(_ctrl.core_state, _handling.carried_records):
		errors.append("Accounting invariants failed after clearing core")

	_cleanup()
	return errors


func _cleanup() -> void:
	if _ctrl != null:
		_ctrl.free()
		_ctrl = null
	if _handling != null:
		_handling.free()
		_handling = null
