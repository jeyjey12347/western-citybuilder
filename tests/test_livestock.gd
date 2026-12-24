extends "res://tests/test_case.gd"
## viehzucht (design 9.17): koppel, herde, futter, verluste, schlachten, scheren.

const Catalog = preload("res://sim/catalog.gd")
const MainScene = preload("res://main.tscn")
const PATH := "user://settings_livestock_test.cfg"
const WorldState = preload("res://sim/world_state.gd")


func _new() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.wagon_position = Vector2(300, 300)
	state.money = 1000.0
	return state


func _koppel(state: WorldState) -> int:
	var id := state.start_site("koppel", 0.0, 0.0, 0.0)
	state.finish_site(id)
	return id


func _herd(state: WorldState, id: int) -> Dictionary:
	return state.sites[id].herd


func test_the_catalog_knows_the_animals() -> void:
	var catalog := Catalog.load_default()
	eq(catalog.errors.size(), 0, "katalog ohne fehler: %s" % str(catalog.errors))
	ok(catalog.livestock.species.has("rind") and catalog.livestock.species.has("schaf"), "arten")
	ok(catalog.goods.has("heu"), "heu")
	eq(catalog.materials("koppel"), {"stamm": 16, "brett": 24}, "zaun aus 16 stämmen und 24 brettern")


func test_a_finished_paddock_has_an_empty_herd() -> void:
	var state := _new()
	var id := _koppel(state)
	ok(not _herd(state, id).is_empty(), "herde angelegt")
	eq(state.livestock.count(_herd(state, id), "rind"), 0, "noch keine rinder")
	eq(state.livestock.capacity(state, id), 16.0, "16 weideplätze")
	var under_construction := state.start_site("koppel", 100.0, 0.0, 0.0)
	ok(state.sites[under_construction].herd.is_empty(), "baustelle hat keine herde")


func test_buying_costs_money_and_needs_pasture() -> void:
	var state := _new()
	var id := _koppel(state)
	var before := state.money
	eq(state.livestock.buy(state, id, "rind", 2), 2, "zwei rinder")
	near(before - state.money, 2.0 * state.livestock.price(state, "rind"), 0.01, "preis")
	eq(state.livestock.buy(state, id, "rind", 40), 14, "nur noch 14 plätze")
	eq(state.livestock.buy(state, id, "schaf", 1), 0, "voll")
	eq(state.livestock.load_of(_herd(state, id)), 16.0, "last")


func test_buying_needs_money() -> void:
	var state := _new()
	var id := _koppel(state)
	state.money = 25.0
	eq(state.livestock.buy(state, id, "rind", 5), 1, "nur ein rind bezahlbar")
	near(state.money, 25.0 - state.livestock.price(state, "rind"), 0.01, "kasse")


func test_selling_pays_most_of_the_price() -> void:
	var state := _new()
	var id := _koppel(state)
	state.livestock.buy(state, id, "schaf", 10)
	var before := state.money
	eq(state.livestock.sell(state, id, "schaf", 3), 3, "drei verkauft")
	near(state.money - before, 3.0 * state.livestock.price(state, "schaf") * 0.85, 0.01, "erlös")
	eq(state.livestock.count(_herd(state, id), "schaf"), 7, "sieben übrig")
	eq(state.livestock.sell(state, id, "schaf", 99), 7, "mehr als da ist geht nicht")


func test_wool_grows_every_day_up_to_one_fleece() -> void:
	var state := _new()
	var id := _koppel(state)
	state.new_day(10)
	state.livestock.buy(state, id, "schaf", 10)
	state.new_day(29)
	near(_herd(state, id).wool, 10.0 * 0.44 * 19.0 / 60.0, 0.05, "19 tage, 19 sechzigstel vlies")
	_herd(state, id).wool = 99.0
	state.new_day(30)
	near(_herd(state, id).wool, 10.0 * 0.44, 0.01, "mehr als ein vlies wächst nicht")


func test_calves_and_lambs_are_born_in_spring() -> void:
	var state := _new()
	var id := _koppel(state)
	state.livestock.buy(state, id, "rind", 10)
	state.livestock.buy(state, id, "schaf", 10)
	state.new_day(60)
	var before := state.livestock.count(_herd(state, id), "rind")
	state.new_day(66)
	eq(state.livestock.count(_herd(state, id), "rind"), before, "vor der mitte des frühlings noch nichts")
	state.new_day(68)
	var calves := state.livestock.count(_herd(state, id), "rind") - before
	ok(calves >= 3 and calves <= 4, "etwa vier kälber (waren %d)" % calves)


