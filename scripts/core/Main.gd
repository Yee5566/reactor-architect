extends Node3D
## Root gameplay scene assembling ReactorController, PowerPlantWorld, NuScaleReactor3D,
## PlayerEngineer, CameraRig, FuelHandling, InteractionManager, MissionManager, SaveManager, and MainHUD.

@onready var reactor_controller: ReactorController = $ReactorController
@onready var world: PowerPlantWorld = $PowerPlantWorld
@onready var player: PlayerController = $PlayerEngineer
@onready var camera_rig: CameraController = $CameraRig
@onready var fuel_handling: FuelHandling = $FuelHandling
@onready var interaction_manager: InteractionManager = $InteractionManager
@onready var main_hud: MainHUD = $MainHUD

var active_reactor_visual: NuScaleReactor3D
var sound_synth: SoundSynth
var mission_manager: MissionManager
var _heatmap_refresh_queued: bool = false


func _ready() -> void:
	sound_synth = SoundSynth.new()
	sound_synth.name = "SoundSynth"
	add_child(sound_synth)

	mission_manager = MissionManager.new()
	mission_manager.name = "MissionManager"
	add_child(mission_manager)

	_connect_signals()

	var reactor_res_path := GameManager.get_active_reactor_resource_path()
	var reactor_def := load(reactor_res_path) as ReactorDefinition
	if reactor_def == null:
		push_error("Main: Failed to load ReactorDefinition at %s" % reactor_res_path)
		return

	reactor_controller.load_reactor_definition(reactor_def)
	player.global_position = world.player_spawn.global_position
	player.camera_yaw_provider = Callable(camera_rig, "get_yaw")
	camera_rig.follow_target = player

	fuel_handling.setup(reactor_controller, player)
	interaction_manager.setup(player, camera_rig, reactor_controller, active_reactor_visual, fuel_handling)
	main_hud.bind_systems(reactor_controller, fuel_handling, active_reactor_visual, mission_manager)

	_restore_saved_settings()


func _connect_signals() -> void:
	reactor_controller.reactor_loaded.connect(_on_reactor_loaded)
	reactor_controller.core_slot_updated.connect(_on_core_slot_updated)
	reactor_controller.reactor_state_changed.connect(_on_reactor_state_changed)
	reactor_controller.analysis_completed.connect(_on_analysis_completed)
	reactor_controller.telemetry_updated.connect(_on_telemetry_updated)
	reactor_controller.status_feedback.connect(_on_feedback)
	reactor_controller.sfx_requested.connect(_on_sfx_requested)
	reactor_controller.fuel_inventory.inventory_changed.connect(_on_inventory_changed)

	fuel_handling.carried_changed.connect(_on_carried_changed)
	fuel_handling.action_feedback.connect(_on_feedback)

	player.moved_distance.connect(mission_manager.notify_player_moved)
	camera_rig.camera_interacted.connect(mission_manager.notify_camera_interacted)
	mission_manager.mission_updated.connect(func() -> void: main_hud.request_refresh())
	mission_manager.tutorial_step_completed.connect(_on_tutorial_step_completed)

	interaction_manager.prompt_changed.connect(main_hud.set_prompt_text)
	interaction_manager.slot_selected.connect(main_hud.show_slot_inspector)
	interaction_manager.control_console_requested.connect(main_hud.open_control_panel)
	interaction_manager.cancel_requested.connect(main_hud.close_all_modals)

	main_hud.analyze_pressed.connect(_on_analyze_pressed)
	main_hud.core_view_pressed.connect(interaction_manager.toggle_core_analysis_view)
	main_hud.view_mode_pressed.connect(_on_view_mode_pressed)
	main_hud.clear_core_pressed.connect(_on_clear_core_pressed)
	main_hud.outfit_color_pressed.connect(_on_outfit_color_pressed)
	main_hud.avatar_species_pressed.connect(_on_avatar_species_pressed)
	main_hud.save_layout_pressed.connect(_on_save_layout_pressed)
	main_hud.load_layout_pressed.connect(_on_load_layout_pressed)
	main_hud.mode_toggle_pressed.connect(_on_mode_toggle_pressed)
	main_hud.skip_tutorial_step_pressed.connect(func() -> void: mission_manager.advance_step_manually())
	main_hud.startup_pressed.connect(_on_startup_pressed)
	main_hud.scram_pressed.connect(_on_scram_pressed)
	main_hud.cooldown_done_pressed.connect(_on_cooldown_done_pressed)
	main_hud.rod_insertion_changed.connect(_on_rod_insertion_changed)
	main_hud.cooling_changed.connect(reactor_controller.set_cooling_capability)
	main_hud.cooling_drop_test_pressed.connect(reactor_controller.trigger_cooling_drop_test)
	main_hud.rod_perturb_test_pressed.connect(reactor_controller.trigger_rod_withdrawal_event)
	main_hud.visualization_changed.connect(_on_visualization_changed)
	main_hud.quick_pickup_requested.connect(_on_quick_pickup)
	main_hud.quick_return_requested.connect(_on_quick_return)
	main_hud.quick_return_all_requested.connect(_on_quick_return_all)
	main_hud.quick_unload_slot_requested.connect(_on_quick_unload_slot)

	GameManager.locale_changed.connect(_on_locale_changed)


