extends "res://tests/test_case.gd"

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")

## tage je jahreszeit
const SEASON := 15


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	# hier zählen die regeln ohne wetter; was es anrichtet, prüft test_hardship.gd
	state.weather.still = true
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = [Vector2(40, 40)]
	state.wagon_position = Vector2(-30, 0)
	return state


func _build(state: WorldState, building: String, x: float, z: float) -> int:
	var id := state.start_site(building, x, z, 0.0)
	state.finish_site(id)
	return id


func _people(state: WorldState) -> Population:
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 7.0 * 60.0
	return people


func _day(people: Population) -> void:
	for i in 12 * 60:
		people.advance(1.0)


func _work(state: WorldState, field: int) -> String:
	var task := state.field_task(field)
	var guard := 0
	while state.field_task(field) == task and task != "" and guard < 1000:
		state.work_field(field, 10.0)
		guard += 1
	return task


func test_new_goods_and_buildings_are_data() -> void:
	var catalog: RefCounted = Catalog.load_default()
	eq(catalog.errors.size(), 0, "fehler: %s" % "; ".join(catalog.errors))
	for good: String in ["getreide", "mehl", "brot", "gemuese", "roheisen", "kohle", "werkzeug", "moebel"]:
		ok(catalog.goods.has(good), good)
	eq(catalog.materials("muehle"), {"stein": 20, "stamm": 20, "brett": 30}, "mühle")
	eq(catalog.materials("baeckerei"), {"stein": 20, "brett": 30}, "bäckerei")
	eq(catalog.materials("steinbruch"), {"stamm": 10}, "steinbruch")
	eq(catalog.materials("schmiede"), {"stein": 20, "brett": 20, "nagelpaket": 3}, "schmiede")
	eq(catalog.materials("schreinerei"), {"stamm": 16, "brett": 40, "nagelpaket": 3}, "schreinerei")
	eq(catalog.materials("feld"), {}, "feld")


func test_mill_and_bakery_turn_grain_into_bread() -> void:
	var state := _state()
	var mill := _build(state, "muehle", 0, 0)
	var bakery := _build(state, "baeckerei", 14, 0)
	state.inventory.add("getreide", 1)
	eq(state.supply(mill), 1, "getreide eingelegt")
	ok(state.produce(mill, 30.0), "gemahlen")
	state.collect(mill)
	eq(state.inventory.count("mehl"), 1, "mehl")
	state.supply(bakery)
	ok(state.produce(bakery, 60.0), "gebacken")
	eq(state.sites[bakery].output.count("brot"), 13, "dreizehn brote aus zehn kilo mehl")


func test_a_quarry_needs_a_rock_nearby() -> void:
	var state := _state()
	eq(state.placement_problem("steinbruch", 0, 0, 0.0), "PLACE_NEEDS_ROCK", "ohne fels")
	eq(state.placement_problem("steinbruch", 33, 40, 0.0), "", "am fels")
	var quarry := _build(state, "steinbruch", 33, 40)
	ok(state.produce(quarry, 30.0), "ohne rohstoff")
	eq(state.sites[quarry].output.count("stein"), 1, "ein stein")


func test_the_smithy_has_two_recipes() -> void:
	var state := _state()
	var smithy := _build(state, "schmiede", 0, 0)
	eq(state.station_inputs(smithy), {"roheisen": 1, "kohle": 1}, "nägel")
	state.set_recipe(smithy, "werkzeug_schmieden")
	eq(state.station_inputs(smithy), {"roheisen": 1, "kohle": 2}, "werkzeug")
	state.sites[smithy].input.add("roheisen", 1)
	state.sites[smithy].input.add("kohle", 2)
	ok(state.produce(smithy, 150.0), "geschmiedet")
	eq(state.sites[smithy].output.count("werkzeug"), 1, "ein werkzeug")


func test_a_new_tool_repairs_the_worst_one() -> void:
	var state := _state()
	state.tools.axt = 10.0
	state.tools.saege = 60.0
	eq(state.repair(), "", "ohne werkzeug")
	state.inventory.add("werkzeug", 1)
	eq(state.repair(), "axt", "die schlechteste")
	eq([state.tools.axt, state.inventory.count("werkzeug")], [100.0, 0], "wie neu")


func test_the_wagon_carries_iron_and_coal_also_for_old_saves() -> void:
	var state := _state()
	ok(state.wagon_storage.count("roheisen") > 0 and state.wagon_storage.count("kohle") > 0, "neues spiel")
	var old: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	old.erase("supplies")
	old.wagon = {"verpflegung": 10}
	var again := _state()
	again.from_dict(old)
	eq([again.wagon_storage.count("roheisen"), again.wagon_storage.count("verpflegung")], [6, 10], "nachgeliefert")
	var third := _state()
	third.from_dict(JSON.parse_string(JSON.stringify(again.to_dict())))
	eq(third.wagon_storage.count("roheisen"), 6, "nur einmal")


func test_a_field_goes_through_the_year() -> void:
	var state := _state()
	var field := _build(state, "feld", 0, 0)
	eq(state.field_task(field), "pfluegen", "frühling")
	_work(state, field)
	eq(state.field_task(field), "", "ohne saatgut wird nicht gesät")
	state.inventory.add("saatgut", 1)
	eq(state.supply(field), 1, "saatgut eingelegt")
	eq(_work(state, field), "saeen", "säen")
	eq(_work(state, field), "pflegen", "pflegen")
	eq(state.field_task(field), "", "nun wächst es")
	state.new_day(2 * SEASON)
	eq(state.field_task(field), "ernten", "herbst")
	_work(state, field)
	eq([state.sites[field].output.count("getreide"), state.sites[field].output.count("saatgut")], [8, 1], "ernte")


