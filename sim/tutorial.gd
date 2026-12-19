extends RefCounted
## tutorial am spielanfang: kurze ziele in fester reihenfolge. ein schritt ist erledigt, wenn alle zahlen
## seiner bedingung (`when`) erreicht sind. die zahlen kommen aus dem spielzustand (`update`), aus der figur
## (`observe_player`) und aus ereignissen (`note`). alles bleibt in `progress` stehen und wird gespeichert.

const DataLoader = preload("res://core/data_loader.gd")
const Bindings = preload("res://core/input_bindings.gd")

const DATA_PATH := "res://data/tutorial.json"
## ab dieser strecke zwischen zwei bildern war es ein sprung (laden, wagenfahrt), kein gehen
const JUMP := 3.0

var steps: Array = []
var errors: PackedStringArray = []
var index := 0
var progress := {}

var _last_position := Vector2.INF
var _last_yaw := 0.0


static func load_default() -> RefCounted:
	var tutorial: RefCounted = load("res://sim/tutorial.gd").new()
	var result := DataLoader.load_dict(DATA_PATH, {"steps": TYPE_ARRAY})
	tutorial.errors = result.errors
	for step: Variant in result.data.get("steps", []):
		if typeof(step) != TYPE_DICTIONARY or not step.has("id") or typeof(step.get("when")) != TYPE_DICTIONARY:
			tutorial.errors.append("%s: Schritt ohne id oder Bedingung" % DATA_PATH)
		else:
			tutorial.steps.append(step)
	return tutorial


func finished() -> bool:
	return index >= steps.size()


func current() -> Dictionary:
	return {} if finished() else steps[index]


func step_number() -> int:
	return index + 1


func total() -> int:
	return steps.size()


## ein ereignis aus dem spiel: "wagon", "ate", "slept", "talked", "top_view".
func note(event: String) -> void:
	progress[event] = 1.0


func restart() -> void:
	index = 0
	progress = {}
	_last_position = Vector2.INF


## schritte, strecke und blick der figur, jedes bild einmal.
func observe_player(position: Vector2, yaw: float, gait: String) -> void:
	if finished():
		return
	if _last_position != Vector2.INF and _last_position.distance_to(position) < JUMP:
		_add("walked", _last_position.distance_to(position))
		_add("turned", absf(angle_difference(_last_yaw, yaw)))
	_last_position = position
	_last_yaw = yaw
	if gait == "joggen" or gait == "sprinten":
		progress["jogged"] = 1.0


## liest den spielzustand und schaltet weiter. gibt die ids der erledigten schritte zurück.
func update(state: RefCounted, residents: int, seconds: float) -> Array:
	var done := []
	if finished():
		return done
	_read_state(state, residents)
	_add("step_time", seconds)
	while not finished() and _reached(steps[index].when):
		done.append(steps[index].id)
		index += 1
		progress.erase("step_time")
	return done


## der text des schritts; `label` macht aus einer aktion (z. b. "build") den tastennamen.
func text(label: Callable) -> String:
	if finished():
		return ""
	var names := {}
	for action: String in Bindings.DEFAULTS:
		names[action] = label.call(action)
	return TranslationServer.translate("TUT_" + str(steps[index].id)).format(names)


func to_dict() -> Dictionary:
	return {"index": index, "progress": progress.duplicate()}


## ohne eintrag im spielstand gibt es kein tutorial (alte stände, schon gespielt).
func from_dict(data: Dictionary) -> void:
	progress = {}
	if not data.has("index"):
		index = steps.size()
		return
	index = clampi(int(data.get("index", 0)), 0, steps.size())
	var saved: Variant = data.get("progress", {})
	if typeof(saved) == TYPE_DICTIONARY:
		for key: Variant in saved:
			if typeof(saved[key]) in [TYPE_INT, TYPE_FLOAT]:
				progress[str(key)] = float(saved[key])
	_last_position = Vector2.INF


func _add(key: String, amount: float) -> void:
	progress[key] = float(progress.get(key, 0.0)) + amount


func _latch(key: String, value: float) -> void:
	progress[key] = maxf(float(progress.get(key, 0.0)), value)


func _reached(needs: Dictionary) -> bool:
	for key: String in needs:
		if float(progress.get(key, 0.0)) < float(needs[key]):
			return false
	return true


func _read_state(state: RefCounted, residents: int) -> void:
	_latch("felled", state.felled.size())
	if state.inventory.count("stamm") > 0:
		progress["log_taken"] = 1.0
	_latch("residents", residents)
	for site: RefCounted in state.sites.values():
		var name := _name_of(site.building)
		if name == "":
			continue
		progress[name + "_started"] = 1.0
		if site.complete():
			progress[name + "_done"] = 1.0


func _name_of(building: String) -> String:
	match building:
		"lagerfeuer":
			return "fire"
		"blockhuette":
			return "hut"
	return ""
