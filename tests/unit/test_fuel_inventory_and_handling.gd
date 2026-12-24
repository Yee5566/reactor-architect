extends RefCounted
## Unit tests for unlimited FuelInventory accounting, unique Assembly IDs,
## 100% single-fuel-type full-core loading, and FuelHandling invariants.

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
	if not _ctrl.fuel_inventory.verify_accounting_invariants(_ctrl.core_state, _handling.carried_record):
		errors.append("Initial inventory invariants failed")
	_cleanup()
	return errors


func test_pickup_place_unload_return_and_guards() -> Array:
	var errors: Array = []

	# Pick up FUEL_L (dynamically minted)
	var r1 := _handling.pick_up_from_storage(&"FUEL_L")
	if not r1["ok"]:
		errors.append("Expected pick up FUEL_L to succeed")

	# Prevent carrying a second assembly simultaneously
	var r_double_carry := _handling.pick_up_from_storage(&"FUEL_H")
	if r_double_carry["ok"] or r_double_carry["reason"] != "ALREADY_CARRYING":
		errors.append("Should reject carrying second fuel assembly")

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
		errors.append("Hands should be empty after placing into core")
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

	if not _ctrl.fuel_inventory.verify_accounting_invariants(_ctrl.core_state, _handling.carried_record):
		errors.append("Accounting invariants broken after full lifecycle")

	_cleanup()
	return errors


func test_single_fuel_type_full_37_slot_loading() -> Array:
	## Verifies a player can fill 100% of all 37 NuScale core slots with a single fuel type (FUEL_BA)
	## with zero stock limits and 37 strictly unique Assembly IDs.
	var errors: Array = []
	var valid_coords := _ctrl.core_state.topology.get_valid_coords()
	var seen_ids: Dictionary = {}

	for i in range(valid_coords.size()):
		var p := _handling.pick_up_from_storage(&"FUEL_BA")
		if not p["ok"]:
			errors.append("Unlimited pickup failed for FUEL_BA at slot #%d" % i)
			break
		var aid: String = _handling.carried_record.assembly_id
		if seen_ids.has(aid):
			errors.append("Duplicate assembly_id minted: %s" % aid)
		seen_ids[aid] = true
		var l := _handling.place_carried_into_core(valid_coords[i])
		if not l["ok"]:
			errors.append("Failed load at coord %s" % str(valid_coords[i]))
			break

	if _ctrl.core_state.get_loaded_count() != 37:
		errors.append("Expected 37 FUEL_BA assemblies loaded, got %d" % _ctrl.core_state.get_loaded_count())
	if seen_ids.size() != 37:
		errors.append("Expected 37 unique FUEL_BA Assembly IDs, got %d" % seen_ids.size())

	var snap := _ctrl.create_core_snapshot()
	if snap.loaded_count != 37 or snap.get_valid_slot_count() != 37:
		errors.append("CoreSnapshot counts mismatch: %d / %d" % [snap.loaded_count, snap.get_valid_slot_count()])
	if not _ctrl.fuel_inventory.verify_accounting_invariants(_ctrl.core_state, _handling.carried_record):
		errors.append("Accounting invariants failed when all 37 slots loaded with single fuel type")

	var cleared := _ctrl.request_clear_core_to_storage()
	if cleared != 37 or _ctrl.core_state.get_loaded_count() != 0:
		errors.append("Clear core failed: cleared=%d remaining=%d" % [cleared, _ctrl.core_state.get_loaded_count()])
	if not _ctrl.fuel_inventory.verify_accounting_invariants(_ctrl.core_state, _handling.carried_record):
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
