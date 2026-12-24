extends SceneTree
## führt alle tests/test_*.gd aus. ende-code 1 bei fehlern.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var count := 0
	var failed := 0
	var files := Array(DirAccess.get_files_at("res://tests"))
	files.sort()
	# TESTS=chest führt nur dateien aus, deren name das wort enthält (zum schnellen prüfen)
	var only := OS.get_environment("TESTS")
	for file: String in files:
		if only != "" and not only in file:
			continue
		if not file.begins_with("test_") or file == "test_case.gd" or not file.ends_with(".gd"):
			continue
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			count += 1
			failed += 1
			print("FEHLER %s: skript lädt nicht" % file)
			continue
		for method: Dictionary in script.get_script_method_list():
			var name: String = method.name
			if not name.begins_with("test_"):
				continue
			var case: Object = script.new()
			case.tree = self
			count += 1
			await case.call(name)
			if not case.failures.is_empty():
				failed += 1
				print("FEHLER %s.%s: %s" % [file, name, "; ".join(case.failures)])
	print("%d tests, %d fehlgeschlagen" % [count, failed])
	quit(1 if failed > 0 or count == 0 else 0)
