class_name MainHUD
extends CanvasLayer
## Polished four-corner HUD with zero-churn pooled Unlimited Fuel Inventory cards (supporting batch +1/+5/+10/Fill pickup),
## coalesced deferred UI refreshes, shared button StyleBoxes, Scientific Core Analysis, Slot Inspector, and ControlPanel.

signal analyze_pressed()
signal core_view_pressed()
signal view_mode_pressed()
signal clear_core_pressed()
signal outfit_color_pressed()
signal avatar_species_pressed()
signal save_layout_pressed()
signal load_layout_pressed()
signal mode_toggle_pressed()
signal skip_tutorial_step_pressed()
signal startup_pressed()
signal scram_pressed()
signal cooldown_done_pressed()
signal rod_insertion_changed(new_val: float)
signal cooling_changed(new_val: float)
signal cooling_drop_test_pressed()
signal rod_perturb_test_pressed()
signal visualization_changed(mode: HeatmapRenderer.DisplayMode, scale: HeatmapRenderer.ColorScale, fixed_scale: bool)
signal quick_pickup_requested(fuel_type_id: StringName, count: int)
signal quick_return_requested()
signal quick_return_all_requested()
signal quick_unload_slot_requested(coord: Vector2i)

const DARK_INK := Color(0.04, 0.07, 0.14, 1.0)
const DARK_SUB_INK := Color(0.15, 0.21, 0.30, 1.0)
const LIGHT_PLATE_BG := Color(0.94, 0.96, 0.99, 0.98)

var reactor_controller: ReactorController
var fuel_handling: FuelHandling
var reactor_visual: NuScaleReactor3D
var mission_manager: MissionManager

var _inspected_coord: Vector2i = Vector2i(-1, -1)
var _toast_timer: float = 0.0
var _vis_mode: HeatmapRenderer.DisplayMode = HeatmapRenderer.DisplayMode.FUEL_TYPE
var _color_scale: HeatmapRenderer.ColorScale = HeatmapRenderer.ColorScale.VIRIDIS
var _fixed_scale: bool = false
var _last_displayed_sec: int = -1
var _last_displayed_fps: int = -1
var _refresh_queued: bool = false
var _legend_rects: Array[ColorRect] = []
var _inventory_rows: Dictionary = {} ## StringName -> Dictionary {title, badge, desc, btn_1, btn_5, btn_10, btn_fill}
var _btn_style_normal: StyleBoxFlat
var _btn_style_hover: StyleBoxFlat
var _btn_style_pressed: StyleBoxFlat
var _btn_style_disabled: StyleBoxFlat

# Top-Left
var _lbl_reactor_name: Label
var _lbl_time: Label
var _lbl_goal: Label
var _lbl_tip: Label
var _lbl_disclaimer: Label
var _btn_mode_toggle: Button
var _btn_skip_tut: Button

# Top-Right
var _lbl_state: Label
var _lbl_view_mode: Label
var _lbl_loaded: Label
var _lbl_analysis: Label
var _lbl_metrics: Label
var _lbl_fps: Label

# Bottom-Left
var _carry_panel: PanelContainer
var _carry_style: StyleBoxFlat
var _carry_swatch: ColorRect
var _lbl_carry_title: Label
var _lbl_carry_detail: Label
var _btn_carry_return_all: Button
var _prompt_panel: PanelContainer
var _lbl_prompt: Label
var _lbl_controls_hint: Label

# Bottom-Right buttons
var _btn_analyze: Button
var _btn_core_view: Button
var _btn_view_mode: Button
var _btn_inventory: Button
var _btn_control: Button
var _btn_avatar: Button
var _btn_outfit: Button
var _btn_save: Button
var _btn_load: Button
var _btn_lang: Button

# Modals / Inspectors
var _inventory_panel: PanelContainer
var _inventory_list_vbox: VBoxContainer
var _lbl_inventory_title: Label
var _btn_inv_return_all: Button
var _btn_clear_core: Button

var _analysis_panel: PanelContainer
var _lbl_analysis_title: Label
var _lbl_analysis_summary: Label
var _lbl_legend_caption: Label
var _legend_bar: HBoxContainer
var _btn_vis_fuel: Button
var _btn_vis_flux: Button
var _btn_vis_power: Button
var _btn_vis_temp: Button
var _btn_vis_bars: Button
var _btn_scale_palette: Button
var _btn_scale_range: Button

var _control_panel: ControlPanel

var _slot_panel: PanelContainer
var _lbl_slot_title: Label
var _slot_fuel_card: PanelContainer
var _slot_fuel_style: StyleBoxFlat
var _lbl_slot_fuel_name: Label
var _lbl_slot_body: Label
var _btn_slot_unload: Button

var _toast_panel: PanelContainer
var _lbl_toast: Label


func _ready() -> void:
	_init_shared_button_styles()
	_build_hud_layout()
	GameManager.locale_changed.connect(_on_locale_changed)


func bind_systems(
	p_reactor: ReactorController,
	p_handling: FuelHandling,
	p_visual: NuScaleReactor3D,
	p_missions: MissionManager = null
) -> void:
	reactor_controller = p_reactor
	fuel_handling = p_handling
	reactor_visual = p_visual
	mission_manager = p_missions
	if _control_panel != null:
		_control_panel.bind_controller(p_reactor)
	_rebuild_inventory_pool()
	refresh_all()


func request_refresh() -> void:
	## Coalesces multiple rapid signals within the same frame (e.g. Clear Core / Batch Load) into one UI pass.
	if _refresh_queued:
		return
	_refresh_queued = true
	call_deferred("_flush_refresh")


func _flush_refresh() -> void:
	_refresh_queued = false
	refresh_all()


func refresh_telemetry() -> void:
	_refresh_reactor_status()
	if _control_panel != null and _control_panel.visible:
		_control_panel.refresh()
	if _slot_panel != null and _slot_panel.visible:
		_refresh_slot_inspector()


func _process(delta: float) -> void:
	var cur_sec := int(GameManager.elapsed_game_seconds)
	if _lbl_time != null and cur_sec != _last_displayed_sec:
		_last_displayed_sec = cur_sec
		_lbl_time.text = "%s: %s" % [tr("HUD_TIME"), GameManager.format_sim_time()]
	var cur_fps := PerformanceMonitor.get_current_fps()
	if _lbl_fps != null and cur_fps != _last_displayed_fps:
		_last_displayed_fps = cur_fps
		_lbl_fps.text = "FPS: %d" % cur_fps
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false


func set_prompt_text(text: String) -> void:
	if _lbl_prompt == null or _prompt_panel == null:
		return
	_lbl_prompt.text = text
	_prompt_panel.visible = not text.is_empty()


func show_toast(message_key: String, args: Array = []) -> void:
	var msg := tr(message_key)
	if not args.is_empty():
		msg = msg % args
	_lbl_toast.text = msg
	_toast_panel.visible = true
	_toast_timer = 4.6


