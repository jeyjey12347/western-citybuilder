extends "res://tests/test_case.gd"
## tutorial am spielanfang: kurze ziele in fester reihenfolge, fortschritt aus dem spiel (design 9.13).

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Tutorial = preload("res://sim/tutorial.gd")
const Bindings = preload("res://core/input_bindings.gd")

const ORDER := ["move", "jog", "wagon", "eat", "tools", "fell", "carry", "fire", "fire_build", "top_view", "hut", "hut_build", "sleep", "people", "end"]


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	return state


func _tutorial() -> Tutorial:
	var tutorial := Tutorial.load_default()
	eq(tutorial.errors.size(), 0, "daten ohne fehler: %s" % [tutorial.errors])
	return tutorial


func _step(tutorial: Tutorial, state: WorldState, seconds: float = 0.1, residents: int = 0) -> Array:
	return tutorial.update(state, residents, seconds)


func test_the_steps_come_in_the_planned_order() -> void:
	var ids: Array = _tutorial().steps.map(func(s: Dictionary) -> String: return s.id)
	eq(ids, ORDER, "reihenfolge")


func test_every_step_has_a_german_text_without_loose_placeholders() -> void:
	var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/texte_de.json"))
	var actions := Bindings.DEFAULTS.keys()
	for step: Dictionary in _tutorial().steps:
		var key: String = "TUT_" + step.id
		ok(texts.has(key), "text %s fehlt" % key)
		var left: String = texts.get(key, "")
		for action: String in actions:
			left = left.replace("{" + action + "}", "")
		ok(not left.contains("{"), "%s hat unbekannte platzhalter: %s" % [key, left])
	for key: String in ["TUT_TITLE", "TUT_DONE", "TUT_STEP", "SET_TUTORIAL", "TEST_tutorial"]:
		ok(texts.has(key), "text %s fehlt" % key)


func test_the_text_shows_the_keys_the_player_really_uses() -> void:
	var tutorial := _tutorial()
	var shown := tutorial.text(func(action: String) -> String: return "<" + action + ">")
	ok(shown.contains("<move_forward>") and shown.contains("<move_left>"), "erster schritt nennt die gehen-tasten: %s" % shown)
	ok(not shown.contains("{"), "nichts bleibt offen")


func test_nothing_happens_without_progress() -> void:
	var tutorial := _tutorial()
	var state := _state()
	eq(_step(tutorial, state), [], "nichts geschafft")
	eq(tutorial.current().id, "move", "erster schritt")
	ok(not tutorial.finished(), "läuft")


func test_walking_and_looking_around_finishes_the_first_step() -> void:
	var tutorial := _tutorial()
	var state := _state()
	for i in 20:
		tutorial.observe_player(Vector2(i, 0.0), float(i) * 0.1, "gehen")
	var done := _step(tutorial, state)
	eq(done, ["move"], "gelaufen und umgesehen")
	eq(tutorial.current().id, "jog", "weiter zum joggen")


func test_walking_alone_is_not_enough() -> void:
	var tutorial := _tutorial()
	for i in 20:
		tutorial.observe_player(Vector2(i, 0.0), 0.0, "gehen")
	eq(_step(tutorial, _state()), [], "man soll sich auch umsehen")


func test_a_jump_to_another_place_does_not_count_as_walking() -> void:
	var tutorial := _tutorial()
	tutorial.observe_player(Vector2.ZERO, 0.0, "gehen")
	tutorial.observe_player(Vector2(500.0, 0.0), 3.0, "gehen")
	eq(tutorial.progress.get("walked", 0.0), 0.0, "laden oder fahren zählt nicht")


func test_jogging_counts_when_the_gait_changes() -> void:
	var tutorial := _tutorial()
	tutorial.index = ORDER.find("jog")
	tutorial.observe_player(Vector2.ZERO, 0.0, "gehen")
	eq(_step(tutorial, _state()), [], "noch gegangen")
	tutorial.observe_player(Vector2(1, 0), 0.0, "joggen")
	eq(_step(tutorial, _state()), ["jog"], "gejoggt")


func test_events_finish_their_steps() -> void:
	var tutorial := _tutorial()
	var state := _state()
	tutorial.index = ORDER.find("wagon")
	eq(_step(tutorial, state), [], "wagen noch zu")
	tutorial.note("wagon")
	eq(_step(tutorial, state), ["wagon"], "wagen geöffnet")
	tutorial.note("ate")
	eq(_step(tutorial, state), ["eat"], "gegessen")


func test_felling_a_tree_and_carrying_the_log() -> void:
	var tutorial := _tutorial()
	var state := _state()
	state.trees = [Vector2(5, 5), Vector2(9, 9)]
	tutorial.index = ORDER.find("fell")
	eq(_step(tutorial, state), [], "kein baum gefällt")
	state.felled[0] = 0.0
	eq(_step(tutorial, state), ["fell"], "baum liegt")
	eq(_step(tutorial, state), [], "stamm noch nicht aufgehoben")
	state.inventory.add("stamm", 1)
	eq(_step(tutorial, state), ["carry"], "stamm getragen")


