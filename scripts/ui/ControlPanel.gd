class_name ControlPanel
extends PanelContainer
## Interactive Control Room terminal with Control Rod slider, Cooling Capability slider,
## Startup / SCRAM / Cooldown buttons, live telemetry, and real-time TrendChart.

signal close_requested()
signal startup_requested()
signal scram_requested()
signal cooldown_done_requested()
signal rod_insertion_changed(new_val: float)
signal cooling_changed(new_val: float)
signal cooling_drop_test_requested()
signal rod_perturb_test_requested()

var reactor_controller: ReactorController

var _lbl_title: Label
var _lbl_status_line: Label
var _lbl_telemetry: Label
var _lbl_rod_header: Label
var _slider_rod: HSlider
var _btn_rod_minus: Button
var _btn_rod_plus: Button
var _lbl_cool_header: Label
var _slider_cool: HSlider
var _btn_test_drop: Button
var _btn_test_rod_event: Button
var _btn_restore_cool: Button
var _trend_chart: TrendChart
var _lbl_legend: Label
var _btn_startup: Button
var _btn_scram: Button
var _btn_cooldown_done: Button
var _syncing_sliders: bool = false
var _btn_style_cache: Dictionary = {} ## Color html -> Dictionary {normal, hover, pressed}


func _ready() -> void:
	_apply_style()
	_build_ui()


func bind_controller(p_ctrl: ReactorController) -> void:
	reactor_controller = p_ctrl
	if _trend_chart != null:
		_trend_chart.bind_controller(p_ctrl)
	refresh()


func refresh() -> void:
	if reactor_controller == null or _lbl_title == null:
		return

	var zh := GameManager.current_locale == "zh_TW"
	_lbl_title.text = tr("PANEL_CONTROL_TITLE")
	_btn_startup.text = tr("BTN_STARTUP")
	_btn_scram.text = tr("BTN_SCRAM")
	_btn_cooldown_done.text = tr("BTN_SHUTDOWN_DONE")
	_btn_test_drop.text = tr("BTN_TEST_COOLING_DROP")
	_btn_test_rod_event.text = tr("BTN_ROD_PERTURB")
	_btn_restore_cool.text = tr("BTN_RESTORE_COOLING")

	var loaded := reactor_controller.core_state.get_loaded_count()
	var total := reactor_controller.core_state.get_valid_slot_count()
	var water_n := total - loaded
	var state_str := tr(reactor_controller.state_machine.get_state_translation_key())
	var res := reactor_controller.last_simulation_result
	var k_info := "%.3f (%s)" % [res.educational_k_eff, tr(reactor_controller.get_criticality_translation_key())] if (res != null and res.is_valid()) else "--"

	var operating := reactor_controller.is_operating()
	var in_cooldown := reactor_controller.state_machine.current_state == ReactorStateMachine.State.COOLDOWN
	var is_warning := reactor_controller.state_machine.current_state == ReactorStateMachine.State.WARNING

	_lbl_status_line.modulate = Color(1.0, 0.36, 0.28) if is_warning else (Color(0.32, 0.96, 1.0) if operating else Color(0.90, 0.96, 1.0))
	if zh:
		_lbl_status_line.text = "狀態：%s | 配置：%d 束燃料 ＋ %d 格水慢化劑 | 靜態 k-eff：%s" % [state_str, loaded, water_n, k_info]
	else:
		_lbl_status_line.text = "State: %s | Layout: %d Fuel + %d Water | Static k-eff: %s" % [state_str, loaded, water_n, k_info]

	var kin := reactor_controller.kinetics
	var th := reactor_controller.thermal
	if zh:
		_lbl_telemetry.text = (
			"總熱功率: %.1f%%（分裂 %.1f%% ＋ 衰變熱 %.1f%%）   |   有效反應度 ρ: %+.4f\n"
			+ "燃料溫度指標: %.2f   |   冷卻劑溫度指標: %.2f   |   自然循環流量: %.2f"
		) % [
			th.total_thermal_power * 100.0,
			kin.fission_power * 100.0,
			th.decay_heat_index * 100.0,
			kin.effective_reactivity,
			th.fuel_temp_index,
			th.coolant_temp_index,
			th.natural_circ_flow,
		]
		_lbl_legend.text = "曲線圖例：黃=總熱功率 | 橘=衰變熱 | 紅=燃料溫度(虛線=警告) | 藍=冷卻劑溫度 | 綠=自然循環流量"
	else:
		_lbl_telemetry.text = (
			"Thermal Power: %.1f%% (Fission %.1f%% + Decay %.1f%%)   |   Net Reactivity rho: %+.4f\n"
			+ "Fuel Temp Index: %.2f   |   Coolant Temp Index: %.2f   |   Nat. Circ. Flow: %.2f"
		) % [
			th.total_thermal_power * 100.0,
			kin.fission_power * 100.0,
			th.decay_heat_index * 100.0,
			kin.effective_reactivity,
			th.fuel_temp_index,
			th.coolant_temp_index,
			th.natural_circ_flow,
		]
		_lbl_legend.text = "Legend: Yellow=Total Power | Orange=Decay Heat | Red=Fuel Temp (line=Warn) | Cyan=Coolant | Green=NatFlow"

	_lbl_rod_header.text = "%s: %d%%" % [tr("CTRL_RODS_LABEL"), int(round(kin.control_rod_insertion * 100.0))]
	_lbl_cool_header.text = "%s: %d%%" % [tr("CTRL_COOLING_LABEL"), int(round(th.cooling_capability * 100.0))]

	_syncing_sliders = true
	_slider_rod.value = kin.control_rod_insertion * 100.0
	_slider_cool.value = th.cooling_capability * 100.0
	_syncing_sliders = false

	_slider_rod.editable = operating
	_btn_rod_minus.disabled = not operating
	_btn_rod_plus.disabled = not operating
	_btn_test_rod_event.disabled = not operating

	_btn_startup.visible = not operating and not in_cooldown
	_btn_scram.visible = operating
	_btn_cooldown_done.visible = in_cooldown

	if _trend_chart != null:
		_trend_chart.queue_redraw()