func show_slot_inspector(coord: Vector2i) -> void:
	_inspected_coord = coord
	_refresh_slot_inspector()


func open_analysis_panel() -> void:
	_analysis_panel.visible = true
	_control_panel.visible = false
	_refresh_analysis_panel()


func open_control_panel() -> void:
	_control_panel.visible = true
	_inventory_panel.visible = false
	_analysis_panel.visible = false
	_refresh_control_panel()


func close_all_modals() -> void:
	_inventory_panel.visible = false
	_control_panel.visible = false
	_analysis_panel.visible = false
	_slot_panel.visible = false
	_inspected_coord = Vector2i(-1, -1)


func get_visualization_settings() -> Dictionary:
	return {
		"mode": _vis_mode,
		"scale": _color_scale,
		"fixed": _fixed_scale,
	}


func set_visualization_mode(mode: HeatmapRenderer.DisplayMode) -> void:
	_vis_mode = mode
	if _analysis_panel != null and _analysis_panel.visible:
		_refresh_analysis_panel()
	visualization_changed.emit(_vis_mode, _color_scale, _fixed_scale)


func refresh_all() -> void:
	_refresh_static_texts()
	_refresh_reactor_status()
	_refresh_carried_display()
	if _inventory_panel != null and _inventory_panel.visible:
		_refresh_inventory_list()
	if _analysis_panel != null and _analysis_panel.visible:
		_refresh_analysis_panel()
	if _inspected_coord != Vector2i(-1, -1):
		_refresh_slot_inspector()
	if _control_panel != null and _control_panel.visible:
		_refresh_control_panel()


func _on_locale_changed(_new_locale: String) -> void:
	_last_displayed_sec = -1
	refresh_all()


func _refresh_static_texts() -> void:
	var zh := GameManager.current_locale == "zh_TW"
	if reactor_controller != null and reactor_controller.reactor_definition != null:
		_lbl_reactor_name.text = tr(reactor_controller.reactor_definition.display_name_key)
	else:
		_lbl_reactor_name.text = tr("APP_TITLE")
	if mission_manager != null:
		_lbl_goal.text = mission_manager.get_active_goal_text()
		_lbl_tip.text = mission_manager.get_active_concept_tip()
		_btn_mode_toggle.text = tr("BTN_MODE_TUTORIAL") if mission_manager.current_mode == MissionManager.GameMode.TUTORIAL else tr("BTN_MODE_SANDBOX")
		_btn_skip_tut.visible = mission_manager.current_mode == MissionManager.GameMode.TUTORIAL and mission_manager.current_step < MissionManager.TOTAL_TUTORIAL_STEPS
		_btn_skip_tut.text = tr("BTN_NEXT_TUT")
	else:
		_lbl_goal.text = tr("HUD_GOAL_STAGE1")
		_lbl_tip.text = ""
		_btn_mode_toggle.text = tr("BTN_MODE_SANDBOX")
		_btn_skip_tut.visible = false

	_lbl_disclaimer.text = tr("APP_DISCLAIMER")
	_lbl_controls_hint.text = tr("HUD_CONTROLS_HINT")
	_btn_analyze.text = tr("BTN_ANALYZE")
	_btn_core_view.text = tr("BTN_CORE_VIEW")
	_btn_view_mode.text = tr("BTN_VIEW_MODE")
	_btn_inventory.text = tr("BTN_INVENTORY")
	_btn_control.text = tr("BTN_CONTROL_PANEL")
	_btn_avatar.text = tr("BTN_AVATAR")
	_btn_outfit.text = "換衣色" if zh else "Outfit"
	_btn_save.text = tr("BTN_SAVE")
	_btn_load.text = tr("BTN_LOAD")
	_btn_lang.text = tr("BTN_LANG")
	_lbl_inventory_title.text = tr("PANEL_INVENTORY_TITLE")
	_btn_inv_return_all.text = "全部歸還手中燃料" if zh else "Return All in Hand"
	_btn_carry_return_all.text = "全部歸還" if zh else "Return All"
	_btn_clear_core.text = tr("BTN_CLEAR_CORE")
	_lbl_analysis_title.text = tr("PANEL_ANALYSIS_TITLE")
	_lbl_slot_title.text = tr("PANEL_SLOT_INFO")
	_btn_vis_fuel.text = tr("VIS_MODE_FUEL")
	_btn_vis_flux.text = tr("VIS_MODE_FLUX")
	_btn_vis_power.text = tr("VIS_MODE_POWER")
	_btn_vis_temp.text = tr("VIS_MODE_TEMP")
	_btn_vis_bars.text = tr("VIS_MODE_BARS")


func _refresh_reactor_status() -> void:
	if reactor_controller == null:
		return
	var state_text := tr(reactor_controller.state_machine.get_state_translation_key())
	_lbl_state.text = "%s: %s" % [tr("HUD_STATE"), state_text]
	if reactor_controller.state_machine.current_state == ReactorStateMachine.State.WARNING:
		_lbl_state.modulate = Color(1.0, 0.34, 0.24)
	elif reactor_controller.state_machine.current_state == ReactorStateMachine.State.COOLDOWN:
		_lbl_state.modulate = Color(1.0, 0.72, 0.26)
	elif reactor_controller.is_operating():
		_lbl_state.modulate = Color(0.32, 0.96, 1.0)
	else:
		_lbl_state.modulate = Color(0.45, 0.95, 0.65)

	var loaded := reactor_controller.core_state.get_loaded_count()
	var total := reactor_controller.core_state.get_valid_slot_count()
	var water_slots := total - loaded
	var water_tag := "水慢化 %d" % water_slots if GameManager.current_locale == "zh_TW" else "Water %d" % water_slots
	_lbl_loaded.text = "%s: %d / %d (%s | Rev #%d)" % [
		tr("HUD_CORE_FILLED"),
		loaded,
		total,
		water_tag,
		reactor_controller.core_state.configuration_revision,
	]

	if reactor_visual != null:
		_lbl_view_mode.text = "%s: %s" % [tr("BTN_VIEW_MODE"), tr(reactor_visual.get_view_mode_translation_key())]

	var res := reactor_controller.last_simulation_result
	var k_str := "--"
	var ppf_str := "--"
	var analysis_status_str := tr("HUD_ANALYSIS_PENDING")

	if reactor_controller.is_analysis_stale and res != null:
		analysis_status_str = tr("HUD_ANALYSIS_STALE")
	elif res != null:
		if res.is_valid():
			analysis_status_str = "%s (%s)" % [tr("HUD_ANALYSIS_DONE"), tr(reactor_controller.get_criticality_translation_key())]
			k_str = "%.3f" % res.educational_k_eff
			ppf_str = "%.2f" % res.assembly_ppf if not is_nan(res.assembly_ppf) else "N/A"
		elif res.status == SimulationResult.Status.ZERO_FISSILE:
			analysis_status_str = tr("HUD_ANALYSIS_ZERO")
			k_str = "0.000"
			ppf_str = "N/A"
		else:
			analysis_status_str = tr("HUD_ANALYSIS_FAILED")

	_lbl_analysis.text = "%s: %s" % [tr("HUD_ANALYSIS"), analysis_status_str]
	_lbl_metrics.text = "%s: %s  |  %s: %s  |  %s: %.0f%%  |  Tf: %.2f" % [
		tr("HUD_KEFF"),
		k_str,
		tr("HUD_PPF"),
		ppf_str,
		tr("HUD_POWER"),
		reactor_controller.current_relative_power_percent,
		reactor_controller.thermal.fuel_temp_index,
	]