func _winter(state: WorldState, id: int, hay: int) -> void:
	state.sites[id].output.add("heu", hay)
	state.new_day(44)
	state.new_day(60)


func test_an_open_winter_costs_three_percent() -> void:
	var state := _new()
	var id := _koppel(state)
	state.livestock.buy(state, id, "schaf", 80)
	state.livestock.hard_years = []
	_winter(state, id, 0)
	var left := state.livestock.count(_herd(state, id), "schaf")
	ok(left >= 76 and left <= 79, "etwa 3 %% verlust, übrig %d" % left)


func test_hay_saves_the_herd() -> void:
	var state := _new()
	var id := _koppel(state)
	state.livestock.buy(state, id, "schaf", 80)
	state.livestock.hard_years = []
	_winter(state, id, 120)
	eq(state.livestock.count(_herd(state, id), "schaf"), 80, "nichts verloren")
	ok(state.sites[id].output.count("heu") < 120, "heu wurde gefressen")
	ok(state.sites[id].output.count("heu") >= 10, "nicht alles auf einmal: %d" % state.sites[id].output.count("heu"))


func test_a_hard_winter_costs_a_third_without_hay() -> void:
	var state := _new()
	var id := _koppel(state)
	state.livestock.buy(state, id, "schaf", 80)
	state.livestock.hard_years = [1865]
	_winter(state, id, 0)
	var left := state.livestock.count(_herd(state, id), "schaf")
	ok(left >= 54 and left <= 58, "etwa 30 %% verlust, übrig %d" % left)


func test_hard_winters_are_rare_but_they_come() -> void:
	var state := _new()
	var hard := 0
	for year in range(1865, 1906):
		if state.livestock.is_hard(year):
			hard += 1
	ok(hard >= 1 and hard <= 9, "harte winter in 41 jahren: %d" % hard)


func test_too_many_animals_starve_in_autumn() -> void:
	var state := _new()
	var id := _koppel(state)
	_herd(state, id).rind = 20
	state.new_day(30)
	eq(state.livestock.count(_herd(state, id), "rind"), 16, "nur 16 haben platz")


func test_slaughter_keeps_breeding_stock() -> void:
	var state := _new()
	var id := _koppel(state)
	state.livestock.buy(state, id, "rind", 2)
	state.set_recipe(id, "rind_schlachten")
	ok(not state.station_ready(id), "mit nur zwei rindern wird nicht geschlachtet")
	state.livestock.buy(state, id, "rind", 3)
	ok(state.station_ready(id), "bei fünf schon")
	while not state.produce(id, 30.0):
		pass
	eq(state.sites[id].output.count("frischfleisch"), 15, "15 einheiten fleisch")
	eq(state.sites[id].output.count("haut"), 1, "eine haut")
	eq(state.livestock.count(_herd(state, id), "rind"), 4, "ein rind weniger")


func test_shearing_needs_wool_and_uses_it() -> void:
	var state := _new()
	var id := _koppel(state)
	state.livestock.buy(state, id, "schaf", 10)
	state.set_recipe(id, "scheren")
	ok(not state.station_ready(id), "noch keine wolle gewachsen")
	state.new_day(25)
	ok(_herd(state, id).wool >= 1.0, "wolle gewachsen")
	var before: float = _herd(state, id).wool
	ok(state.station_ready(id), "bereit")
	while not state.produce(id, 15.0):
		pass
	eq(state.sites[id].output.count("wolle"), 1, "eine einheit wolle")
	near(_herd(state, id).wool, before - 1.0, 0.01, "aus dem vlies genommen")


func test_hay_is_only_made_in_summer_and_autumn() -> void:
	var state := _new()
	var id := _koppel(state)
	state.set_recipe(id, "heu_machen")
	ok(not state.station_ready(id), "im frühling nicht")
	state.new_day(16)
	ok(state.station_ready(id), "im sommer ja")
	state.new_day(31)
	ok(state.station_ready(id), "im herbst ja")
	state.new_day(46)
	ok(not state.station_ready(id), "im winter nicht")


func test_a_residents_paddock_falls_back_to_a_job_that_can_run() -> void:
	var state := _new()
	var id := _koppel(state)
	state.livestock.buy(state, id, "rind", 6)
	state.set_recipe(id, "scheren")
	eq(state.recipe(id).job, "scheren", "dein eigener betrieb schlachtet nie von selbst")
	state.sites[id].business = {"owner": 1}
	eq(state.recipe(id).job, "rind_schlachten", "bei einem bewohner geht es mit dem nächsten auftrag weiter")


