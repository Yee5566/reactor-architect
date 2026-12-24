extends Node
## Tracks runtime FPS, frame time, draw calls, and solver timings using fixed-size ring buffers.

const SAMPLE_CAPACITY: int = 120

var _frame_times_ms: PackedFloat32Array = PackedFloat32Array()
var _write_index: int = 0
var _sample_count: int = 0
var last_solver_time_ms: float = 0.0


func _ready() -> void:
	_frame_times_ms.resize(SAMPLE_CAPACITY)


func _process(delta: float) -> void:
	_frame_times_ms[_write_index] = delta * 1000.0
	_write_index = (_write_index + 1) % SAMPLE_CAPACITY
	_sample_count = mini(_sample_count + 1, SAMPLE_CAPACITY)


func get_current_fps() -> int:
	return int(Engine.get_frames_per_second())


func get_average_frame_time_ms() -> float:
	if _sample_count == 0:
		return 0.0
	var total := 0.0
	for i in range(_sample_count):
		total += _frame_times_ms[i]
	return total / float(_sample_count)


func record_solver_time_ms(elapsed_ms: float) -> void:
	last_solver_time_ms = elapsed_ms


func get_diagnostics_summary() -> Dictionary:
	return {
		"fps": get_current_fps(),
		"avg_frame_ms": snappedf(get_average_frame_time_ms(), 0.01),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"last_solver_ms": snappedf(last_solver_time_ms, 0.01),
	}
