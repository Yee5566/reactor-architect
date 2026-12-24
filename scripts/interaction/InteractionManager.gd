class_name InteractionManager
extends Node
## Detects proximity interactables and exact 3D core slot raycasts, routing player input to FuelHandling and UI.
## Supports E (pick 1x / Shift+E pick 5x / interact / enter core / unload), F (place / return 1x / Shift+F return all),
## Left-Click & Drag continuous fuel painting in Core View, Q (exit core loading), V (view mode), Tab, and Esc.

signal prompt_changed(prompt_text: String)
signal slot_selected(coord: Vector2i)
signal control_console_requested()
signal cancel_requested()

const RACK_BATCH_PICKUP_COUNT: int = 5

var player: PlayerController
var camera_controller: CameraController
var reactor_controller: ReactorController
var reactor_visual: NuScaleReactor3D
var fuel_handling: FuelHandling

var _nearby_interactables: Array[Node] = []
var _active_interactable: Node = null
var _hovered_slot: Vector2i = Vector2i(-1, -1)
var _target_slot: Vector2i = Vector2i(-1, -1)
var _last_prompt: String = ""
var _is_painting_fuel: bool = false
var _last_painted_slot: Vector2i = Vector2i(-1, -1)


func setup(
	p_player: PlayerController,
	p_camera: CameraController,
	p_reactor_ctrl: ReactorController,
	p_reactor_vis: NuScaleReactor3D,
	p_fuel_handling: FuelHandling
) -> void:
	player = p_player
	camera_controller = p_camera
	reactor_controller = p_reactor_ctrl
	reactor_visual = p_reactor_vis
	fuel_handling = p_fuel_handling

	if player != null and player.interaction_area != null:
		if not player.interaction_area.area_entered.is_connected(_on_area_entered):
			player.interaction_area.area_entered.connect(_on_area_entered)
		if not player.interaction_area.area_exited.is_connected(_on_area_exited):
			player.interaction_area.area_exited.connect(_on_area_exited)


func _process(_delta: float) -> void:
	if _is_painting_fuel and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_is_painting_fuel = false
		_last_painted_slot = Vector2i(-1, -1)

	_update_active_interactable()
	_update_core_slot_target()

	# Smooth click-and-drag batch painting across empty core slots while holding a stack of fuel assemblies
	if _is_painting_fuel and fuel_handling != null and fuel_handling.is_carrying() and reactor_controller != null:
		if _hovered_slot != Vector2i(-1, -1) and _hovered_slot != _last_painted_slot:
			if not reactor_controller.core_state.is_slot_occupied(_hovered_slot):
				var res := fuel_handling.place_carried_into_core(_hovered_slot)
				if res["ok"]:
					_last_painted_slot = _hovered_slot
					slot_selected.emit(_hovered_slot)
					if reactor_visual != null and reactor_visual.core_grid != null:
						reactor_visual.core_grid.set_selected_slot(_hovered_slot)
		if not fuel_handling.is_carrying():
			_is_painting_fuel = false
			_last_painted_slot = Vector2i(-1, -1)

	_update_prompt()


func _input(event: InputEvent) -> void:
	if event.is_action_released("select_primary"):
		_is_painting_fuel = false
		_last_painted_slot = Vector2i(-1, -1)

	# Intercept Tab before Godot GUI ui_focus_next consumes it when panels/buttons are visible
	if event is InputEventKey and not (event as InputEventKey).echo:
		if event.is_action_pressed("toggle_analysis"):
			toggle_core_analysis_view()
			get_viewport().set_input_as_handled()
			return


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cycle_view_mode"):
		if reactor_visual != null:
			reactor_visual.cycle_view_mode()
		return

	if event.is_action_pressed("exit_core_view"):
		if camera_controller != null and camera_controller.is_core_view:
			exit_core_analysis_view()
		return

	if event.is_action_pressed("cancel"):
		if camera_controller != null and camera_controller.is_core_view:
			exit_core_analysis_view()
		cancel_requested.emit()
		return

	if event.is_action_pressed("interact"):
		_handle_interact_action()
		return

	if event.is_action_pressed("place_fuel"):
		_handle_place_action()
		return

	if event.is_action_pressed("select_primary"):
		var click_pos := Vector2(-1.0, -1.0)
		if event is InputEventMouseButton:
			click_pos = (event as InputEventMouseButton).position
		_handle_primary_click(click_pos)
		return


func enter_core_analysis_view() -> void:
	if camera_controller == null:
		return
	camera_controller.set_core_view(true)
	if player != null:
		player.movement_locked = true
	if reactor_visual != null:
		reactor_visual.set_view_mode(NuScaleReactor3D.ViewMode.ANALYSIS)


func exit_core_analysis_view() -> void:
	if camera_controller == null:
		return
	_is_painting_fuel = false
	_last_painted_slot = Vector2i(-1, -1)
	camera_controller.set_core_view(false)
	if player != null:
		player.movement_locked = false


