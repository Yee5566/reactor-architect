extends SceneTree
## Headless GDScript test runner for unit and integration tests.
## Run via: godot --headless --path ./reactor_architect -s res://tests/test_runner.gd

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _has_run: bool = false


func _process(_delta: float) -> bool:
	if _has_run:
		return true
	_has_run = true
	_ensure_autoloads()
	_run_all_tests()
	return true


func _ensure_autoloads() -> void:
	if root.get_node_or_null("GameManager") == null:
		var gm: Node = load("res://scripts/core/GameManager.gd").new()
		gm.name = "GameManager"
		root.add_child(gm)
	if root.get_node_or_null("PerformanceMonitor") == null:
		var pm: Node = load("res://scripts/core/PerformanceMonitor.gd").new()
		pm.name = "PerformanceMonitor"
		root.add_child(pm)


func _run_all_tests() -> void:
	print("=== Reactor Architect Automated Test Suite ===")
	var test_files: Array[String] = []
	_collect_test_files("res://tests/unit", test_files)
	_collect_test_files("res://tests/integration", test_files)
	test_files.sort()

	for path in test_files:
		_run_test_file(path)

	print("\n=== Test Summary ===")
	print("Passed: %d | Failed: %d" % [_passed, _failed])
	if _failed > 0:
		for msg in _failures:
			printerr("  [FAIL] %s" % msg)
		quit(1)
	else:
		print("ALL TESTS PASSED.")
		quit(0)


func _collect_test_files(dir_path: String, out_files: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.begins_with("test_") and file_name.ends_with(".gd"):
			out_files.append(dir_path.path_join(file_name))
		file_name = dir.get_next()
	dir.list_dir_end()


func _run_test_file(script_path: String) -> void:
	print("\n[Suite] %s" % script_path)
	var script: Script = load(script_path)
	if script == null:
		_failed += 1
		_failures.append("Could not load test script: %s" % script_path)
		return
	var instance: Object = script.new()
	var methods := instance.get_method_list()
	for m in methods:
		var method_name: String = m["name"]
		if not method_name.begins_with("test_"):
			continue
		if instance.has_method("before_each"):
			instance.call("before_each")
		var errors: Array = instance.call(method_name)
		if errors == null or errors.is_empty():
			_passed += 1
			print("  [PASS] %s" % method_name)
		else:
			_failed += 1
			for e in errors:
				var detail := "%s::%s -> %s" % [script_path.get_file(), method_name, str(e)]
				_failures.append(detail)
				printerr("  [FAIL] %s" % detail)
	if instance is Node:
		instance.free()
