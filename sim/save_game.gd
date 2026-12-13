extends RefCounted
## speicherstände als json mit versionsnummer.

const VERSION := 1
const AUTO_SLOTS := 3
const MANUAL_SLOTS := 10
const STATE_KEYS := ["money", "tools", "day", "next_id", "inventory", "wagon", "wagon_x", "wagon_z", "wagon_yaw", "felled", "rock_taken", "items", "sites", "progress", "needs"]


static func path(folder: String, slot: String) -> String:
	return "%s/%s.json" % [folder, slot]


## schreibt erst in eine zweite datei, damit ein absturz den alten stand nicht zerstört.
static func write(folder: String, slot: String, data: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(folder)
	var full := data.duplicate()
	full["version"] = VERSION
	var temporary := path(folder, slot) + ".neu"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(full, "", true, true))
	file.close()
	return DirAccess.rename_absolute(temporary, path(folder, slot))


## {"error": "" oder textschlüssel, "data": inhalt}
static func read(folder: String, slot: String) -> Dictionary:
	if not FileAccess.file_exists(path(folder, slot)):
		return {"error": "LOAD_MISSING", "data": {}}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path(folder, slot))) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {"error": "LOAD_BROKEN", "data": {}}
	var data: Dictionary = json.data
	if int(data.get("version", 0)) > VERSION:
		return {"error": "LOAD_VERSION", "data": {}}
	if typeof(data.get("state")) != TYPE_DICTIONARY or typeof(data.get("player")) != TYPE_DICTIONARY or not data.has("clock"):
		return {"error": "LOAD_BROKEN", "data": {}}
	for key: String in STATE_KEYS:
		if not data.state.has(key):
			return {"error": "LOAD_BROKEN", "data": {}}
	if not data.player.has_all(["x", "y", "z", "yaw", "pitch", "stamina"]):
		return {"error": "LOAD_BROKEN", "data": {}}
	return {"error": "", "data": data}


## kurze beschreibung für die liste im menü, leer wenn nichts da ist.
static func describe(folder: String, slot: String) -> Dictionary:
	var result := read(folder, slot)
	if result.error != "":
		return {}
	return {"clock": float(result.data.clock), "money": float(result.data.state.money)}


## die nächste automatische datei: erst leere, sonst die älteste.
static func next_auto_slot(folder: String) -> String:
	var oldest := "auto1"
	var oldest_time := 0
	for i in range(1, AUTO_SLOTS + 1):
		var slot := "auto%d" % i
		var result := read(folder, slot)
		if result.error != "":
			return slot
		var when := int(float(result.data.clock))
		if i == 1 or when < oldest_time:
			oldest = slot
			oldest_time = when
	return oldest