func _on_reactor_loaded(reactor_def: ReactorDefinition) -> void:
	if is_instance_valid(active_reactor_visual):
		active_reactor_visual.queue_free()

	var scene := load(reactor_def.reactor_scene_path) as PackedScene
	if scene != null:
		active_reactor_visual = scene.instantiate() as NuScaleReactor3D
	else:
		active_reactor_visual = NuScaleReactor3D.new()

	world.reactor_mount.add_child(active_reactor_visual)
	active_reactor_visual.configure_topology(reactor_def.topology)
	active_reactor_visual.view_mode_changed.connect(_on_reactor_view_mode_changed)
	camera_rig.core_focus_point = active_reactor_visual.get_core_focus_world_position()

	world.build_storage_racks(
		reactor_controller.fuel_inventory.get_fuel_definitions()
	)


func _on_core_slot_updated(coord: Vector2i, record: FuelAssemblyRecord) -> void:
	if active_reactor_visual != null and active_reactor_visual.core_grid != null:
		var fdef: FuelDefinition = null
		if record != null:
			fdef = reactor_controller.fuel_inventory.get_fuel_definition(record.fuel_type_id)
		active_reactor_visual.core_grid.sync_slot_visual(coord, record, fdef, true)
		_queue_heatmap_refresh()
	if record != null:
		_on_sfx_requested("place")
		mission_manager.notify_fuel_placed(reactor_controller)
	main_hud.request_refresh()


func _on_inventory_changed(_fuel_type_id: StringName) -> void:
	main_hud.request_refresh()


func _on_carried_changed(record: FuelAssemblyRecord) -> void:
	if record != null:
		_on_sfx_requested("pickup")
	main_hud.request_refresh()


func _on_reactor_state_changed(_old_state: ReactorStateMachine.State, new_state: ReactorStateMachine.State) -> void:
	var is_warn := new_state == ReactorStateMachine.State.WARNING
	if active_reactor_visual != null:
		active_reactor_visual.set_operating_visual(reactor_controller.is_operating(), is_warn)
		active_reactor_visual.sync_transient_visuals(
			reactor_controller.kinetics.control_rod_insertion,
			reactor_controller.thermal.total_thermal_power,
			reactor_controller.thermal.natural_circ_flow,
			reactor_controller.thermal.coolant_temp_index
		)
	if world != null and world.control_console != null:
		if is_warn:
			world.control_console.set_alert_color(Color(1.0, 0.22, 0.16, 1.0))
		elif reactor_controller.is_operating():
			world.control_console.set_alert_color(Color(0.18, 0.85, 1.0, 1.0))
		elif new_state == ReactorStateMachine.State.COOLDOWN:
			world.control_console.set_alert_color(Color(0.98, 0.62, 0.16, 1.0))
		else:
			world.control_console.set_alert_color(Color(0.28, 0.85, 0.45, 1.0))

	if new_state == ReactorStateMachine.State.OPERATING:
		mission_manager.notify_rod_adjusted_while_operating(reactor_controller)
	elif new_state == ReactorStateMachine.State.COOLDOWN:
		mission_manager.notify_scram_cooldown_observed(reactor_controller)

	main_hud.refresh_all()