func toggle_core_analysis_view() -> void:
	if camera_controller == null:
		return
	if camera_controller.is_core_view:
		exit_core_analysis_view()
	else:
		enter_core_analysis_view()


func _handle_interact_action() -> void:
	if fuel_handling == null:
		return

	# Priority 1: Control Room console
	if _active_interactable is ControlConsole:
		control_console_requested.emit()
		return

	# Priority 2: Fuel Storage Rack (E picks 1x, Shift+E picks 5x, stacking up to MAX_CARRY_CAPACITY)
	if _active_interactable is FuelStorageRack:
		var rack := _active_interactable as FuelStorageRack
		var batch_n := RACK_BATCH_PICKUP_COUNT if Input.is_key_pressed(KEY_SHIFT) else 1
		fuel_handling.pick_up_multiple_from_storage(rack.fuel_type_id, batch_n)
		return

	# Priority 3: In Core View, E unloads an occupied targeted slot into hands (supports batch unloading)
	if camera_controller != null and camera_controller.is_core_view:
		if _target_slot != Vector2i(-1, -1) and reactor_controller.core_state.is_slot_occupied(_target_slot):
			fuel_handling.unload_from_core_to_hands(_target_slot)
			slot_selected.emit(_target_slot)
		return

	# Priority 4: Near the reactor outside Core View -> enter Core Loading View (exit via Q)
	if _active_interactable == reactor_visual:
		enter_core_analysis_view()
		return

	if _target_slot != Vector2i(-1, -1) and reactor_controller.core_state.is_slot_occupied(_target_slot):
		fuel_handling.unload_from_core_to_hands(_target_slot)
		slot_selected.emit(_target_slot)


func _handle_place_action() -> void:
	if fuel_handling == null or not fuel_handling.is_carrying():
		return

	if _active_interactable is FuelStorageRack:
		if Input.is_key_pressed(KEY_SHIFT):
			fuel_handling.return_all_carried_to_storage()
		else:
			fuel_handling.return_carried_to_storage()
		return

	if _target_slot != Vector2i(-1, -1):
		var res := fuel_handling.place_carried_into_core(_target_slot)
		if res["ok"]:
			slot_selected.emit(_target_slot)
		return

	if _active_interactable == reactor_visual and camera_controller != null and not camera_controller.is_core_view:
		enter_core_analysis_view()


func _handle_primary_click(click_pos: Vector2 = Vector2(-1.0, -1.0)) -> void:
	if reactor_controller == null:
		return
	var picked := _raycast_core_slot(click_pos) if click_pos.x >= 0.0 else _hovered_slot
	if picked == Vector2i(-1, -1):
		return
	_hovered_slot = picked
	_target_slot = picked
	slot_selected.emit(picked)
	if reactor_visual != null and reactor_visual.core_grid != null:
		reactor_visual.core_grid.set_selected_slot(picked)
		reactor_visual.core_grid.set_highlighted_slot(picked)

	if fuel_handling != null and fuel_handling.is_carrying():
		if not reactor_controller.core_state.is_slot_occupied(picked):
			var res := fuel_handling.place_carried_into_core(picked)
			if res["ok"] and fuel_handling.is_carrying():
				_is_painting_fuel = true
				_last_painted_slot = picked


func _update_active_interactable() -> void:
	var best: Node = null
	var best_dist := INF
	if player != null and (camera_controller == null or not camera_controller.is_core_view):
		var p_pos := player.global_position
		for item in _nearby_interactables:
			if not is_instance_valid(item) or not (item is Node3D):
				continue
			var d := (item as Node3D).global_position.distance_to(p_pos)
			if d < best_dist:
				best_dist = d
				best = item

	if best != _active_interactable:
		if is_instance_valid(_active_interactable) and _active_interactable.has_method("set_highlighted"):
			_active_interactable.call("set_highlighted", false)
		_active_interactable = best
		if is_instance_valid(_active_interactable) and _active_interactable.has_method("set_highlighted"):
			_active_interactable.call("set_highlighted", true)


func _update_core_slot_target() -> void:
	_hovered_slot = _raycast_core_slot()
	var resolved := _hovered_slot
	var in_core := camera_controller != null and camera_controller.is_core_view

	if not in_core and resolved == Vector2i(-1, -1) and _active_interactable == reactor_visual and reactor_visual != null and reactor_visual.core_grid != null and player != null:
		var prefer_empty := fuel_handling != null and fuel_handling.is_carrying()
		resolved = reactor_visual.core_grid.find_nearest_slot_to_world_pos(
			player.global_position,
			4.6,
			prefer_empty,
			reactor_controller.core_state if reactor_controller != null else null
		)

	_target_slot = resolved
	if reactor_visual != null and reactor_visual.core_grid != null:
		reactor_visual.core_grid.set_highlighted_slot(_target_slot)


