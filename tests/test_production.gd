extends "res://tests/test_case.gd"

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")

const DAY := 1440.0


func _flat(_x: float, _z: float) -> float:
	return 0.0


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = _flat
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wagon_position = Vector2(-20, 0)
	return state


func _build(state: WorldState, building: String, x: float, z: float) -> int:
	var id := state.start_site(building, x, z, 0.0)
	for part in state.sites[id].parts.size():
		state.sites[id].placed[part] = true
	state.finish_site(id)
	return id


func _people(state: WorldState) -> Population:
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 7.0 * 60.0
	return people


func _hire(people: Population, order: String, at: Vector2 = Vector2.ZERO) -> RefCounted:
	var r: RefCounted = people.add_resident(at)
	eq(people.hire(r.id, order), "", "anheuern: " + order)
	return r


func _day(people: Population) -> void:
	for i in 12 * 60:
		people.advance(1.0)


func _loose(state: WorldState, good: String) -> int:
	var total := 0
	for item: Dictionary in state.items.values():
		if item.good == good:
			total += item.count
	return total


func test_sawmill_and_handcart_are_data() -> void:
	var catalog: RefCounted = Catalog.load_default()
	eq(catalog.errors.size(), 0, "fehler: %s" % "; ".join(catalog.errors))
	eq(catalog.materials("saegemuehle"), {"stein": 10, "stamm": 20, "nagelpaket": 4}, "sägemühle")
	ok(catalog.buildings.has("handkarren"), "handkarren")


func test_a_sawmill_turns_a_log_into_planks() -> void:
	var state := _state()
	var mill := _build(state, "saegemuehle", 0, 0)
	ok(not state.station_ready(mill), "ohne stamm geht nichts")
	state.inventory.add("stamm", 1)
	eq(state.supply(mill), 1, "eingelegt")
	ok(not state.produce(mill, 29.0), "noch nicht fertig")
	ok(state.produce(mill, 1.0), "nach 30 minuten")
	eq([state.sites[mill].input.count("stamm"), state.sites[mill].output.count("brett")], [0, 6], "sechs bretter")
	eq(state.collect(mill), 3, "drei passen in die hände")
	eq(state.sites[mill].output.count("brett"), 3, "rest bleibt")


func test_a_full_output_stops_the_saw() -> void:
	var state := _state()
	var mill := _build(state, "saegemuehle", 0, 0)
	state.sites[mill].input.add("stamm", 1)
	state.sites[mill].output.add("brett", 1000)
	ok(not state.station_ready(mill), "ausgang voll")
	ok(not state.produce(mill, 100.0), "kein sägen")
	eq(state.sites[mill].input.count("stamm"), 1, "stamm bleibt")


func test_stations_and_goods_lists_survive_saving() -> void:
	var state := _state()
	var mill := _build(state, "saegemuehle", 0, 0)
	var shed := _build(state, "vorratsschuppen", 10, 0)
	state.sites[mill].input.add("stamm", 2)
	state.sites[mill].output.add("brett", 5)
	state.set_accept(shed, "brett", false)
	var again := _state()
	again.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	eq([again.sites[mill].input.count("stamm"), again.sites[mill].output.count("brett")], [2, 5], "sägemühle")
	eq([again.accepts(shed, "brett"), again.accepts(shed, "stein")], [false, true], "warenliste")


func test_hiring_needs_something_to_do() -> void:
	var state := _state()
	var people := _people(state)
	var r: RefCounted = people.add_resident(Vector2.ZERO)
	eq(people.hire(r.id, "saegen"), "HIRE_NO_SAWMILL", "keine sägemühle")
	eq(people.hire(r.id, "tragen"), "HIRE_NO_STORE", "weder lager noch betrieb")
	eq(people.orders(), ["faellen", "holen", "bauen"], "angebot ohne gebäude")
	_build(state, "saegemuehle", 0, 8)
	eq(people.orders(), ["faellen", "holen", "bauen", "saegen", "tragen", "fuhrmann"], "angebot mit sägemühle")


func test_a_porter_clears_loose_goods_into_the_shed() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 10, 0)
	state.drop("brett", 9, -5.0, 0.0)
	state.drop("stein", 2, -5.0, 4.0)
	var people := _people(state)
	_hire(people, "tragen")
	_day(people)
	var store: RefCounted = state.storage_of(shed)
	eq([store.count("brett"), store.count("stein")], [9, 2], "im schuppen")
	eq(state.items.size(), 0, "nichts liegt herum")


func test_a_refused_good_stays_where_it_is() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 10, 0)
	state.set_accept(shed, "stein", false)
	state.drop("stein", 2, -5.0, 0.0)
	var people := _people(state)
	var r := _hire(people, "tragen")
	_day(people)
	eq([state.storage_of(shed).count("stein"), _loose(state, "stein"), r.carried], [0, 2, 0], "liegt noch")