func _on_telemetry_updated() -> void:
	if active_reactor_visual != null:
		active_reactor_visual.sync_transient_visuals(
			reactor_controller.kinetics.control_rod_insertion,
			reactor_controller.thermal.total_thermal_power,
			reactor_controller.thermal.natural_circ_flow,
			reactor_controller.thermal.coolant_temp_index
		)
		var cfg := main_hud.get_visualization_settings()
		if cfg["mode"] == HeatmapRenderer.DisplayMode.TEMPERATURE:
			_refresh_core_heatmap()
	main_hud.refresh_telemetry()


func _on_sfx_requested(sfx_name: String) -> void:
	if is_instance_valid(sound_synth):
		sound_synth.play_sfx(sfx_name)


func _on_analysis_completed(result: SimulationResult) -> void:
	if result != null and result.is_valid():
		mission_manager.notify_analysis_run(reactor_controller)
		if active_reactor_visual != null and active_reactor_visual.current_view_mode == NuScaleReactor3D.ViewMode.NORMAL:
			active_reactor_visual.set_view_mode(NuScaleReactor3D.ViewMode.ANALYSIS)
		var cfg := main_hud.get_visualization_settings()
		if cfg["mode"] == HeatmapRenderer.DisplayMode.FUEL_TYPE:
			main_hud.set_visualization_mode(HeatmapRenderer.DisplayMode.RELATIVE_POWER)
		else:
			_refresh_core_heatmap()
	main_hud.refresh_all()


func _on_reactor_view_mode_changed(_new_mode: NuScaleReactor3D.ViewMode) -> void:
	main_hud.refresh_all()


func _on_feedback(message_key: String, args: Array) -> void:
	main_hud.show_toast(message_key, args)


func _on_tutorial_step_completed(step_idx: int) -> void:
	_on_sfx_requested("analyze")
	main_hud.show_toast("MSG_TUT_STEP_DONE", [step_idx + 1])


func _on_analyze_pressed() -> void:
	reactor_controller.run_core_analysis(true)
	main_hud.open_analysis_panel()


func _on_startup_pressed() -> void:
	# Safely return ALL carried fuel assemblies to storage before locking the core for operation
	if fuel_handling != null and fuel_handling.is_carrying():
		fuel_handling.return_all_carried_to_storage()
	var res := reactor_controller.request_startup_with_current_core()
	if res["ok"]:
		if active_reactor_visual != null:
			active_reactor_visual.set_view_mode(NuScaleReactor3D.ViewMode.CUTAWAY)
		interaction_manager.exit_core_analysis_view()
	main_hud.request_refresh()


func _on_scram_pressed() -> void:
	reactor_controller.request_scram()
	main_hud.refresh_all()


func _on_cooldown_done_pressed() -> void:
	reactor_controller.request_complete_cooldown_to_shutdown()
	main_hud.refresh_all()


func _on_rod_insertion_changed(val: float) -> void:
	reactor_controller.set_control_rod_insertion(val)
	mission_manager.notify_rod_adjusted_while_operating(reactor_controller)


func _on_visualization_changed(mode: HeatmapRenderer.DisplayMode, scale: HeatmapRenderer.ColorScale, fixed_scale: bool) -> void:
	mission_manager.notify_heatmap_mode_viewed(mode, reactor_controller)
	if active_reactor_visual != null and active_reactor_visual.core_grid != null:
		active_reactor_visual.core_grid.apply_visualization(
			reactor_controller.last_simulation_result,
			mode,
			scale,
			fixed_scale,
			reactor_controller.thermal
		)


func _queue_heatmap_refresh() -> void:
	if _heatmap_refresh_queued:
		return
	_heatmap_refresh_queued = true
	call_deferred("_flush_heatmap_refresh")