func _raycast_core_slot(override_mouse_pos: Vector2 = Vector2(-1.0, -1.0)) -> Vector2i:
	if camera_controller == null or reactor_visual == null or reactor_visual.core_grid == null:
		return Vector2i(-1, -1)
	if reactor_visual.current_view_mode == NuScaleReactor3D.ViewMode.NORMAL:
		return Vector2i(-1, -1)
	var cam := camera_controller.get_camera()
	if cam == null:
		return Vector2i(-1, -1)
	var viewport := cam.get_viewport()
	if viewport == null:
		return Vector2i(-1, -1)
	if viewport.gui_get_hovered_control() != null:
		return Vector2i(-1, -1)

	var mouse_pos := override_mouse_pos if override_mouse_pos.x >= 0.0 else viewport.get_mouse_position()
	var ray_origin := cam.project_ray_origin(mouse_pos)
	var ray_dir := cam.project_ray_normal(mouse_pos)
	var carrying := fuel_handling != null and fuel_handling.is_carrying()

	if carrying:
		var plane_hit := reactor_visual.core_grid.pick_slot_from_ray(ray_origin, ray_dir)
		if plane_hit != Vector2i(-1, -1):
			return plane_hit

	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 50.0)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = 8 # Layer 4: Core Grid slots (thin when empty, tall only when occupied)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit.get("collider", null)
		if collider != null and collider.has_meta("slot_coord"):
			return collider.get_meta("slot_coord") as Vector2i

	return reactor_visual.core_grid.pick_slot_from_ray(ray_origin, ray_dir)


func _update_prompt() -> void:
	var prompt := ""
	var in_core := camera_controller != null and camera_controller.is_core_view

	if _active_interactable is ControlConsole:
		prompt = tr("PROMPT_OPEN_CONSOLE")
	elif _active_interactable is FuelStorageRack and reactor_controller != null:
		var rack := _active_interactable as FuelStorageRack
		var fdef := reactor_controller.fuel_inventory.get_fuel_definition(rack.fuel_type_id)
		var fname := tr(fdef.display_name_key) if fdef != null else String(rack.fuel_type_id)
		prompt = tr("PROMPT_PICKUP_FUEL") % [fname]
		if fuel_handling != null and fuel_handling.is_carrying():
			var cdef := fuel_handling.get_carried_definition()
			var cname := tr(cdef.display_name_key) if cdef != null else ""
			prompt += "  ||  " + (tr("PROMPT_RETURN_FUEL") % [cname, fuel_handling.get_carried_count()])
	elif _target_slot != Vector2i(-1, -1) and reactor_controller != null and reactor_controller.core_state.topology != null:
		var slot_label := reactor_controller.core_state.topology.get_slot_label(_target_slot)
		var existing := reactor_controller.core_state.get_assembly_at(_target_slot)
		if fuel_handling != null and fuel_handling.is_carrying():
			if existing != null:
				prompt = tr("PROMPT_SLOT_OCCUPIED") % [slot_label]
			else:
				var cdef := fuel_handling.get_carried_definition()
				var cname := tr(cdef.display_name_key) if cdef != null else ""
				prompt = tr("PROMPT_PLACE_SLOT") % [cname, slot_label, fuel_handling.get_carried_count()]
		elif existing != null:
			var edef := reactor_controller.fuel_inventory.get_fuel_definition(existing.fuel_type_id)
			var ename := tr(edef.display_name_key) if edef != null else String(existing.fuel_type_id)
			prompt = tr("PROMPT_UNLOAD_SLOT") % [slot_label, ename]
		elif in_core:
			prompt = tr("PROMPT_CORE_VIEW_EXIT")
		else:
			prompt = "[E] 進入爐心擺放視角" if GameManager.current_locale == "zh_TW" else "[E] Enter Core Loading View"
	elif in_core:
		prompt = tr("PROMPT_CORE_VIEW_EXIT")
	elif _active_interactable == reactor_visual:
		prompt = "[E] 進入爐心擺放視角（進入後按 [Q] 退出）" if GameManager.current_locale == "zh_TW" else "[E] Enter Core Loading View (Press [Q] to exit)"

	if in_core and not prompt.is_empty() and not prompt.contains("[Q]"):
		var suffix := " | [Q] 退出爐心" if GameManager.current_locale == "zh_TW" else " | [Q] Exit Core"
		prompt += suffix

	if prompt != _last_prompt:
		_last_prompt = prompt
		prompt_changed.emit(prompt)


func _on_area_entered(area: Area3D) -> void:
	if area.has_meta("interactable_owner"):
		var owner_node := area.get_meta("interactable_owner") as Node
		if owner_node != null and owner_node not in _nearby_interactables:
			_nearby_interactables.append(owner_node)


func _on_area_exited(area: Area3D) -> void:
	if area.has_meta("interactable_owner"):
		var owner_node := area.get_meta("interactable_owner") as Node
		_nearby_interactables.erase(owner_node)