func test_sawyer_and_porter_run_the_plank_chain() -> void:
	var state := _state()
	var mill := _build(state, "saegemuehle", 0, 0)
	var shed := _build(state, "vorratsschuppen", 12, 0)
	state.drop("stamm", 6, -8.0, 0.0)
	var people := _people(state)
	_hire(people, "saegen")
	_hire(people, "tragen", Vector2(2, 3))
	_day(people)
	var planks: int = state.storage_of(shed).count("brett") + state.sites[mill].output.count("brett")
	eq(planks, 36, "aus sechs stämmen")
	ok(state.storage_of(shed).count("brett") >= 24, "erst %d im schuppen" % state.storage_of(shed).count("brett"))


func test_the_sawyer_fetches_logs_alone() -> void:
	var state := _state()
	var mill := _build(state, "saegemuehle", 0, 0)
	state.drop("stamm", 2, -6.0, 0.0)
	var people := _people(state)
	_hire(people, "saegen")
	_day(people)
	eq(state.sites[mill].output.count("brett"), 12, "zwölf bretter")


func test_builders_material_can_come_from_the_shed_but_not_more() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 12, 0)
	state.storage_of(shed).add("stamm", 8)
	var fire := state.start_site("lagerfeuer", -6.0, 0.0, 0.0)
	var people := _people(state)
	_hire(people, "holen")
	_hire(people, "holen", Vector2(1, 1))
	_day(people)
	eq(state.sites[fire].pile.get("stamm", 0), 2, "genau zwei")
	eq(state.storage_of(shed).count("stamm"), 6, "rest im schuppen")


func test_a_handcart_carries_more_and_is_free_again_at_night() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 14, 0)
	var cart := _build(state, "handkarren", 2, 4)
	state.drop("brett", 36, -8.0, 0.0)
	var people := _people(state)
	var r := _hire(people, "tragen")
	var most := 0
	for i in 12 * 60:
		people.advance(1.0)
		most = maxi(most, r.carried)
		if r.order == "" and i > 60:
			break
	eq(most, 18, "150 kg je fuhre")
	for i in 2 * 60:
		people.advance(1.0)
	eq(state.storage_of(shed).count("brett"), 36, "alles geholt")
	eq([r.cart, state.sites[cart].in_use], [-1, false], "karren frei")


func test_a_vanishing_source_does_not_stall_the_porter() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 10, 0)
	state.drop("brett", 3, -30.0, 0.0)
	var people := _people(state)
	var r := _hire(people, "tragen")
	for i in 70:
		people.advance(1.0)
	for id: int in state.items.keys():
		state.take_item(id, 99)
	state.drop("stein", 1, -4.0, 0.0)
	_day(people)
	eq(state.storage_of(shed).count("stein"), 1, "nimmt den nächsten auftrag")
	eq(r.carried, 0, "leere hände")


func test_a_porter_skips_goods_that_have_no_place_even_among_many_items() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 14, 0)
	state.set_accept(shed, "stamm", false)
	# viele stämme liegen näher als das eine brett, aber sie haben keinen platz
	for i in 300:
		state.drop("stamm", 1, -6.0 + (i % 10) * 0.5, -3.0 + (i / 10) * 0.2)
	state.drop("brett", 1, -30.0, 0.0)
	var people := _people(state)
	_hire(people, "tragen")
	for i in 120:
		people.advance(1.0)
	eq(state.storage_of(shed).count("brett"), 1, "das brett kommt ins lager")
	eq(state.storage_of(shed).count("stamm"), 0, "stämme bleiben liegen")
	var loose := 0
	for item: Dictionary in state.items.values():
		loose += int(item.count) if item.good == "stamm" else 0
	eq(loose, 300, "alle stämme noch da")


func test_the_overview_counts_goods_everywhere() -> void:
	var state := _state()
	var mill := _build(state, "saegemuehle", 0, 0)
	var shed := _build(state, "vorratsschuppen", 12, 0)
	state.storage_of(shed).add("brett", 4)
	state.sites[mill].output.add("brett", 6)
	state.drop("brett", 2, -5.0, 0.0)
	state.inventory.add("brett", 1)
	var all: Dictionary = state.goods_overview()
	eq(all.brett, {"lager": 4, "betrieb": 6, "boden": 2, "hand": 1}, "bretter")


func test_saving_in_the_middle_of_a_delivery_loses_nothing() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 14, 0)
	var cart := _build(state, "handkarren", 2, 4)
	state.drop("brett", 36, -8.0, 0.0)
	var people := _people(state)
	var r := _hire(people, "tragen")
	for i in 120:
		people.advance(1.0)
		if r.carrying != "" and r.cart >= 0:
			break
	eq([r.carried, state.sites[cart].in_use], [18, true], "unterwegs mit karren")
	var again := _state()
	again.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	var others := Population.new(again, Population.load_data(), 7)
	others.from_dict(JSON.parse_string(JSON.stringify(people.to_dict())))
	eq(again.sites[cart].in_use, true, "karren ist weiter unterwegs")
	_day(others)
	eq([again.storage_of(shed).count("brett"), _loose(again, "brett")], [36, 0], "alles im schuppen")
	eq(again.sites[cart].in_use, false, "karren zurück")