func _build_ui() -> void:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	_lbl_title = _make_label(17, Color(0.48, 0.94, 1.0), true)
	_lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_lbl_title)
	var btn_close := _make_button("X", func() -> void: close_requested.emit())
	hdr.add_child(btn_close)

	_lbl_status_line = _make_label(13, Color(0.95, 0.98, 1.0))
	_lbl_status_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_lbl_status_line)

	_lbl_telemetry = _make_label(13, Color(0.96, 0.95, 0.84))
	_lbl_telemetry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_lbl_telemetry)

	# Real-time TrendChart
	_trend_chart = TrendChart.new()
	vbox.add_child(_trend_chart)

	_lbl_legend = _make_label(11, Color(0.76, 0.85, 0.94))
	_lbl_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_lbl_legend)

	# Control Rod Slider Row
	_lbl_rod_header = _make_label(13, Color(0.92, 0.96, 1.0))
	vbox.add_child(_lbl_rod_header)
	var rod_row := HBoxContainer.new()
	rod_row.add_theme_constant_override("separation", 6)
	vbox.add_child(rod_row)

	_btn_rod_minus = _make_button("-5%", func() -> void:
		if reactor_controller != null:
			rod_insertion_changed.emit(clampf(reactor_controller.kinetics.control_rod_insertion - 0.05, 0.0, 1.0))
	)
	_slider_rod = HSlider.new()
	_slider_rod.min_value = 0.0
	_slider_rod.max_value = 100.0
	_slider_rod.step = 1.0
	_slider_rod.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider_rod.value_changed.connect(func(v: float) -> void:
		if not _syncing_sliders:
			rod_insertion_changed.emit(v / 100.0)
	)
	_btn_rod_plus = _make_button("+5%", func() -> void:
		if reactor_controller != null:
			rod_insertion_changed.emit(clampf(reactor_controller.kinetics.control_rod_insertion + 0.05, 0.0, 1.0))
	)
	rod_row.add_child(_btn_rod_minus)
	rod_row.add_child(_slider_rod)
	rod_row.add_child(_btn_rod_plus)

	# Cooling Capability Slider Row
	_lbl_cool_header = _make_label(13, Color(0.84, 0.94, 1.0))
	vbox.add_child(_lbl_cool_header)
	var cool_row := HBoxContainer.new()
	cool_row.add_theme_constant_override("separation", 6)
	vbox.add_child(cool_row)

	_slider_cool = HSlider.new()
	_slider_cool.min_value = 25.0
	_slider_cool.max_value = 140.0
	_slider_cool.step = 5.0
	_slider_cool.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider_cool.value_changed.connect(func(v: float) -> void:
		if not _syncing_sliders:
			cooling_changed.emit(v / 100.0)
	)
	_btn_test_drop = _make_button("Cooling Drop", func() -> void: cooling_drop_test_requested.emit())
	_btn_test_rod_event = _make_button("Rod Event", func() -> void: rod_perturb_test_requested.emit())
	_btn_restore_cool = _make_button("Restore", func() -> void: cooling_changed.emit(1.0))
	cool_row.add_child(_slider_cool)
	cool_row.add_child(_btn_test_drop)
	cool_row.add_child(_btn_test_rod_event)
	cool_row.add_child(_btn_restore_cool)

	# Primary Reactor Action Buttons
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	_btn_startup = _make_button("Start Up", func() -> void: startup_requested.emit(), Color(0.14, 0.46, 0.30))
	_btn_startup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_scram = _make_button("SCRAM", func() -> void: scram_requested.emit(), Color(0.58, 0.16, 0.16))
	_btn_scram.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_cooldown_done = _make_button("Return to Refuel", func() -> void: cooldown_done_requested.emit(), Color(0.16, 0.36, 0.54))
	_btn_cooldown_done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_row.add_child(_btn_startup)
	btn_row.add_child(_btn_scram)
	btn_row.add_child(_btn_cooldown_done)


