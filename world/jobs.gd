extends RefCounted
## rechnet kacheln in nebenläufen. `work` läuft im nebenlauf und darf nur reine daten anfassen,
## `done` bekommt das ergebnis im hauptlauf, höchstens eines je bild.

var limit := clampi(OS.get_processor_count() - 2, 1, 4)

## schlüssel -> {"task", "work", "box"}
var _running := {}
## schlüssel -> work
var _waiting := {}


func has(key: Variant) -> bool:
	return _running.has(key) or _waiting.has(key)


func add(key: Variant, work: Callable) -> void:
	if not has(key):
		_waiting[key] = work


func idle() -> bool:
	return _running.is_empty() and _waiting.is_empty()


## was noch nicht angefangen hat und niemand mehr braucht, fällt weg.
func keep_only(wanted: Dictionary) -> void:
	for key: Variant in _waiting.keys():
		if not wanted.has(key):
			_waiting.erase(key)


## startet neues und gibt ein fertiges ergebnis zurück: [schlüssel, ergebnis], oder leer.
func poll() -> Array:
	var ready := []
	for key: Variant in _running:
		if WorkerThreadPool.is_task_completed(_running[key].task):
			WorkerThreadPool.wait_for_task_completion(_running[key].task)
			ready = [key, _running[key].box[0]]
			_running.erase(key)
			break
	while _running.size() < limit and not _waiting.is_empty():
		var key: Variant = _waiting.keys()[0]
		var work: Callable = _waiting[key]
		_waiting.erase(key)
		var box := [null]
		_running[key] = {"box": box, "task": WorkerThreadPool.add_task(func() -> void: box[0] = work.call())}
	return ready


func finish() -> void:
	_waiting.clear()
	for key: Variant in _running:
		WorkerThreadPool.wait_for_task_completion(_running[key].task)
	_running.clear()