func _refresh_carried_display() -> void:
	var bold_font := GameManager.get_bold_font()
	_lbl_carry_title.add_theme_font_override("font", bold_font)
	var zh := GameManager.current_locale == "zh_TW"
	if fuel_handling == null or not fuel_handling.is_carrying():
		_carry_swatch.color = Color(0.32, 0.40, 0.50, 1.0)
		if _carry_style != null:
			_carry_style.border_color = Color(0.38, 0.48, 0.60, 0.90)
		_lbl_carry_title.text = "%s: %s" % [tr("HUD_CARRYING"), tr("HUD_CARRYING_NONE")]
		_lbl_carry_detail.text = ""
		_lbl_carry_detail.visible = false
		_btn_carry_return_all.visible = false
		return

	var rec := fuel_handling.carried_record
	var fdef := fuel_handling.get_carried_definition()
	var total_n := fuel_handling.get_carried_count()
	var top_type_n := fuel_handling.get_carried_count_for_type(rec.fuel_type_id)
	var fcol := fdef.display_color if fdef != null else Color(0.24, 0.58, 0.86)
	var fname := tr(fdef.display_name_key) if fdef != null else String(rec.fuel_type_id)
	_carry_swatch.color = fcol
	if _carry_style != null:
		_carry_style.border_color = fcol

	if total_n == 1:
		_lbl_carry_title.text = "%s: %s" % [tr("HUD_CARRYING"), fname]
		_lbl_carry_detail.text = "Assembly ID: %s" % rec.assembly_id
	else:
		if zh:
			_lbl_carry_title.text = "%s: %s ×%d（共 %d / %d 束）" % [
				tr("HUD_CARRYING"),
				fname,
				top_type_n,
				total_n,
				FuelHandling.MAX_CARRY_CAPACITY,
			]
		else:
			_lbl_carry_title.text = "%s: %s x%d (Total %d / %d)" % [
				tr("HUD_CARRYING"),
				fname,
				top_type_n,
				total_n,
				FuelHandling.MAX_CARRY_CAPACITY,
			]
		var summary := fuel_handling.get_carried_summary()
		if summary.size() > 1 and reactor_controller != null:
			var parts: PackedStringArray = PackedStringArray()
			for ftype in summary.keys():
				var sdef := reactor_controller.fuel_inventory.get_fuel_definition(ftype as StringName)
				var sname := tr(sdef.display_name_key) if sdef != null else String(ftype)
				parts.append("%s ×%d" % [sname, int(summary[ftype])])
			_lbl_carry_detail.text = ("手中明細：" if zh else "In Hand: ") + "、".join(parts)
		else:
			_lbl_carry_detail.text = ("下一束放置 ID: %s（在爐心按住左鍵拖曳可連續擺放）" if zh else "Next ID: %s (Hold LMB & drag in Core View to paint)") % rec.assembly_id

	_lbl_carry_detail.visible = true
	_btn_carry_return_all.visible = true


func _rebuild_inventory_pool() -> void:
	## Allocates persistent Fuel Inventory cards once per reactor load (zero per-click UI node churn).
	if reactor_controller == null or _inventory_list_vbox == null:
		return
	for c in _inventory_list_vbox.get_children():
		c.queue_free()
	_inventory_rows.clear()

	var bold_font := GameManager.get_bold_font()
	for fdef in reactor_controller.fuel_inventory.get_fuel_definitions():
		var ftype := fdef.fuel_type_id
		var item_card := PanelContainer.new()
		var card_style := StyleBoxFlat.new()
		card_style.bg_color = LIGHT_PLATE_BG
		card_style.corner_radius_top_left = 8
		card_style.corner_radius_top_right = 8
		card_style.corner_radius_bottom_left = 8
		card_style.corner_radius_bottom_right = 8
		card_style.border_width_left = 10
		card_style.border_width_top = 1
		card_style.border_width_right = 1
		card_style.border_width_bottom = 1
		card_style.border_color = fdef.display_color
		card_style.content_margin_left = 12
		card_style.content_margin_right = 10
		card_style.content_margin_top = 8
		card_style.content_margin_bottom = 8
		item_card.add_theme_stylebox_override("panel", card_style)
		_inventory_list_vbox.add_child(item_card)

		var card_vbox := VBoxContainer.new()
		card_vbox.add_theme_constant_override("separation", 5)
		item_card.add_child(card_vbox)

		var title_row := HBoxContainer.new()
		title_row.add_theme_constant_override("separation", 8)
		card_vbox.add_child(title_row)

		var title := Label.new()
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.add_theme_font_override("font", bold_font)
		title.add_theme_font_size_override("font_size", 15)
		title.add_theme_color_override("font_color", DARK_INK)
		title_row.add_child(title)

		var badge := Label.new()
		badge.add_theme_font_override("font", bold_font)
		badge.add_theme_font_size_override("font_size", 11)
		badge.add_theme_color_override("font_color", Color(0.08, 0.34, 0.22, 1.0))
		title_row.add_child(badge)

		var desc := Label.new()
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", DARK_SUB_INK)
		card_vbox.add_child(desc)

		# Batch multi-pickup button strip (+1 / +5 / +10 / Fill 37)
		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 6)
		card_vbox.add_child(btn_row)

		var btn_1 := _make_button(func() -> void: quick_pickup_requested.emit(ftype, 1), true)
		var btn_5 := _make_button(func() -> void: quick_pickup_requested.emit(ftype, 5), true)
		var btn_10 := _make_button(func() -> void: quick_pickup_requested.emit(ftype, 10), true)
		var btn_fill := _make_button(func() -> void: quick_pickup_requested.emit(ftype, FuelHandling.MAX_CARRY_CAPACITY), true)
		for b: Button in [btn_1, btn_5, btn_10, btn_fill]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, 30)
			btn_row.add_child(b)

		_inventory_rows[ftype] = {
			"def": fdef,
			"title": title,
			"badge": badge,
			"desc": desc,
			"btn_1": btn_1,
			"btn_5": btn_5,
			"btn_10": btn_10,
			"btn_fill": btn_fill,
		}


