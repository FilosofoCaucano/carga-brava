extends SceneTree
## Runs every tests/test_*.gd suite. Optional filter: -- road physics
## Usage: godot --headless --path . --script tests/run_tests.gd


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var filters := OS.get_cmdline_user_args()
	var failed := 0
	var total := 0
	for file in DirAccess.get_files_at("res://tests"):
		if not file.begins_with("test_") or not file.ends_with(".gd") or file == "test_case.gd":
			continue
		if not filters.is_empty() and not Array(filters).any(func(f: String) -> bool: return f in file):
			continue
		RoadData.use(RoadData.FIRST)     # Each suite starts in the first region.
		var suite: TestCase = load("res://tests/" + file).new()
		var start := Time.get_ticks_msec()
		for method in suite.get_method_list():
			if method.name.begins_with("test_"):
				suite.call(method.name)
		if suite.has_method("run_async"):
			await suite.run_async()
		total += suite.checks
		failed += suite.failures.size()
		print("%s %s: %d checks, %d failed (%d ms)" % ["FAIL" if suite.failures else "ok  ", file, suite.checks,
			suite.failures.size(), Time.get_ticks_msec() - start])
		for f in suite.failures.slice(0, 12):
			print("       - ", f)
	print("%d checks, %d failed" % [total, failed])
	quit(1 if failed > 0 or total == 0 else 0)