func test_the_herd_survives_saving() -> void:
	var state := _new()
	var id := _koppel(state)
	state.new_day(10)
	state.livestock.buy(state, id, "rind", 3)
	state.livestock.buy(state, id, "schaf", 12)
	state.new_day(25)
	state.sites[id].output.add("heu", 7)
	var copy := _new()
	copy.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	eq(copy.livestock.count(copy.sites[id].herd, "rind"), 3, "rinder")
	eq(copy.livestock.count(copy.sites[id].herd, "schaf"), 12, "schafe")
	near(float(copy.sites[id].herd.wool), float(_herd(state, id).wool), 0.001, "wolle")
	eq(copy.sites[id].output.count("heu"), 7, "heu")


func test_hay_goes_from_the_hands_into_the_paddock() -> void:
	var state := _new()
	var id := _koppel(state)
	var carried := state.inventory.add("heu", 3)
	ok(carried >= 1, "mindestens ein ballen getragen")
	eq(state.put_hay(id), carried, "alle getragenen ballen eingelegt")
	eq(state.livestock.hay_on_hand(state.sites[id]), carried, "heu auf dem hof")
	eq(state.inventory.count("heu"), 0, "nicht mehr in den händen")
	eq(state.put_hay(id), 0, "nichts mehr zum einlegen")


# --- fenster und ansicht ---

func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame
	await tree.process_frame


func _setup() -> Node:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var main: Node = MainScene.instantiate()
	main.settings_path = PATH
	main.save_folder = "user://saves_livestock_test"
	tree.root.add_child(main)
	await _frames(30)
	return main


func _done(main: Node) -> void:
	tree.paused = false
	Engine.max_fps = 0
	main.free()


func test_paddock_window_buys_and_sells_animals() -> void:
	var main := await _setup()
	var state: WorldState = main.state
	state.new_day(10)
	var id := _koppel(state)
	state.money = 500.0
	main._on_special({"kind": "building", "site": id})
	await _frames(3)
	ok(main.panels.is_open, "fenster offen")
	ok(main.panels._buttons.has("buy:rind"), "kaufknopf für rinder")
	ok(not main.panels._buttons.has("sell:rind"), "ohne rinder nichts zu verkaufen")
	main.panels._buttons["buy:rind"].pressed.emit()
	await _frames(3)
	eq(state.livestock.count(state.sites[id].herd, "rind"), 1, "ein rind gekauft")
	ok(state.money < 500.0, "geld ausgegeben")
	ok(main.panels._buttons.has("sell:rind"), "jetzt kann man verkaufen")
	main.panels._buttons["sell:rind"].pressed.emit()
	await _frames(3)
	eq(state.livestock.count(state.sites[id].herd, "rind"), 0, "wieder verkauft")
	_done(main)


func test_paddock_window_refuses_when_pasture_is_full() -> void:
	var main := await _setup()
	var state: WorldState = main.state
	state.new_day(10)
	var id := _koppel(state)
	state.money = 5000.0
	state.livestock.buy(state, id, "rind", 16)
	main._on_special({"kind": "building", "site": id})
	await _frames(3)
	main.panels._buttons["buy:rind"].pressed.emit()
	await _frames(3)
	eq(state.livestock.count(state.sites[id].herd, "rind"), 16, "kein platz mehr")
	_done(main)


func test_herd_events_reach_the_player() -> void:
	var main := await _setup()
	var state: WorldState = main.state
	var id := _koppel(state)
	state.livestock.log.append({"site": id, "kind": "born", "species": "rind", "count": 2})
	state.changed.emit("herd", 0)
	eq(state.livestock.log.size(), 0, "meldungen abgeholt")
	_done(main)


func test_the_view_draws_the_animals_of_a_paddock() -> void:
	var main := await _setup()
	var state: WorldState = main.state
	state.new_day(10)
	var id := _koppel(state)
	state.livestock.buy(state, id, "rind", 3)
	state.livestock.buy(state, id, "schaf", 10)
	await _frames(5)
	eq(main.livestock_view.shown(id, "rind"), 3, "drei rinder gezeichnet")
	eq(main.livestock_view.shown(id, "schaf"), 10, "zehn schafe gezeichnet")
	state.livestock.sell(state, id, "schaf", 4)
	await _frames(5)
	eq(main.livestock_view.shown(id, "schaf"), 6, "sechs schafe übrig")
	_done(main)