func _refresh_inventory_list() -> void:
	if reactor_controller == null or _inventory_list_vbox == null:
		return
	if _inventory_rows.is_empty():
		_rebuild_inventory_pool()

	var locked := not reactor_controller.can_modify_core()
	var carried_total := fuel_handling.get_carried_count() if fuel_handling != null else 0
	var space_left := fuel_handling.get_remaining_capacity() if fuel_handling != null else FuelHandling.MAX_CARRY_CAPACITY
	var zh := GameManager.current_locale == "zh_TW"
	var unlim_tag := "無限供應" if zh else "Unlimited"

	_btn_clear_core.disabled = locked
	_btn_inv_return_all.disabled = carried_total == 0
	_btn_inv_return_all.text = ("全部歸還手中燃料 (%d)" % carried_total) if zh else ("Return All (%d)" % carried_total)

	for ftype in _inventory_rows.keys():
		var row: Dictionary = _inventory_rows[ftype]
		var fdef := row["def"] as FuelDefinition
		var in_hand := fuel_handling.get_carried_count_for_type(ftype as StringName) if fuel_handling != null else 0
		(row["title"] as Label).text = tr(fdef.display_name_key)
		if in_hand > 0:
			(row["badge"] as Label).text = ("[%s | 手中 %d]" % [unlim_tag, in_hand]) if zh else ("[%s | Hand %d]" % [unlim_tag, in_hand])
		else:
			(row["badge"] as Label).text = "[%s]" % unlim_tag
		(row["desc"] as Label).text = tr(fdef.description_key)

		var b1 := row["btn_1"] as Button
		var b5 := row["btn_5"] as Button
		var b10 := row["btn_10"] as Button
		var bfill := row["btn_fill"] as Button
		b1.text = "拿 1 束" if zh else "+1"
		b5.text = "拿 5 束" if zh else "+5"
		b10.text = "拿 10 束" if zh else "+10"
		bfill.text = ("拿滿 (%d)" % FuelHandling.MAX_CARRY_CAPACITY) if zh else ("Fill (%d)" % FuelHandling.MAX_CARRY_CAPACITY)
		var can_take := not locked and space_left > 0
		b1.disabled = not can_take
		b5.disabled = not can_take
		b10.disabled = not can_take
		bfill.disabled = not can_take


func _refresh_analysis_panel() -> void:
	if reactor_controller == null or _lbl_analysis_summary == null:
		return

	_update_vis_button_highlights()
	_btn_scale_palette.text = ("色階：Viridis" if _color_scale == HeatmapRenderer.ColorScale.VIRIDIS else "色階：藍紅") if GameManager.current_locale == "zh_TW" else ("Scale: Viridis" if _color_scale == HeatmapRenderer.ColorScale.VIRIDIS else "Scale: Blue-Red")
	_btn_scale_range.text = ("範圍：固定 (0~2)" if _fixed_scale else "範圍：自動縮放") if GameManager.current_locale == "zh_TW" else ("Range: Fixed (0-2)" if _fixed_scale else "Range: Auto")
	_rebuild_legend_bar()

	var res := reactor_controller.last_simulation_result
	if res == null:
		_lbl_analysis_summary.text = "尚未執行爐心分析，請點擊下方「爐心分析」。\n未裝載之空格位將自動以水慢化劑（Water Moderator）計算。" if GameManager.current_locale == "zh_TW" else "Not analyzed yet. Click Analyze.\nUnloaded slots automatically act as Water Moderator."
		return

	if res.status == SimulationResult.Status.ZERO_FISSILE:
		_lbl_analysis_summary.text = "爐心內無分裂燃料（全為水慢化劑或非燃料 DUMMY）\nk-eff = 0.000 | PPF = N/A" if GameManager.current_locale == "zh_TW" else "No fissile fuel in core (Water Moderator / DUMMY only)\nk-eff = 0.000 | PPF = N/A"
		return

	if not res.is_valid():
		_lbl_analysis_summary.text = "求解未收斂或輸入無效（狀態：%d）" % res.status
		return

	var crit := tr(reactor_controller.get_criticality_translation_key())
	var rho := PowerDistribution.compute_educational_reactivity(res.educational_k_eff)
	var water_n := int(res.solver_diagnostics.get("water_moderator_slots", 0))
	var fuel_n := int(res.solver_diagnostics.get("fissile_slots", 0))
	var iters := int(res.solver_diagnostics.get("iterations", 0))

	var cmp_str := ""
	var prev := reactor_controller.previous_simulation_result
	if prev != null and prev.is_valid() and prev.configuration_revision != res.configuration_revision:
		var dk := res.educational_k_eff - prev.educational_k_eff
		var dppf := res.assembly_ppf - prev.assembly_ppf
		cmp_str = "\n與前次比較 (Rev #%d -> #%d): Δk = %+.3f | ΔPPF = %+.2f" % [prev.configuration_revision, res.configuration_revision, dk, dppf]

	var eval_info := MissionManager.evaluate_core_design(res)
	var score_str := "%d / 100 [%s]" % [int(eval_info["score"]), String(eval_info["grade"])]

	if GameManager.current_locale == "zh_TW":
		_lbl_analysis_summary.text = (
			"模擬 k-effective：%.3f（%s）\n"
			+ "教學反應度 ρ = (k-1)/k：%+.4f\n"
			+ "Assembly-level PPF：%.2f  |  設計評分：%s\n"
			+ "分裂燃料：%d 束 | 水慢化劑空格：%d 格\n"
			+ "配置版本：#%d | 迭代：%d 步 | 耗時：%.2f ms%s"
		) % [res.educational_k_eff, crit, rho, res.assembly_ppf, score_str, fuel_n, water_n, res.configuration_revision, iters, res.calculation_time_ms, cmp_str]
	else:
		_lbl_analysis_summary.text = (
			"Simulated k-eff: %.3f (%s)\n"
			+ "Educational Reactivity rho: %+.4f\n"
			+ "Assembly PPF: %.2f  |  Design Grade: %s\n"
			+ "Fissile Fuel: %d | Water Moderator Slots: %d\n"
			+ "Rev #%d | Iters: %d | Time: %.2f ms%s"
		) % [res.educational_k_eff, crit, rho, res.assembly_ppf, score_str, fuel_n, water_n, res.configuration_revision, iters, res.calculation_time_ms, cmp_str]


func _update_vis_button_highlights() -> void:
	var pairs: Array[Dictionary] = [
		{"btn": _btn_vis_fuel, "mode": HeatmapRenderer.DisplayMode.FUEL_TYPE},
		{"btn": _btn_vis_flux, "mode": HeatmapRenderer.DisplayMode.RELATIVE_FLUX},
		{"btn": _btn_vis_power, "mode": HeatmapRenderer.DisplayMode.RELATIVE_POWER},
		{"btn": _btn_vis_temp, "mode": HeatmapRenderer.DisplayMode.TEMPERATURE},
		{"btn": _btn_vis_bars, "mode": HeatmapRenderer.DisplayMode.POWER_BARS_3D},
	]
	for p in pairs:
		var b := p["btn"] as Button
		if b != null:
			var active: bool = int(p["mode"]) == int(_vis_mode)
			b.modulate = Color(0.62, 0.98, 1.0) if active else Color(0.90, 0.94, 0.98)