func _flush_heatmap_refresh() -> void:
	_heatmap_refresh_queued = false
	_refresh_core_heatmap()


func _refresh_core_heatmap() -> void:
	if active_reactor_visual == null or active_reactor_visual.core_grid == null:
		return
	var cfg := main_hud.get_visualization_settings()
	active_reactor_visual.core_grid.apply_visualization(
		reactor_controller.last_simulation_result,
		cfg["mode"],
		cfg["scale"],
		cfg["fixed"],
		reactor_controller.thermal
	)


func _on_view_mode_pressed() -> void:
	if active_reactor_visual != null:
		active_reactor_visual.cycle_view_mode()


func _on_clear_core_pressed() -> void:
	if fuel_handling.is_carrying():
		fuel_handling.return_all_carried_to_storage()
	reactor_controller.request_clear_core_to_storage()
	main_hud.set_visualization_mode(HeatmapRenderer.DisplayMode.FUEL_TYPE)
	main_hud.request_refresh()


func _on_outfit_color_pressed() -> void:
	player.cycle_outfit_color()
	_persist_settings()


func _on_avatar_species_pressed() -> void:
	player.cycle_avatar_species()
	_on_sfx_requested("pickup")
	main_hud.show_toast("MSG_AVATAR_CHANGED", [tr(player.get_species_translation_key())])
	_persist_settings()


func _on_mode_toggle_pressed() -> void:
	mission_manager.toggle_game_mode()
	_persist_settings()


func _on_save_layout_pressed() -> void:
	var res := SaveManager.save_core_layout(reactor_controller, mission_manager)
	_persist_settings()
	if res["ok"]:
		_on_sfx_requested("analyze")
		main_hud.show_toast("MSG_SAVE_SUCCESS", [int(res["slot_count"])])


func _on_load_layout_pressed() -> void:
	var res := SaveManager.load_core_layout(reactor_controller, fuel_handling, mission_manager)
	if res["ok"]:
		_on_sfx_requested("analyze")
		main_hud.set_visualization_mode(HeatmapRenderer.DisplayMode.FUEL_TYPE)
		main_hud.show_toast("MSG_LOAD_SUCCESS", [int(res["slot_count"])])
		main_hud.refresh_all()
	elif res["reason"] == "REACTOR_ACTIVE":
		main_hud.show_toast("MSG_LOAD_LOCKED", [])
	else:
		main_hud.show_toast("MSG_LOAD_NONE", [])


func _on_quick_pickup(fuel_type_id: StringName, count: int = 1) -> void:
	fuel_handling.pick_up_multiple_from_storage(fuel_type_id, count)


func _on_quick_return() -> void:
	fuel_handling.return_carried_to_storage()


func _on_quick_return_all() -> void:
	fuel_handling.return_all_carried_to_storage()


func _on_quick_unload_slot(coord: Vector2i) -> void:
	var res := fuel_handling.unload_from_core_to_hands(coord)
	if res["ok"]:
		main_hud.show_slot_inspector(coord)


func _on_locale_changed(_new_locale: String) -> void:
	world.refresh_locale()
	_persist_settings()


func _persist_settings() -> void:
	if player == null or player.active_avatar == null:
		return
	SaveManager.save_settings({
		"locale": GameManager.current_locale,
		"avatar_species": int(player.active_avatar.current_species),
		"uniform_palette": player.active_avatar.get_palette_index(),
		"game_mode": int(mission_manager.current_mode) if mission_manager != null else 0,
	})


func _restore_saved_settings() -> void:
	var cfg := SaveManager.load_settings()
	if cfg.is_empty():
		return
	if cfg.has("locale"):
		GameManager.set_locale(String(cfg["locale"]))
	if cfg.has("avatar_species") or cfg.has("uniform_palette"):
		player.apply_appearance(
			int(cfg.get("avatar_species", 0)),
			int(cfg.get("uniform_palette", 0))
		)
	if cfg.has("game_mode") and mission_manager != null:
		mission_manager.set_game_mode(clampi(int(cfg["game_mode"]), 0, 1) as MissionManager.GameMode)
	main_hud.refresh_all()
