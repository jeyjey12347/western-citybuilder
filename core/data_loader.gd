extends RefCounted
## lädt json-dateien und prüft pflichtfelder. fehler nennen datei und feld.


static func load_dict(path: String, schema: Dictionary) -> Dictionary:
	var errors: PackedStringArray = []
	var data: Dictionary = {}
	if not FileAccess.file_exists(path):
		errors.append("%s: Datei fehlt" % path)
		return {"data": data, "errors": errors}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("%s: Kein gültiges JSON (Zeile %d: %s)" % [path, json.get_error_line(), json.get_error_message()])
		return {"data": data, "errors": errors}
	if typeof(json.data) != TYPE_DICTIONARY:
		errors.append("%s: Oberste Ebene muss ein Objekt sein" % path)
		return {"data": data, "errors": errors}
	data = json.data
	for field: String in schema:
		var wanted: int = schema[field]
		if not data.has(field):
			errors.append("%s: Feld '%s' fehlt" % [path, field])
			continue
		var actual := typeof(data[field])
		# json kennt nur kommazahlen
		if wanted == TYPE_INT and actual == TYPE_FLOAT:
			data[field] = int(data[field])
		elif actual != wanted:
			errors.append("%s: Feld '%s' hat den falschen Typ" % [path, field])
	return {"data": data, "errors": errors}