func _apply_style() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.11, 0.18, 0.97)
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 2
	style.border_width_bottom = 1
	style.border_color = Color(0.32, 0.60, 0.84, 0.78)
	style.shadow_size = 10
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_offset = Vector2(0, 4)
	add_theme_stylebox_override("panel", style)


func _make_label(font_size: int, color: Color, bold: bool = false) -> Label:
	var lbl := Label.new()
	if bold:
		lbl.add_theme_font_override("font", GameManager.get_bold_font())
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.modulate = color
	return lbl


func _make_button(text: String, cb: Callable, base_bg: Color = Color(0.14, 0.22, 0.34, 0.96)) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", GameManager.get_bold_font())
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0))

	var key := base_bg.to_html()
	if not _btn_style_cache.has(key):
		var normal := StyleBoxFlat.new()
		normal.bg_color = base_bg
		normal.corner_radius_top_left = 6
		normal.corner_radius_top_right = 6
		normal.corner_radius_bottom_left = 6
		normal.corner_radius_bottom_right = 6
		normal.border_width_left = 1
		normal.border_width_right = 1
		normal.border_width_top = 1
		normal.border_width_bottom = 2
		normal.border_color = base_bg.lightened(0.28)
		normal.content_margin_left = 10
		normal.content_margin_right = 10
		normal.content_margin_top = 6
		normal.content_margin_bottom = 6

		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = base_bg.lightened(0.14)
		hover.border_color = base_bg.lightened(0.45)

		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = base_bg.darkened(0.12)

		_btn_style_cache[key] = {"normal": normal, "hover": hover, "pressed": pressed}

	var styles: Dictionary = _btn_style_cache[key]
	btn.add_theme_stylebox_override("normal", styles["normal"])
	btn.add_theme_stylebox_override("hover", styles["hover"])
	btn.add_theme_stylebox_override("pressed", styles["pressed"])
	btn.pressed.connect(cb)
	return btn