func test_an_untended_field_yields_half_and_an_unharvested_one_nothing() -> void:
	var state := _state()
	var field := _build(state, "feld", 0, 0)
	state.sites[field].field.crop = "gemuese"
	_work(state, field)
	state.sites[field].input.add("saatgut", 1)
	_work(state, field)
	state.new_day(2 * SEASON)
	_work(state, field)
	eq(state.sites[field].output.count("gemuese"), 4, "halbe ernte")
	var other := _build(state, "feld", 30, 0)
	state.new_day(4 * SEASON)
	_work(state, other)
	state.sites[other].input.add("saatgut", 1)
	_work(state, other)
	state.new_day(7 * SEASON)
	eq([state.field_task(other), state.sites[other].output.count("getreide")], ["", 0], "verfault")


func test_perishable_goods_spoil_and_faster_outside() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 0, 0)
	state.storage_of(shed).add("brot", 30)
	state.storage_of(shed).add("getreide", 8)
	state.storage_of(shed).add("brett", 5)
	var item := state.drop("brot", 30, 10.0, 0.0)
	state.new_day(1)
	eq([state.storage_of(shed).count("brot"), state.items[item].count], [30, 30], "am ersten tag ist alles frisch")
	state.new_day(2)
	eq(state.storage_of(shed).count("brot"), 30, "brot hält drei tage")
	ok(not state.items.has(item), "draußen ist es nach zwei tagen weg")
	state.new_day(3)
	eq(state.storage_of(shed).count("brot"), 0, "nach drei tagen verdorben")
	eq([state.storage_of(shed).count("getreide"), state.storage_of(shed).count("brett")], [8, 5], "hält")


func test_old_food_is_eaten_first_and_new_food_stays_fresh() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 0, 0)
	var store: RefCounted = state.storage_of(shed)
	store.add("brot", 8)
	state.new_day(2)
	store.add("brot", 8)
	for i in 5:
		eq(state.take_meal(), "brot")
	state.new_day(3)
	eq(store.count("brot"), 8, "die drei alten sind weg, die neuen noch da")


func test_what_spoils_first_is_eaten_first() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 0, 0)
	var store: RefCounted = state.storage_of(shed)
	store.add("verpflegung", 2)
	store.add("gemuese", 2)
	state.new_day(6)
	store.add("brot", 2)
	eq(state.take_meal(), "gemuese", "gemüse hat nur noch zwei tage, brot drei")


func test_spoilage_is_saved() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 0, 0)
	state.storage_of(shed).add("brot", 8)
	state.new_day(2)
	var loaded := _state()
	loaded.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	loaded.new_day(3)
	eq(loaded.storage_of(shed).count("brot"), 0, "alter bleibt alt")


func test_farmers_plough_sow_and_tend_with_seed_from_the_shed() -> void:
	var state := _state()
	var field := _build(state, "feld", 0, 0)
	var shed := _build(state, "vorratsschuppen", 20, 0)
	state.storage_of(shed).add("saatgut", 1)
	var people := _people(state)
	ok("feld" in people.orders(), "feldarbeit im angebot")
	for i in 3:
		var r: RefCounted = people.add_resident(Vector2(5 + i, 12))
		eq(people.hire(r.id, "feld"), "", "angeheuert")
	_day(people)
	eq(state.sites[field].field.stage, "gesaet", "gesät")
	eq(state.storage_of(shed).count("saatgut"), 0, "saatgut verbraucht")


func test_field_work_takes_as_long_as_wished() -> void:
	# bei 24 minuten je tag ist eine spielminute eine sekunde
	var jobs: Dictionary = _state().catalog.jobs
	eq([jobs.pfluegen.minutes, jobs.pflegen.minutes, jobs.ernten.minutes], [210.0, 210.0, 300.0])
	eq(jobs.saeen.minutes, 150.0, "säen bleibt")


func test_fresh_goods_do_not_inherit_the_age_of_goods_long_gone() -> void:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.wagon_position = Vector2(60, 60)
	var id := state.start_site("vorratsschuppen", 0.0, 0.0, 0.0)
	state.finish_site(id)
	var store: RefCounted = state.storage_of(id)
	store.add("frischfleisch", 5)
	state.new_day(1)
	store.remove("frischfleisch", 5)
	state.new_day(4)
	store.add("frischfleisch", 5)
	state.new_day(5)
	eq(store.count("frischfleisch"), 5, "frisches fleisch hält zwei tage, auch wenn früher schon welches da lag")
	state.new_day(6)
	eq(store.count("frischfleisch"), 0, "danach ist es verdorben")


func test_emptied_and_refilled_on_the_same_day_counts_as_fresh() -> void:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.wagon_position = Vector2(60, 60)
	var id := state.start_site("vorratsschuppen", 0.0, 0.0, 0.0)
	state.finish_site(id)
	var store: RefCounted = state.storage_of(id)
	store.add("frischfleisch", 5)
	state.new_day(1)
	store.remove("frischfleisch", 5)
	store.add("frischfleisch", 5)
	state.new_day(2)
	eq(store.count("frischfleisch"), 5, "die neue lieferung ist frisch")
	state.new_day(3)
	eq(store.count("frischfleisch"), 0, "und hält ihre zwei tage")
