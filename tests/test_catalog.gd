extends "res://tests/test_case.gd"

const Catalog = preload("res://sim/catalog.gd")


func test_shipped_data_loads_without_errors() -> void:
	var c := Catalog.load_default()
	eq(c.errors, PackedStringArray(), "fehler")


func test_materials_match_the_design() -> void:
	var c := Catalog.load_default()
	eq(c.materials("blockhuette"), {"stamm": 24}, "blockhütte")
	eq(c.materials("brunnen"), {"stein": 10, "brett": 4}, "brunnen")
	eq(c.materials("vorratsschuppen"), {"stamm": 10, "brett": 10}, "schuppen")
	eq(c.materials("lagerfeuer"), {"stamm": 2}, "feuer")
	near(c.minutes_per_part("blockhuette"), 15.0, 0.001, "minuten je stamm")


func test_unknown_good_and_tool_are_named() -> void:
	var c := Catalog.new(
		{"goods": [{"id": "stamm", "kg": 1, "max": 1}]},
		{"jobs": [{"id": "x", "tool": "zauberstab", "minutes": 1, "outputs": {"gold": 1}}], "tools": ["axt"], "start_wagon": {}},
		{"buildings": [{"id": "y", "size": [1, 1], "minutes": 1, "parts": [{"good": "lehm", "layer": 1, "boxes": []}]}]})
	var all := "\n".join(c.errors)
	ok("zauberstab" in all, "werkzeug nicht genannt: " + all)
	ok("gold" in all, "ausgabe nicht genannt: " + all)
	ok("lehm" in all, "bauteil nicht genannt: " + all)


func test_every_id_has_a_german_text() -> void:
	const Texts = preload("res://core/texts.gd")
	Texts.install("res://data/texte_de.json", "de")
	var c := Catalog.load_default()
	for id: String in c.goods:
		ok(tr_key("GOOD_" + id), "text fehlt: GOOD_" + id)
	for id: String in c.buildings:
		ok(tr_key("BUILDING_" + id), "text fehlt: BUILDING_" + id)
	for id: String in c.tools:
		ok(tr_key("TOOL_" + id), "text fehlt: TOOL_" + id)


func tr_key(key: String) -> bool:
	return str(TranslationServer.translate(key)) != key