func _rebuild_legend_bar() -> void:
	if _legend_bar == null:
		return
	var steps := 16
	if _legend_rects.size() != steps:
		for c in _legend_bar.get_children():
			c.queue_free()
		_legend_rects.clear()
		for _i in range(steps):
			var rect := ColorRect.new()
			rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rect.custom_minimum_size = Vector2(0, 14)
			_legend_bar.add_child(rect)
			_legend_rects.append(rect)
	for i in range(steps):
		_legend_rects[i].color = HeatmapRenderer.sample_color(float(i) / float(steps - 1), _color_scale)
	var max_label := "2.00" if _fixed_scale else "Max"
	_lbl_legend_caption.text = "0.00  <---------------------->  %s" % max_label


func _refresh_slot_inspector() -> void:
	if _inspected_coord == Vector2i(-1, -1) or reactor_controller == null or reactor_controller.core_state.topology == null:
		_slot_panel.visible = false
		return
	var label := reactor_controller.core_state.topology.get_slot_label(_inspected_coord)
	var rec := reactor_controller.core_state.get_assembly_at(_inspected_coord)
	var res := reactor_controller.last_simulation_result
	var flux_str := "--"
	var pwr_str := "--"
	if res != null and res.is_valid():
		flux_str = "%.3f" % float(res.relative_flux.get(_inspected_coord, 0.0))
		pwr_str = "%.3f" % float(res.relative_power.get(_inspected_coord, 0.0))

	var temp_proxy := reactor_controller.thermal.get_slot_temperature_proxy(
		float(res.relative_power.get(_inspected_coord, 0.0)) if (res != null and res.is_valid()) else 0.0
	)
	_slot_panel.visible = true
	_lbl_slot_fuel_name.add_theme_font_override("font", GameManager.get_bold_font())
	var zh := GameManager.current_locale == "zh_TW"
	if rec == null:
		_slot_fuel_style.border_color = Color(0.18, 0.56, 0.78, 1.0)
		_lbl_slot_fuel_name.text = tr("WATER_MODERATOR_LABEL")
		if zh:
			_lbl_slot_body.text = "格位座標：%s\n相對通量：%s | 相對功率：%s\n溫度指標：%.2f" % [
				label,
				flux_str,
				pwr_str,
				temp_proxy,
			]
		else:
			_lbl_slot_body.text = "Slot: %s\nRel. Flux: %s | Power: %s\nTemp Index: %.2f" % [
				label,
				flux_str,
				pwr_str,
				temp_proxy,
			]
		_btn_slot_unload.visible = false
	else:
		var fdef := reactor_controller.fuel_inventory.get_fuel_definition(rec.fuel_type_id)
		var fname := tr(fdef.display_name_key) if fdef != null else String(rec.fuel_type_id)
		var enrich := fdef.educational_enrichment_pct if fdef != null else 0.0
		_slot_fuel_style.border_color = fdef.display_color if fdef != null else Color(0.3, 0.6, 0.9)
		_lbl_slot_fuel_name.text = fname
		if zh:
			_lbl_slot_body.text = "格位座標：%s（編號 %s）\n模擬濃縮度：%.1f%%\n通量：%s | 功率：%s | 溫度：%.2f" % [
				label,
				rec.assembly_id,
				enrich,
				flux_str,
				pwr_str,
				temp_proxy,
			]
		else:
			_lbl_slot_body.text = "Slot: %s (%s)\nEnrichment: %.1f%%\nFlux: %s | Power: %s | Temp: %.2f" % [
				label,
				rec.assembly_id,
				enrich,
				flux_str,
				pwr_str,
				temp_proxy,
			]
		_btn_slot_unload.visible = true
		_btn_slot_unload.text = "卸載至手中" if zh else "Unload to Hands"
		var no_space := fuel_handling != null and fuel_handling.get_remaining_capacity() <= 0
		_btn_slot_unload.disabled = no_space or not reactor_controller.can_modify_core()


func _refresh_control_panel() -> void:
	if _control_panel != null:
		_control_panel.refresh()


func _init_shared_button_styles() -> void:
	_btn_style_normal = StyleBoxFlat.new()
	_btn_style_normal.bg_color = Color(0.14, 0.22, 0.33, 0.96)
	_btn_style_normal.corner_radius_top_left = 6
	_btn_style_normal.corner_radius_top_right = 6
	_btn_style_normal.corner_radius_bottom_left = 6
	_btn_style_normal.corner_radius_bottom_right = 6
	_btn_style_normal.border_width_left = 1
	_btn_style_normal.border_width_right = 1
	_btn_style_normal.border_width_top = 1
	_btn_style_normal.border_width_bottom = 2
	_btn_style_normal.border_color = Color(0.30, 0.52, 0.72, 0.75)
	_btn_style_normal.content_margin_left = 8
	_btn_style_normal.content_margin_right = 8
	_btn_style_normal.content_margin_top = 5
	_btn_style_normal.content_margin_bottom = 5

	_btn_style_hover = _btn_style_normal.duplicate() as StyleBoxFlat
	_btn_style_hover.bg_color = Color(0.20, 0.33, 0.48, 0.98)
	_btn_style_hover.border_color = Color(0.45, 0.78, 0.98, 0.95)

	_btn_style_pressed = _btn_style_normal.duplicate() as StyleBoxFlat
	_btn_style_pressed.bg_color = Color(0.11, 0.40, 0.58, 0.98)
	_btn_style_pressed.border_color = Color(0.55, 0.90, 1.0, 1.0)

	_btn_style_disabled = _btn_style_normal.duplicate() as StyleBoxFlat
	_btn_style_disabled.bg_color = Color(0.12, 0.16, 0.22, 0.75)
	_btn_style_disabled.border_color = Color(0.22, 0.28, 0.36, 0.50)


