extends RefCounted
## Unit tests for SaveManager (round-trip persistence + accounting invariants),
## MissionManager (7-step tutorial progression & Core Design Grade), and CharacterAvatar species switching.

const TEMP_SAVE_PATH: String = "user://test_core_save_tmp.json"
const TEMP_SETTINGS_PATH: String = "user://test_settings_tmp.json"


func test_save_and_load_roundtrip_preserves_inventory_invariants() -> Array:
	var errors: Array = []
	var ctrl := ReactorController.new()
	ctrl.load_reactor_definition(load("res://data/reactors/nuscale_smr.tres") as ReactorDefinition)
	var handling := FuelHandling.new()
	handling.setup(ctrl, null)
	var missions := MissionManager.new()
	missions.current_step = 3

	# Load a mixed 5-assembly configuration
	var placements := {
		Vector2i(3, 3): &"FUEL_BA",
		Vector2i(2, 3): &"FUEL_M",
		Vector2i(4, 3): &"FUEL_M",
		Vector2i(3, 2): &"FUEL_H",
		Vector2i(0, 2): &"DUMMY",
	}
	for coord in placements.keys():
		handling.pick_up_from_storage(placements[coord])
		handling.place_carried_into_core(coord)

	var save_res := SaveManager.save_core_layout(ctrl, missions, TEMP_SAVE_PATH)
	if not save_res["ok"] or int(save_res["slot_count"]) != 5:
		errors.append("Save failed: %s" % str(save_res))

	# Modify core completely + hold an assembly in hand, then load!
	ctrl.request_clear_core_to_storage()
	handling.pick_up_from_storage(&"FUEL_L")
	missions.current_step = 0

	var load_res := SaveManager.load_core_layout(ctrl, handling, missions, TEMP_SAVE_PATH)
	if not load_res["ok"] or int(load_res["slot_count"]) != 5:
		errors.append("Load failed: %s" % str(load_res))

	if handling.is_carrying():
		errors.append("Carried assembly should be returned to storage before loading layout")
	if ctrl.core_state.get_loaded_count() != 5:
		errors.append("Expected 5 restored slots, got %d" % ctrl.core_state.get_loaded_count())
	for coord in placements.keys():
		var rec := ctrl.core_state.get_assembly_at(coord)
		if rec == null or rec.fuel_type_id != placements[coord]:
			errors.append("Mismatch at restored slot %s" % str(coord))
	if missions.current_step != 3:
		errors.append("Expected restored tutorial step 3, got %d" % missions.current_step)
	if not ctrl.fuel_inventory.verify_accounting_invariants(ctrl.core_state, handling.carried_record):
		errors.append("Inventory accounting invariants violated after load_core_layout!")

	# Settings roundtrip
	SaveManager.save_settings({"locale": "en", "avatar_species": 3, "uniform_palette": 2}, TEMP_SETTINGS_PATH)
	var cfg := SaveManager.load_settings(TEMP_SETTINGS_PATH)
	if String(cfg.get("locale", "")) != "en" or int(cfg.get("avatar_species", -1)) != 3:
		errors.append("Settings roundtrip mismatch: %s" % str(cfg))

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_SAVE_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_SETTINGS_PATH))
	missions.free()
	handling.free()
	ctrl.free()
	return errors


func test_seven_step_tutorial_progression_and_design_scoring() -> Array:
	var errors: Array = []
	var ctrl := ReactorController.new()
	ctrl.load_reactor_definition(load("res://data/reactors/nuscale_smr.tres") as ReactorDefinition)
	var handling := FuelHandling.new()
	handling.setup(ctrl, null)
	var missions := MissionManager.new()

	if missions.current_step != 0:
		errors.append("Tutorial must start at step 0")

	# Step 01: Move character
	missions.notify_player_moved(2.5)
	if missions.current_step != 1:
		errors.append("Expected advance to step 1 after movement, got %d" % missions.current_step)

	# Step 02 & 03: Load 16 fuel assemblies (partial core with low-PPF out-in style mix!)
	var center_coords: Array[Vector2i] = [Vector2i(3, 3), Vector2i(2, 3), Vector2i(4, 3), Vector2i(3, 2), Vector2i(3, 4)]
	var outer_coords: Array[Vector2i] = [
		Vector2i(2, 2), Vector2i(4, 2), Vector2i(2, 4), Vector2i(4, 4),
		Vector2i(3, 1), Vector2i(3, 5), Vector2i(1, 3), Vector2i(5, 3),
		Vector2i(2, 1), Vector2i(4, 1), Vector2i(2, 5),
	]
	for c in center_coords:
		handling.pick_up_from_storage(&"FUEL_M")
		handling.place_carried_into_core(c)
		missions.notify_fuel_placed(ctrl)
	for c in outer_coords:
		handling.pick_up_from_storage(&"FUEL_H")
		handling.place_carried_into_core(c)
		missions.notify_fuel_placed(ctrl)

	if missions.current_step != 3:
		errors.append("Expected advance to step 3 after >= 8 assemblies placed, got %d" % missions.current_step)

	# Step 04: Run Core Analysis & verify Core Design Score
	var res := ctrl.run_core_analysis(false)
	missions.notify_analysis_run(ctrl)
	if missions.current_step != 4:
		errors.append("Expected advance to step 4 after analysis, got %d" % missions.current_step)

	var grade_info := MissionManager.evaluate_core_design(res)
	if not grade_info["valid"] or int(grade_info["score"]) < 60:
		errors.append("Expected high design score for out-in partial core, got %s" % str(grade_info))

	# Step 05: Start up & adjust control rods
	var st_res := ctrl.request_startup_with_current_core()
	if not st_res["ok"]:
		errors.append("Startup failed during tutorial test")
	missions.notify_rod_adjusted_while_operating(ctrl)
	if missions.current_step != 5:
		errors.append("Expected advance to step 5 after operating rod adjustment, got %d" % missions.current_step)

	# Step 06: View heatmap / 3D power bars
	missions.notify_heatmap_mode_viewed(HeatmapRenderer.DisplayMode.POWER_BARS_3D, ctrl)
	if missions.current_step != 6:
		errors.append("Expected advance to step 6 after viewing 3D power bars, got %d" % missions.current_step)

	# Step 07: SCRAM & observe decay heat cooldown -> Tutorial Complete (7/7)!
	ctrl.request_scram()
	missions.notify_scram_cooldown_observed(ctrl)
	if missions.current_step != 7:
		errors.append("Expected all 7 tutorial steps complete (step == 7), got %d" % missions.current_step)

	missions.free()
	handling.free()
	ctrl.free()
	return errors