func test_a_new_tree_growing_back_does_not_undo_progress() -> void:
	var tutorial := _tutorial()
	var state := _state()
	state.trees = [Vector2(5, 5)]
	tutorial.index = ORDER.find("fell")
	state.felled[0] = 0.0
	_step(tutorial, state)
	state.felled.clear()
	ok(tutorial.index > ORDER.find("fell"), "bleibt erledigt")


func test_building_the_fire_has_two_steps() -> void:
	var tutorial := _tutorial()
	var state := _state()
	tutorial.index = ORDER.find("fire")
	eq(_step(tutorial, state), [], "noch kein feuer geplant")
	var id: int = state.start_site("lagerfeuer", 10.0, 10.0, 0.0)
	eq(_step(tutorial, state), ["fire"], "baustelle steht")
	state.finish_site(id)
	eq(_step(tutorial, state), ["fire_build"], "feuer fertig")


func test_the_hut_has_two_steps_and_a_finished_one_skips_ahead() -> void:
	var tutorial := _tutorial()
	var state := _state()
	tutorial.index = ORDER.find("hut")
	var id: int = state.start_site("blockhuette", 10.0, 10.0, 0.0)
	state.finish_site(id)
	var done := _step(tutorial, state)
	eq(done, ["hut", "hut_build"], "wer schon fertig hat, überspringt beide")
	eq(tutorial.current().id, "sleep", "weiter")


func test_people_arriving_and_talking() -> void:
	var tutorial := _tutorial()
	var state := _state()
	tutorial.index = ORDER.find("people")
	eq(_step(tutorial, state, 0.1, 0), [], "noch niemand da")
	tutorial.note("talked")
	eq(_step(tutorial, state, 0.1, 0), [], "es muss auch jemand da sein")
	eq(_step(tutorial, state, 0.1, 2), ["people"], "gesprochen")


func test_the_last_step_stays_a_while_and_then_ends_the_tutorial() -> void:
	var tutorial := _tutorial()
	var state := _state()
	tutorial.index = ORDER.find("end")
	eq(_step(tutorial, state, 3.0), [], "wird gelesen")
	ok(not tutorial.finished(), "noch da")
	eq(_step(tutorial, state, 30.0), ["end"], "zeit vorbei")
	ok(tutorial.finished(), "tutorial zu ende")
	eq(tutorial.current(), {}, "kein schritt mehr")
	eq(_step(tutorial, state, 1.0), [], "danach ruhe")


func test_the_time_in_a_step_starts_again_for_the_next_one() -> void:
	var tutorial := _tutorial()
	var state := _state()
	tutorial.index = ORDER.find("people")
	_step(tutorial, state, 50.0)
	tutorial.note("talked")
	_step(tutorial, state, 0.1, 2)
	eq(tutorial.current().id, "end", "letzter schritt")
	eq(_step(tutorial, state, 3.0), [], "die zeit aus dem vorigen schritt zählt nicht")


func test_progress_is_saved_and_loaded() -> void:
	var tutorial := _tutorial()
	tutorial.index = ORDER.find("fire")
	tutorial.note("wagon")
	var copy := _tutorial()
	copy.from_dict(tutorial.to_dict())
	eq(copy.index, ORDER.find("fire"), "schritt gespeichert")
	ok(copy.progress.get("wagon", 0.0) > 0.0, "ereignisse gespeichert")


func test_old_saves_have_no_tutorial() -> void:
	var tutorial := _tutorial()
	tutorial.from_dict({})
	ok(tutorial.finished(), "alte spielstände bekommen kein tutorial")


func test_garbage_in_a_save_is_ignored() -> void:
	var tutorial := _tutorial()
	tutorial.from_dict({"index": 999, "progress": "kaputt"})
	ok(tutorial.finished(), "zu große nummer: fertig")
	tutorial.from_dict({"index": -3, "progress": {"walked": "x"}})
	eq(tutorial.index, 0, "negative nummer: von vorn")
	eq(float(tutorial.progress.get("walked", 0.0)), 0.0, "text statt zahl wird verworfen")


func test_restart_goes_back_to_the_first_step() -> void:
	var tutorial := _tutorial()
	tutorial.index = 5
	tutorial.note("ate")
	tutorial.restart()
	eq(tutorial.index, 0, "von vorn")
	eq(tutorial.progress.size(), 0, "nichts bleibt hängen")


func test_the_progress_share_is_shown_as_steps() -> void:
	var tutorial := _tutorial()
	tutorial.index = 3
	eq(tutorial.step_number(), 4, "schritt 4")
	eq(tutorial.total(), ORDER.size(), "von allen")