func _build_hud_layout() -> void:
	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var bold_font := GameManager.get_bold_font()

	# --- TOP LEFT CARD ---
	var tl_panel := _make_card_panel()
	tl_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tl_panel.position = Vector2(14, 14)
	tl_panel.custom_minimum_size = Vector2(468, 0)
	root.add_child(tl_panel)
	var tl_box := VBoxContainer.new()
	tl_box.add_theme_constant_override("separation", 4)
	tl_panel.add_child(tl_box)

	var tl_top_row := HBoxContainer.new()
	tl_top_row.add_theme_constant_override("separation", 6)
	tl_box.add_child(tl_top_row)

	_lbl_reactor_name = _make_label(16, Color(0.98, 0.99, 1.0), true)
	_lbl_reactor_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl_top_row.add_child(_lbl_reactor_name)

	_btn_mode_toggle = _make_button(func() -> void: mode_toggle_pressed.emit())
	_btn_skip_tut = _make_button(func() -> void: skip_tutorial_step_pressed.emit())
	tl_top_row.add_child(_btn_mode_toggle)
	tl_top_row.add_child(_btn_skip_tut)

	_lbl_time = _make_label(12, Color(0.76, 0.90, 1.0))
	_lbl_goal = _make_label(13, Color(1.0, 0.94, 0.62), true)
	_lbl_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_tip = _make_label(12, Color(0.78, 0.94, 0.88))
	_lbl_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_disclaimer = _make_label(10, Color(0.68, 0.77, 0.86))
	tl_box.add_child(_lbl_time)
	tl_box.add_child(_lbl_goal)
	tl_box.add_child(_lbl_tip)
	tl_box.add_child(_lbl_disclaimer)

	# --- TOP RIGHT CARD ---
	var tr_panel := _make_card_panel()
	tr_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_panel.anchor_left = 1.0
	tr_panel.anchor_right = 1.0
	tr_panel.offset_left = -504
	tr_panel.offset_right = -14
	tr_panel.offset_top = 14
	root.add_child(tr_panel)
	var tr_box := VBoxContainer.new()
	tr_box.add_theme_constant_override("separation", 3)
	tr_panel.add_child(tr_box)

	_lbl_state = _make_label(16, Color(0.45, 0.95, 0.65), true)
	_lbl_view_mode = _make_label(13, Color(0.78, 0.92, 1.0))
	_lbl_loaded = _make_label(14, Color(1.0, 0.94, 0.72), true)
	_lbl_analysis = _make_label(12, Color(0.86, 0.90, 0.96))
	_lbl_metrics = _make_label(13, Color(0.94, 0.97, 1.0))
	_lbl_fps = _make_label(11, Color(0.66, 0.77, 0.85))
	tr_box.add_child(_lbl_state)
	tr_box.add_child(_lbl_view_mode)
	tr_box.add_child(_lbl_loaded)
	tr_box.add_child(_lbl_analysis)
	tr_box.add_child(_lbl_metrics)
	tr_box.add_child(_lbl_fps)

	# --- BOTTOM LEFT CARD (High-Contrast Prompt & Multi-Carry Plate + Hints) ---
	var bl_vbox := VBoxContainer.new()
	bl_vbox.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl_vbox.anchor_top = 1.0
	bl_vbox.anchor_bottom = 1.0
	bl_vbox.offset_left = 14
	bl_vbox.offset_right = 665
	bl_vbox.offset_top = -170
	bl_vbox.offset_bottom = -14
	bl_vbox.alignment = BoxContainer.ALIGNMENT_END
	bl_vbox.add_theme_constant_override("separation", 6)
	bl_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bl_vbox)

	_prompt_panel = PanelContainer.new()
	var prompt_style := StyleBoxFlat.new()
	prompt_style.bg_color = Color(0.97, 0.95, 0.86, 0.97)
	prompt_style.corner_radius_top_left = 8
	prompt_style.corner_radius_top_right = 8
	prompt_style.corner_radius_bottom_left = 8
	prompt_style.corner_radius_bottom_right = 8
	prompt_style.border_width_left = 7
	prompt_style.border_width_top = 1
	prompt_style.border_width_right = 1
	prompt_style.border_width_bottom = 1
	prompt_style.border_color = Color(0.88, 0.58, 0.10, 1.0)
	prompt_style.content_margin_left = 12
	prompt_style.content_margin_right = 12
	prompt_style.content_margin_top = 7
	prompt_style.content_margin_bottom = 7
	prompt_style.shadow_size = 5
	prompt_style.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	prompt_style.shadow_offset = Vector2(0, 2)
	_prompt_panel.add_theme_stylebox_override("panel", prompt_style)
	_prompt_panel.visible = false
	bl_vbox.add_child(_prompt_panel)

	_lbl_prompt = Label.new()
	_lbl_prompt.add_theme_font_override("font", bold_font)
	_lbl_prompt.add_theme_font_size_override("font_size", 14)
	_lbl_prompt.add_theme_color_override("font_color", DARK_INK)
	_prompt_panel.add_child(_lbl_prompt)

	_carry_panel = PanelContainer.new()
	_carry_style = StyleBoxFlat.new()
	_carry_style.bg_color = LIGHT_PLATE_BG
	_carry_style.corner_radius_top_left = 9
	_carry_style.corner_radius_top_right = 9
	_carry_style.corner_radius_bottom_left = 9
	_carry_style.corner_radius_bottom_right = 9
	_carry_style.border_width_left = 9
	_carry_style.border_width_top = 1
	_carry_style.border_width_right = 1
	_carry_style.border_width_bottom = 1
	_carry_style.border_color = Color(0.38, 0.48, 0.60, 0.90)
	_carry_style.content_margin_left = 12
	_carry_style.content_margin_right = 10
	_carry_style.content_margin_top = 7
	_carry_style.content_margin_bottom = 7
	_carry_style.shadow_size = 5
	_carry_style.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	_carry_style.shadow_offset = Vector2(0, 2)
	_carry_panel.add_theme_stylebox_override("panel", _carry_style)
	bl_vbox.add_child(_carry_panel)

	var carry_row := HBoxContainer.new()
	carry_row.add_theme_constant_override("separation", 10)
	_carry_panel.add_child(carry_row)

	_carry_swatch = ColorRect.new()
	_carry_swatch.custom_minimum_size = Vector2(18, 32)
	carry_row.add_child(_carry_swatch)

	var carry_txt := VBoxContainer.new()
	carry_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	carry_txt.add_theme_constant_override("separation", 1)
	carry_row.add_child(carry_txt)

	_lbl_carry_title = Label.new()
	_lbl_carry_title.add_theme_font_override("font", bold_font)
	_lbl_carry_title.add_theme_font_size_override("font_size", 15)
	_lbl_carry_title.add_theme_color_override("font_color", DARK_INK)
	_lbl_carry_detail = Label.new()
	_lbl_carry_detail.add_theme_font_size_override("font_size", 12)
	_lbl_carry_detail.add_theme_color_override("font_color", DARK_SUB_INK)
	carry_txt.add_child(_lbl_carry_title)
	carry_txt.add_child(_lbl_carry_detail)

	_btn_carry_return_all = _make_button(func() -> void: quick_return_all_requested.emit(), true)
	_btn_carry_return_all.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_carry_return_all.visible = false
	carry_row.add_child(_btn_carry_return_all)

	var hint_panel := _make_card_panel(Color(0.07, 0.11, 0.17, 0.88))
	bl_vbox.add_child(hint_panel)
	_lbl_controls_hint = _make_label(11, Color(0.86, 0.92, 0.98))
	hint_panel.add_child(_lbl_controls_hint)

	# --- BOTTOM RIGHT ACTION BAR ---
	var br_panel := _make_card_panel()
	br_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_panel.anchor_left = 1.0
	br_panel.anchor_right = 1.0
	br_panel.anchor_top = 1.0
	br_panel.anchor_bottom = 1.0
	br_panel.offset_left = -548
	br_panel.offset_right = -14
	br_panel.offset_top = -104
	br_panel.offset_bottom = -14
	root.add_child(br_panel)

	var br_grid := GridContainer.new()
	br_grid.columns = 5
	br_grid.add_theme_constant_override("h_separation", 6)
	br_grid.add_theme_constant_override("v_separation", 6)
	br_panel.add_child(br_grid)

	_btn_analyze = _make_button(func() -> void: analyze_pressed.emit(), true)
	_btn_core_view = _make_button(func() -> void: core_view_pressed.emit(), true)
	_btn_view_mode = _make_button(func() -> void: view_mode_pressed.emit())
	_btn_inventory = _make_button(func() -> void:
		_inventory_panel.visible = not _inventory_panel.visible
		_control_panel.visible = false
		if _inventory_panel.visible:
			_refresh_inventory_list()
	, true)
	_btn_control = _make_button(func() -> void:
		_control_panel.visible = not _control_panel.visible
		_inventory_panel.visible = false
		_analysis_panel.visible = false
		if _control_panel.visible:
			_refresh_control_panel()
	, true)
	_btn_avatar = _make_button(func() -> void: avatar_species_pressed.emit())
	_btn_outfit = _make_button(func() -> void: outfit_color_pressed.emit())
	_btn_save = _make_button(func() -> void: save_layout_pressed.emit())
	_btn_load = _make_button(func() -> void: load_layout_pressed.emit())
	_btn_lang = _make_button(func() -> void: GameManager.toggle_locale())

	br_grid.add_child(_btn_analyze)
	br_grid.add_child(_btn_core_view)
	br_grid.add_child(_btn_view_mode)
	br_grid.add_child(_btn_inventory)
	br_grid.add_child(_btn_control)
	br_grid.add_child(_btn_avatar)
	br_grid.add_child(_btn_outfit)
	br_grid.add_child(_btn_save)
	br_grid.add_child(_btn_load)
	br_grid.add_child(_btn_lang)

	# --- MODAL: UNLIMITED FUEL INVENTORY PANEL (Batch Multi-Pickup) ---
	_inventory_panel = _make_card_panel(Color(0.08, 0.12, 0.19, 0.96))
	_inventory_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_inventory_panel.offset_left = 14
	_inventory_panel.offset_right = 472
	_inventory_panel.offset_top = -194
	_inventory_panel.offset_bottom = 190
	_inventory_panel.visible = false
	root.add_child(_inventory_panel)

	var inv_vbox := VBoxContainer.new()
	inv_vbox.add_theme_constant_override("separation", 8)
	_inventory_panel.add_child(inv_vbox)

	var inv_header := HBoxContainer.new()
	inv_vbox.add_child(inv_header)
	_lbl_inventory_title = _make_label(17, Color(0.96, 0.99, 1.0), true)
	_lbl_inventory_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_header.add_child(_lbl_inventory_title)
	var inv_close := _make_button(func() -> void: _inventory_panel.visible = false, true)
	inv_close.text = "X"
	inv_close.custom_minimum_size = Vector2(32, 28)
	inv_header.add_child(inv_close)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inv_vbox.add_child(scroll)
	_inventory_list_vbox = VBoxContainer.new()
	_inventory_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inventory_list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_inventory_list_vbox)

	var inv_footer := HBoxContainer.new()
	inv_footer.add_theme_constant_override("separation", 8)
	inv_vbox.add_child(inv_footer)
	_btn_inv_return_all = _make_button(func() -> void: quick_return_all_requested.emit(), true)
	_btn_inv_return_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_clear_core = _make_button(func() -> void: clear_core_pressed.emit(), true)
	_btn_clear_core.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_footer.add_child(_btn_inv_return_all)
	inv_footer.add_child(_btn_clear_core)

	# --- PANEL: SCIENTIFIC CORE ANALYSIS & HEATMAP CONTROLS ---
	_analysis_panel = _make_card_panel(Color(0.07, 0.12, 0.19, 0.95))
	_analysis_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_analysis_panel.anchor_left = 1.0
	_analysis_panel.anchor_right = 1.0
	_analysis_panel.offset_left = -392
	_analysis_panel.offset_right = -14
	_analysis_panel.offset_top = -188
	_analysis_panel.offset_bottom = 178
	_analysis_panel.visible = false
	root.add_child(_analysis_panel)

	var ana_vbox := VBoxContainer.new()
	ana_vbox.add_theme_constant_override("separation", 8)
	_analysis_panel.add_child(ana_vbox)

	var ana_hdr := HBoxContainer.new()
	ana_vbox.add_child(ana_hdr)
	_lbl_analysis_title = _make_label(15, Color(0.48, 0.93, 1.0), true)
	_lbl_analysis_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ana_hdr.add_child(_lbl_analysis_title)
	var ana_close := _make_button(func() -> void: _analysis_panel.visible = false, true)
	ana_close.text = "X"
	ana_close.custom_minimum_size = Vector2(32, 28)
	ana_hdr.add_child(ana_close)

	_lbl_analysis_summary = _make_label(13, Color(0.94, 0.97, 1.0))
	_lbl_analysis_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ana_vbox.add_child(_lbl_analysis_summary)

	var vis_grid := GridContainer.new()
	vis_grid.columns = 2
	vis_grid.add_theme_constant_override("h_separation", 6)
	vis_grid.add_theme_constant_override("v_separation", 6)
	ana_vbox.add_child(vis_grid)

	_btn_vis_fuel = _make_button(func() -> void: set_visualization_mode(HeatmapRenderer.DisplayMode.FUEL_TYPE))
	_btn_vis_flux = _make_button(func() -> void: set_visualization_mode(HeatmapRenderer.DisplayMode.RELATIVE_FLUX))
	_btn_vis_power = _make_button(func() -> void: set_visualization_mode(HeatmapRenderer.DisplayMode.RELATIVE_POWER))
	_btn_vis_temp = _make_button(func() -> void: set_visualization_mode(HeatmapRenderer.DisplayMode.TEMPERATURE))
	_btn_vis_bars = _make_button(func() -> void: set_visualization_mode(HeatmapRenderer.DisplayMode.POWER_BARS_3D))
	vis_grid.add_child(_btn_vis_fuel)
	vis_grid.add_child(_btn_vis_flux)
	vis_grid.add_child(_btn_vis_power)
	vis_grid.add_child(_btn_vis_temp)
	vis_grid.add_child(_btn_vis_bars)

	var scale_row := HBoxContainer.new()
	scale_row.add_theme_constant_override("separation", 6)
	ana_vbox.add_child(scale_row)
	_btn_scale_palette = _make_button(func() -> void:
		_color_scale = HeatmapRenderer.ColorScale.BLUE_RED if _color_scale == HeatmapRenderer.ColorScale.VIRIDIS else HeatmapRenderer.ColorScale.VIRIDIS
		_refresh_analysis_panel()
		visualization_changed.emit(_vis_mode, _color_scale, _fixed_scale)
	)
	_btn_scale_palette.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_scale_range = _make_button(func() -> void:
		_fixed_scale = not _fixed_scale
		_refresh_analysis_panel()
		visualization_changed.emit(_vis_mode, _color_scale, _fixed_scale)
	)
	_btn_scale_range.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_row.add_child(_btn_scale_palette)
	scale_row.add_child(_btn_scale_range)

	_legend_bar = HBoxContainer.new()
	_legend_bar.add_theme_constant_override("separation", 0)
	ana_vbox.add_child(_legend_bar)
	_lbl_legend_caption = _make_label(11, Color(0.82, 0.88, 0.95))
	_lbl_legend_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ana_vbox.add_child(_lbl_legend_caption)

	# --- MODAL: INTERACTIVE CONTROL ROOM & REAL-TIME TREND PANEL ---
	_control_panel = ControlPanel.new()
	_control_panel.set_anchors_preset(Control.PRESET_CENTER)
	_control_panel.offset_left = -315
	_control_panel.offset_right = 315
	_control_panel.offset_top = -238
	_control_panel.offset_bottom = 238
	_control_panel.visible = false
	_control_panel.close_requested.connect(func() -> void: _control_panel.visible = false)
	_control_panel.startup_requested.connect(func() -> void: startup_pressed.emit())
	_control_panel.scram_requested.connect(func() -> void: scram_pressed.emit())
	_control_panel.cooldown_done_requested.connect(func() -> void: cooldown_done_pressed.emit())
	_control_panel.rod_insertion_changed.connect(func(v: float) -> void: rod_insertion_changed.emit(v))
	_control_panel.cooling_changed.connect(func(v: float) -> void: cooling_changed.emit(v))
	_control_panel.cooling_drop_test_requested.connect(func() -> void: cooling_drop_test_pressed.emit())
	_control_panel.rod_perturb_test_requested.connect(func() -> void: rod_perturb_test_pressed.emit())
	root.add_child(_control_panel)

	# --- SLOT INSPECTOR CARD ---
	_slot_panel = _make_card_panel(Color(0.08, 0.13, 0.20, 0.96))
	_slot_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_slot_panel.anchor_left = 1.0
	_slot_panel.anchor_right = 1.0
	_slot_panel.anchor_top = 1.0
	_slot_panel.anchor_bottom = 1.0
	_slot_panel.offset_left = -356
	_slot_panel.offset_right = -14
	_slot_panel.offset_top = -298
	_slot_panel.offset_bottom = -114
	_slot_panel.visible = false
	root.add_child(_slot_panel)

	var slot_vbox := VBoxContainer.new()
	slot_vbox.add_theme_constant_override("separation", 6)
	_slot_panel.add_child(slot_vbox)

	var slot_hdr := HBoxContainer.new()
	slot_vbox.add_child(slot_hdr)
	_lbl_slot_title = _make_label(14, Color(0.48, 0.93, 1.0), true)
	_lbl_slot_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_hdr.add_child(_lbl_slot_title)
	var slot_close := _make_button(func() -> void: _slot_panel.visible = false, true)
	slot_close.text = "X"
	slot_close.custom_minimum_size = Vector2(28, 24)
	slot_hdr.add_child(slot_close)

	_slot_fuel_card = PanelContainer.new()
	_slot_fuel_style = StyleBoxFlat.new()
	_slot_fuel_style.bg_color = LIGHT_PLATE_BG
	_slot_fuel_style.corner_radius_top_left = 6
	_slot_fuel_style.corner_radius_top_right = 6
	_slot_fuel_style.corner_radius_bottom_left = 6
	_slot_fuel_style.corner_radius_bottom_right = 6
	_slot_fuel_style.border_width_left = 8
	_slot_fuel_style.border_width_top = 1
	_slot_fuel_style.border_width_right = 1
	_slot_fuel_style.border_width_bottom = 1
	_slot_fuel_style.border_color = Color(0.24, 0.58, 0.86)
	_slot_fuel_style.content_margin_left = 10
	_slot_fuel_style.content_margin_right = 10
	_slot_fuel_style.content_margin_top = 5
	_slot_fuel_style.content_margin_bottom = 5
	_slot_fuel_card.add_theme_stylebox_override("panel", _slot_fuel_style)
	slot_vbox.add_child(_slot_fuel_card)

	_lbl_slot_fuel_name = Label.new()
	_lbl_slot_fuel_name.add_theme_font_override("font", bold_font)
	_lbl_slot_fuel_name.add_theme_font_size_override("font_size", 14)
	_lbl_slot_fuel_name.add_theme_color_override("font_color", DARK_INK)
	_slot_fuel_card.add_child(_lbl_slot_fuel_name)

	_lbl_slot_body = _make_label(12, Color(0.95, 0.97, 1.0))
	_lbl_slot_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slot_vbox.add_child(_lbl_slot_body)

	_btn_slot_unload = _make_button(func() -> void:
		if _inspected_coord != Vector2i(-1, -1):
			quick_unload_slot_requested.emit(_inspected_coord)
	, true)
	slot_vbox.add_child(_btn_slot_unload)

	# --- TOP CENTER TOAST NOTIFICATION ---
	_toast_panel = _make_card_panel(Color(0.11, 0.26, 0.42, 0.96))
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -270
	_toast_panel.offset_right = 270
	_toast_panel.offset_top = 154
	_toast_panel.offset_bottom = 206
	_toast_panel.visible = false
	root.add_child(_toast_panel)
	_lbl_toast = _make_label(14, Color(1.0, 0.98, 0.86), true)
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_panel.add_child(_lbl_toast)


func _make_card_panel(bg_color: Color = Color(0.07, 0.11, 0.17, 0.92)) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.content_margin_left = 13
	style.content_margin_right = 13
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 2
	style.border_width_bottom = 1
	style.border_color = Color(0.30, 0.56, 0.78, 0.72)
	style.shadow_size = 6
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
	style.shadow_offset = Vector2(0, 3)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _make_label(font_size: int, color: Color, bold: bool = false) -> Label:
	var lbl := Label.new()
	if bold:
		lbl.add_theme_font_override("font", GameManager.get_bold_font())
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.modulate = color
	return lbl


func _make_button(callback: Callable, bold: bool = false) -> Button:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	if bold:
		btn.add_theme_font_override("font", GameManager.get_bold_font())
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.52, 0.58, 0.66))
	btn.add_theme_stylebox_override("normal", _btn_style_normal)
	btn.add_theme_stylebox_override("hover", _btn_style_hover)
	btn.add_theme_stylebox_override("pressed", _btn_style_pressed)
	btn.add_theme_stylebox_override("disabled", _btn_style_disabled)
	btn.pressed.connect(callback)
	return btn
