extends "res://tests/test_case.gd"
## spieltexte folgen der deutschen rechtschreibung (vorgabe des auftraggebers).

const InputBindings = preload("res://core/input_bindings.gd")

const NOUNS := ["anzeigen", "auflösung", "baum", "bauplan", "bauplatz", "bett", "brett", "brettern", "einstellungen", "fels", "inventar", "karte", "körper", "kutschbock", "lager", "last", "leistung", "maus", "mausrad", "maustaste", "menü", "minuten", "platz", "rand", "schatten", "schulter", "sichtfeld", "speicherstand", "spiel", "stamm", "stein", "tag", "taste", "tasten", "teil", "teile", "version", "vollbild", "wagen", "wasser", "weg", "werkzeug", "zelt"]


func _texts() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/texte_de.json"))


func _words(text: String) -> PackedStringArray:
	var regex := RegEx.create_from_string("[A-Za-zÄÖÜäöüß]+")
	var words: PackedStringArray = []
	for found in regex.search_all(text):
		words.append(found.get_string())
	return words


func test_texts_start_with_a_capital() -> void:
	var wrong: Array[String] = []
	for key: String in _texts():
		var first: String = _texts()[key].left(1)
		if first != first.to_upper():
			wrong.append(key)
	eq(wrong, [] as Array[String], "klein am anfang")


func test_nouns_are_capitalised() -> void:
	var wrong: Array[String] = []
	for key: String in _texts():
		for word in _words(_texts()[key]):
			if word in NOUNS:
				wrong.append("%s: %s" % [key, word])
	eq(wrong, [] as Array[String], "nomen klein geschrieben")


func test_sharp_s_is_used() -> void:
	var all := " ".join(PackedStringArray(_texts().values())).to_lower()
	for word: String in ["grösse", "gross", "schliess", "ausser", "heiss", "strasse", "fuss"]:
		ok(not word in all, "mit ß schreiben: " + word)


func test_key_names_are_capitalised() -> void:
	var bindings := InputBindings.new()
	eq([bindings.label("interact"), bindings.label("jog"), bindings.label("jump"), bindings.label("use")], ["E", "Umschalt", "Leertaste", "Maustaste 1"], "tastennamen")
