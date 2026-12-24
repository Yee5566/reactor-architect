class_name SaveManager
extends RefCounted
## Local persistence manager for core configurations and player settings using Godot user:// paths.
## Hardened against corrupt JSON, duplicate coordinates, out-of-range types, and active-state loads.

const DEFAULT_SAVE_PATH: String = "user://reactor_core_save.json"
const DEFAULT_SETTINGS_PATH: String = "user://user_settings.json"
const SAVE_SCHEMA_VERSION: int = 1


static func save_core_layout(
	reactor_controller: ReactorController,
	mission_manager: Object = null,
	save_path: String = DEFAULT_SAVE_PATH
) -> Dictionary:
	if reactor_controller == null or reactor_controller.reactor_definition == null:
		return {"ok": false, "reason": "NO_REACTOR"}

	var slots_data: Array[Dictionary] = []
	var coords := reactor_controller.core_state.get_loaded_coords()
	for coord in coords:
		var rec := reactor_controller.core_state.get_assembly_at(coord)
		if rec != null:
			slots_data.append({
				"x": coord.x,
				"y": coord.y,
				"fuel_type_id": String(rec.fuel_type_id),
			})

	var payload: Dictionary = {
		"schema_version": SAVE_SCHEMA_VERSION,
		"reactor_id": String(reactor_controller.reactor_definition.reactor_id),
		"saved_unix_time": int(Time.get_unix_time_from_system()),
		"loaded_slots": slots_data,
	}

	if mission_manager != null and mission_manager.has_method("export_progress"):
		payload["missions"] = mission_manager.call("export_progress")

	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "reason": "FILE_WRITE_ERROR"}
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return {"ok": true, "reason": "", "slot_count": slots_data.size()}


static func has_saved_core_layout(save_path: String = DEFAULT_SAVE_PATH) -> bool:
	return FileAccess.file_exists(save_path)


static func load_core_layout(
	reactor_controller: ReactorController,
	fuel_handling: FuelHandling = null,
	mission_manager: Object = null,
	save_path: String = DEFAULT_SAVE_PATH
) -> Dictionary:
	if reactor_controller == null or reactor_controller.reactor_definition == null:
		return {"ok": false, "reason": "NO_REACTOR"}
	if not reactor_controller.can_modify_core():
		return {"ok": false, "reason": "REACTOR_ACTIVE"}
	if not FileAccess.file_exists(save_path):
		return {"ok": false, "reason": "NO_SAVE_FILE"}

	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return {"ok": false, "reason": "FILE_READ_ERROR"}
	var text := file.get_as_text()
	file.close()

	if text.strip_edges().is_empty():
		return {"ok": false, "reason": "CORRUPT_JSON"}

	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {"ok": false, "reason": "CORRUPT_JSON"}
	var data := json.data as Dictionary

	if String(data.get("reactor_id", "")) != String(reactor_controller.reactor_definition.reactor_id):
		return {"ok": false, "reason": "REACTOR_MISMATCH"}

	var raw_slots: Variant = data.get("loaded_slots", [])
	if typeof(raw_slots) != TYPE_ARRAY:
		return {"ok": false, "reason": "CORRUPT_SLOTS"}

	# Return ALL carried assemblies + clear core cleanly before reconstructing saved layout
	if fuel_handling != null and fuel_handling.is_carrying():
		fuel_handling.return_all_carried_to_storage()
	reactor_controller.request_clear_core_to_storage()

	var slots_arr := raw_slots as Array
	var seen_coords: Dictionary = {}
	var restored_count: int = 0

	for item in slots_arr:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var entry := item as Dictionary
		var coord := Vector2i(int(entry.get("x", -1)), int(entry.get("y", -1)))
		if seen_coords.has(coord):
			continue
		if not reactor_controller.core_state.is_valid_slot(coord):
			continue
		var ftype_str := String(entry.get("fuel_type_id", "")).strip_edges()
		if ftype_str.is_empty():
			continue
		var ftype := StringName(ftype_str)
		var rec := reactor_controller.fuel_inventory.take_from_storage(ftype)
		if rec == null:
			continue
		var res := reactor_controller.request_load_assembly(coord, rec)
		if res["ok"]:
			seen_coords[coord] = true
			restored_count += 1
		else:
			reactor_controller.fuel_inventory.return_to_storage(rec)

	if mission_manager != null and data.has("missions") and typeof(data["missions"]) == TYPE_DICTIONARY:
		if mission_manager.has_method("import_progress"):
			mission_manager.call("import_progress", data["missions"])

	return {"ok": true, "reason": "", "slot_count": restored_count}


static func save_settings(settings: Dictionary, settings_path: String = DEFAULT_SETTINGS_PATH) -> bool:
	var file := FileAccess.open(settings_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(settings, "\t"))
	file.close()
	return true


static func load_settings(settings_path: String = DEFAULT_SETTINGS_PATH) -> Dictionary:
	if not FileAccess.file_exists(settings_path):
		return {}
	var file := FileAccess.open(settings_path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	if text.strip_edges().is_empty():
		return {}
	var json := JSON.new()
	if json.parse(text) == OK and typeof(json.data) == TYPE_DICTIONARY:
		return json.data as Dictionary
	return {}