func test_cute_animal_avatar_species_switching() -> Array:
	var errors: Array = []
	var avatar := CharacterAvatar.new()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.add_child(avatar)
		for expected_sp in [
			CharacterAvatar.Species.SHIBA_ENGINEER,
			CharacterAvatar.Species.CAT_ENGINEER,
			CharacterAvatar.Species.CAPYBARA_ENGINEER,
			CharacterAvatar.Species.HUMAN_ENGINEER,
		]:
			var sp := avatar.cycle_species()
			if sp != expected_sp:
				errors.append("Expected species %d, got %d" % [expected_sp, sp])
			if avatar.carry_socket == null:
				errors.append("CarrySocket3D missing after switching to species %d" % sp)
		tree.root.remove_child(avatar)
	if avatar != null and tree != null and tree.root != null:
		pass
	avatar.free()
	return errors


func test_corrupt_save_and_duplicate_coord_hardening() -> Array:
	var errors: Array = []
	var ctrl := ReactorController.new()
	ctrl.load_reactor_definition(load("res://data/reactors/nuscale_smr.tres") as ReactorDefinition)
	var handling := FuelHandling.new()
	handling.setup(ctrl, null)
	var missions := MissionManager.new()

	# 1. Corrupt non-JSON file must fail gracefully without crashing
	var bad_file := FileAccess.open(TEMP_SAVE_PATH, FileAccess.WRITE)
	bad_file.store_string("{not valid json")
	bad_file.close()
	var r_corrupt := SaveManager.load_core_layout(ctrl, handling, missions, TEMP_SAVE_PATH)
	if r_corrupt["ok"] or r_corrupt["reason"] != "CORRUPT_JSON":
		errors.append("Expected CORRUPT_JSON, got %s" % str(r_corrupt))

	# 2. Malicious/hand-edited JSON with duplicate (3,3) coordinates, invalid (-9,99), unknown fuel, and non-Dict missions
	var dup_payload := {
		"schema_version": 1,
		"reactor_id": String(ctrl.reactor_definition.reactor_id),
		"loaded_slots": [
			{"x": 3, "y": 3, "fuel_type_id": "FUEL_H"},
			{"x": 3, "y": 3, "fuel_type_id": "FUEL_L"},
			{"x": -9, "y": 99, "fuel_type_id": "FUEL_M"},
			{"x": 2, "y": 3, "fuel_type_id": "NON_EXISTENT_FUEL"},
		],
		"missions": "corrupt_non_dict_string",
	}
	var f2 := FileAccess.open(TEMP_SAVE_PATH, FileAccess.WRITE)
	f2.store_string(JSON.stringify(dup_payload))
	f2.close()

	var r_dup := SaveManager.load_core_layout(ctrl, handling, missions, TEMP_SAVE_PATH)
	if not r_dup["ok"] or int(r_dup["slot_count"]) != 1:
		errors.append("Expected exactly 1 valid deduplicated slot loaded, got %s" % str(r_dup))
	if not ctrl.fuel_inventory.verify_accounting_invariants(ctrl.core_state, handling.carried_record):
		errors.append("Inventory invariants broken after loading deduplicated/corrupt payload!")

	# 3. Block load while in ANALYZING state
	ctrl.request_transition_state(ReactorStateMachine.State.ANALYZING)
	var r_locked := SaveManager.load_core_layout(ctrl, handling, missions, TEMP_SAVE_PATH)
	if r_locked["ok"] or r_locked["reason"] != "REACTOR_ACTIVE":
		errors.append("Load must be blocked during ANALYZING state, got %s" % str(r_locked))

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_SAVE_PATH))
	missions.free()
	handling.free()
	ctrl.free()
	return errors


func test_avatar_carry_preservation_and_blink_update() -> Array:
	var errors: Array = []
	var avatar := CharacterAvatar.new()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.add_child(avatar)
		var dummy_carried := Node3D.new()
		dummy_carried.name = "DummyCarriedFuel"
		avatar.carry_socket.add_child(dummy_carried)

		# Switch across all 4 species while carrying -> child node must stay attached to new carry_socket!
		for _i in range(4):
			avatar.cycle_species()
			avatar.update_animation(0.8, true, true, 0.2)
			if avatar.carry_socket == null or avatar.carry_socket.get_node_or_null("DummyCarriedFuel") == null:
				errors.append("Carried visual lost when cycling avatar species!")
				break
		tree.root.remove_child(avatar)
	avatar.free()
	return errors
