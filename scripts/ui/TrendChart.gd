class_name TrendChart
extends Control
## Real-time multi-series reactor trend plot reading fixed-length ring buffers from ReactorController.
## Uses a single pre-allocated PackedVector2Array and batched draw_polyline() calls (5 draw calls total).

var reactor_controller: ReactorController

const Y_MAX: float = 2.0
const COLOR_BG: Color = Color(0.05, 0.08, 0.13, 0.95)
const COLOR_GRID: Color = Color(0.18, 0.28, 0.38, 0.55)
const COLOR_WARN_LINE: Color = Color(0.95, 0.36, 0.24, 0.65)
const COLOR_POWER: Color = Color(1.0, 0.84, 0.22, 1.0)
const COLOR_DECAY: Color = Color(1.0, 0.52, 0.14, 1.0)
const COLOR_FUEL_T: Color = Color(0.98, 0.34, 0.32, 1.0)
const COLOR_COOL_T: Color = Color(0.24, 0.82, 1.0, 1.0)
const COLOR_FLOW: Color = Color(0.32, 0.92, 0.58, 1.0)

var _poly_points: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	custom_minimum_size = Vector2(480, 155)


func bind_controller(p_ctrl: ReactorController) -> void:
	reactor_controller = p_ctrl
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 10.0 or h <= 10.0:
		return

	draw_rect(Rect2(Vector2.ZERO, size), COLOR_BG, true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.30, 0.48, 0.64, 0.7), false, 1.2)

	var font := ThemeDB.fallback_font
	for v_val: float in [0.5, 1.0, 1.5]:
		var gy: float = h * (1.0 - v_val / Y_MAX)
		draw_line(Vector2(0.0, gy), Vector2(w, gy), COLOR_GRID, 1.0)
		if font != null:
			draw_string(font, Vector2(5.0, gy - 3.0), "%d%%" % int(v_val * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.62, 0.76, 0.88, 0.75))

	var warn_y := h * (1.0 - ThermalModel.WARNING_FUEL_TEMP / Y_MAX)
	draw_line(Vector2(0.0, warn_y), Vector2(w, warn_y), COLOR_WARN_LINE, 1.2)

	if reactor_controller == null or reactor_controller.history_count < 2:
		return

	_draw_ring_series(reactor_controller.history_flow, COLOR_FLOW, 1.6)
	_draw_ring_series(reactor_controller.history_coolant_temp, COLOR_COOL_T, 1.8)
	_draw_ring_series(reactor_controller.history_fuel_temp, COLOR_FUEL_T, 2.0)
	_draw_ring_series(reactor_controller.history_decay, COLOR_DECAY, 1.6)
	_draw_ring_series(reactor_controller.history_power, COLOR_POWER, 2.3)


func _draw_ring_series(buf: PackedFloat32Array, col: Color, width: float) -> void:
	var count := reactor_controller.history_count
	var cap := ReactorController.HISTORY_CAPACITY
	if count < 2 or buf.size() < cap:
		return

	if _poly_points.size() != count:
		_poly_points.resize(count)

	var start_idx := (reactor_controller.history_write_idx - count + cap) % cap
	var w_scale := size.x / float(cap - 1)
	var h := size.y
	var inv_ymax := 1.0 / Y_MAX

	for i in range(count):
		var idx := (start_idx + i) % cap
		var val := clampf(buf[idx], 0.0, Y_MAX)
		_poly_points[i] = Vector2(float(i) * w_scale, h * (1.0 - val * inv_ymax))

	draw_polyline(_poly_points, col, width, true)
