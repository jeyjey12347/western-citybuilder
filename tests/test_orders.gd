extends "res://tests/test_case.gd"

const Talk = preload("res://sim/talk.gd")
const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = [Vector2(12, 0), Vector2(16, 6), Vector2(18, -4), Vector2(20, 8)]
	state.rocks = []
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


## läuft bis zur angegebenen stunde an tag `day`.
func _until(people: Population, day: int, hour: float) -> void:
	while people.total_minutes < day * 1440.0 + hour * 60.0:
		people.advance(1.0)


func test_a_standing_order_starts_again_every_workday() -> void:
	var state := _state()
	var people := _people(state)
	var r: RefCounted = people.add_resident(Vector2.ZERO)
	people.hire(r.id, "faellen")
	people.set_standing(r.id, true)
	_until(people, 0, 20.0)
	eq([r.order, state.money], ["", 178.52], "feierabend, bezahlt")
	_until(people, 1, 10.0)
	eq(r.order, "faellen", "am nächsten tag wieder")
	_until(people, 6, 10.0)
	eq(r.order, "", "sonntag frei")
	people.set_standing(r.id, false)
	_until(people, 8, 10.0)
	eq(r.order, "", "abbestellt")


func test_without_money_only_the_fed_keep_working() -> void:
	var state := _state()
	state.money = 0
	var shed := _build(state, "vorratsschuppen", 0, 8)
	var people := _people(state)
	var hungry: RefCounted = people.add_resident(Vector2.ZERO)
	people.hire(hungry.id, "faellen")
	people.set_standing(hungry.id, true)
	_until(people, 0, 20.0)
	ok(hungry.opinion < 0, "nicht bezahlt")
	_until(people, 1, 10.0)
	eq(hungry.order, "", "arbeitet nicht umsonst")
	state.storage_of(shed).add("gemuese", 2)
	var opinion: int = hungry.opinion
	_until(people, 2, 10.0)
	eq(hungry.order, "faellen", "arbeitet für kost")
	_until(people, 2, 20.0)
	eq(hungry.opinion, opinion, "kein ärger")


func test_residents_eat_from_the_stores_but_not_from_the_wagon() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 0, 8)
	var people := _people(state)
	var r: RefCounted = people.add_resident(Vector2.ZERO)
	var wagon: int = state.wagon_storage.count("verpflegung")
	_until(people, 1, 9.0)
	eq(people.satisfaction_parts(r).nahrung, 50.0, "selbst versorgt")
	eq(state.wagon_storage.count("verpflegung"), wagon, "wagen bleibt voll")
	state.storage_of(shed).add("brot", 3)
	_until(people, 2, 9.0)
	ok(people.satisfaction_parts(r).nahrung >= 80.0, "satt: %.0f" % people.satisfaction_parts(r).nahrung)
	eq(state.storage_of(shed).count("brot"), 2, "ein brot reicht zwei tage")
	_until(people, 3, 9.0)
	eq(state.storage_of(shed).count("brot"), 2, "zweiter tag vom selben brot")


func test_a_stock_target_stops_the_sawyer() -> void:
	var state := _state()
	var mill := _build(state, "saegemuehle", 0, 0)
	state.drop("stamm", 6, -6.0, 0.0)
	state.set_target("brett", 12)
	var people := _people(state)
	var r: RefCounted = people.add_resident(Vector2.ZERO)
	people.hire(r.id, "saegen")
	_until(people, 0, 17.0)
	eq(state.sites[mill].output.count("brett"), 12, "beim ziel ist schluss")
	ok(state.paused(mill), "mühle ruht")


func test_a_stock_target_stops_the_fellers() -> void:
	var state := _state()
	state.set_target("stamm", 2)
	var people := _people(state)
	var r: RefCounted = people.add_resident(Vector2.ZERO)
	people.hire(r.id, "faellen")
	_until(people, 0, 17.0)
	eq(state.felled.size(), 1, "ein baum gibt zwei stämme")


func test_the_smithy_switches_to_what_is_still_missing() -> void:
	var state := _state()
	var smithy := _build(state, "schmiede", 0, 0)
	state.set_target("nagelpaket", 10)
	eq(state.recipe(smithy).job, "naegel_schmieden", "nägel fehlen")
	state.sites[smithy].output.add("nagelpaket", 10)
	eq(state.recipe(smithy).job, "werkzeug_schmieden", "jetzt werkzeug")
	state.set_target("werkzeug", 1)
	state.sites[smithy].output.add("werkzeug", 1)
	ok(state.paused(smithy), "alles da")


func test_orders_targets_and_fields_survive_saving() -> void:
	var state := _state()
	var field := _build(state, "feld", 0, 0)
	var smithy := _build(state, "schmiede", 30, 0)
	state.set_target("brot", 20)
	state.set_recipe(smithy, "werkzeug_schmieden")
	state.sites[field].field.stage = "gesaet"
	state.sites[field].field.care = true
	var people := _people(state)
	var r: RefCounted = people.add_resident(Vector2.ZERO)
	people.hire(r.id, "feld")
	people.set_standing(r.id, true)
	var again := _state()
	again.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	var others := Population.new(again, Population.load_data(), 7)
	others.from_dict(JSON.parse_string(JSON.stringify(people.to_dict())))
	eq(again.targets.get("brot", 0), 20, "ziel")
	eq(again.recipe(smithy).job, "werkzeug_schmieden", "rezept")
	eq([again.sites[field].field.stage, again.sites[field].field.care], ["gesaet", true], "feld")
	eq(others.residents[r.id].standing, "feld", "dauerauftrag")


func test_without_a_target_the_baker_only_bakes_for_the_day() -> void:
	var state := _state()
	var bakery := _build(state, "baeckerei", 0, 0)
	var shed := _build(state, "vorratsschuppen", 20, 0)
	var people := _people(state)
	for i in 5:
		people.add_resident(Vector2(0, 0))
	ok(not state.paused(bakery), "ohne brot wird gebacken")
	state.storage_of(shed).add("brot", 3)
	ok(state.paused(bakery), "für heute reicht es")
	state.set_target("brot", 16)
	ok(not state.paused(bakery), "ein eigenes ziel gilt stattdessen")


func test_a_hungry_person_says_so() -> void:
	var state := _state()
	var people := _people(state)
	var r := people.add_resident(Vector2(0, 0))
	people.total_minutes = 3.0 * 1440.0 + 9.0 * 60.0
	ok("knurrt" in Talk.mood(people, r, 15.0), "hunger im frühling: " + Talk.mood(people, r, 15.0))
