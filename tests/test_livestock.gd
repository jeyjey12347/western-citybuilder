extends "res://tests/test_case.gd"
## viehzucht (design 9.17): koppel, herde, futter, verluste, schlachten, scheren.

const Catalog = preload("res://sim/catalog.gd")
const MainScene = preload("res://main.tscn")
const PATH := "user://settings_livestock_test.cfg"
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Business = preload("res://sim/business.gd")


func _new() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	# hier zählen die regeln ohne wetter; was es anrichtet, prüft test_hardship.gd
	state.weather.still = true
	state.disease_on = false
	state.predators.clear()
	# weit weg, damit es nicht vom heu der koppel mitfrisst
	state.horse.position = Vector2(-140, -140)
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
	state.livestock.hard_years = []
	state.livestock.buy(state, id, "rind", 10)
	state.livestock.buy(state, id, "schaf", 10)
	state.new_day(60)
	var before := state.livestock.count(_herd(state, id), "rind")
	state.new_day(66)
	eq(state.livestock.count(_herd(state, id), "rind"), before, "vor der mitte des frühlings noch nichts")
	state.new_day(68)
	var calves := state.livestock.count(_herd(state, id), "rind") - before
	var expected := before * 0.4
	ok(calves >= floori(expected) - 1 and calves <= ceili(expected), "etwa %.1f kälber (waren %d)" % [expected, calves])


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


func test_a_hard_winter_costs_half_without_hay() -> void:
	var state := _new()
	var id := _koppel(state)
	state.livestock.buy(state, id, "schaf", 80)
	state.livestock.hard_years = [1865]
	_winter(state, id, 0)
	var left := state.livestock.count(_herd(state, id), "schaf")
	ok(left >= 38 and left <= 42, "etwa 50 %% verlust, übrig %d" % left)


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
	state.sites[id].herd.rind = 10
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


# --- bauern ---

## ein dorf mit einem bewohner und einem grundstück, in dem nur ein koppel in frage kommt.
func _farmer_setup() -> Dictionary:
	var state := _new()
	state.trees = []
	state.rocks = []
	state.wagon_storage.counts.clear()
	var people := Population.new(state, Population.load_data(), 7)
	# ein kleines dorf genügt für die probe; sonst gründet erst ein großes dorf einen hof
	state.catalog.buildings.koppel.min_eaters = 0
	var plot := state.start_site("grundstueck", 30, 0, 0.0)
	var r: RefCounted = people.add_resident(Vector2(2, 4))
	r.money = 1000.0
	for trade: String in Business.trades(state):
		if trade != "koppel":
			state.lockout[trade] = state.day + 1000
	return {"state": state, "people": people, "plot": plot, "r": r}


func test_a_paddock_pays_for_a_farmer() -> void:
	var state := _new()
	var people := Population.new(state, Population.load_data(), 7)
	var profit := Business.day_profit(state, people, "koppel")
	ok(profit >= 1.5 * (state.wage() + Business.rent(state)), "die startherde trägt einen bauern: %.2f $ am tag" % profit)
	var materials := 0.0
	var needed: Dictionary = state.catalog.materials("koppel")
	for good: String in needed:
		materials += needed[good] * state.price(good)
	ok(Business.capital(state, "koppel") >= materials + state.livestock.start_cost(state), "startkapital deckt auch das vieh")


func test_a_farmer_founds_a_paddock_and_the_herd_comes_with_the_house() -> void:
	var t := _farmer_setup()
	var state: WorldState = t.state
	ok(Business.found(state, t.people, true), "gegründet")
	var site: RefCounted = state.sites[t.plot]
	eq(site.building, "koppel")
	eq(site.business.owner, t.r.id, "besitzer")
	eq(state.livestock.count(site.herd, "rind"), 0, "solange das haus nicht steht, ist die weide leer")
	state.finish_site(t.plot)
	eq(state.livestock.count(site.herd, "rind"), 8, "startrinder")
	eq(state.livestock.count(site.herd, "schaf"), 36, "startschafe")


func test_a_farmer_only_slaughters_the_surplus() -> void:
	var t := _farmer_setup()
	var state: WorldState = t.state
	Business.found(state, t.people, true)
	state.finish_site(t.plot)
	var site: RefCounted = state.sites[t.plot]
	ok(state.livestock.blocked(state, t.plot, "rind_schlachten"), "die startherde bleibt stehen")
	site.herd.rind = 9
	ok(not state.livestock.blocked(state, t.plot, "rind_schlachten"), "das neunte rind ist zuwachs")
	site.herd.schaf = 36
	ok(state.livestock.blocked(state, t.plot, "schaf_schlachten"), "schafe genauso")


func test_a_farmer_keeps_his_hay_and_stops_when_the_barn_is_full() -> void:
	var t := _farmer_setup()
	var state: WorldState = t.state
	Business.found(state, t.people, true)
	state.finish_site(t.plot)
	var site: RefCounted = state.sites[t.plot]
	state.new_day(16)
	ok(not state.livestock.blocked(state, t.plot, "heu_machen"), "im sommer wird heu gemacht")
	site.output.add("heu", 900)
	Business.daily(state, t.people)
	eq(site.output.count("heu"), 900, "der fuhrmann bekommt kein heu")
	ok(state.livestock.blocked(state, t.plot, "heu_machen"), "genug für den winter und einen puffer")


func _run_days(state: WorldState, people: Population, days: int) -> void:
	var goal := (state.day + days) * 1440.0 + 7.0 * 60.0
	while people.total_minutes < goal:
		var now := int((people.total_minutes + 1.0) / 1440.0)
		if now != state.day:
			state.new_day(now)
		people.advance(2.0)


func test_a_farmer_runs_his_paddock_for_two_years() -> void:
	var t := _farmer_setup()
	var state: WorldState = t.state
	var people: Population = t.people
	people.total_minutes = 7.0 * 60.0
	state.money = 500.0
	Business.found(state, people, true)
	state.finish_site(t.plot)
	var site: RefCounted = state.sites[t.plot]
	var sold := 0.0
	var seen_work := false
	for year in 2:
		for block in 6:
			_run_days(state, people, 10)
			sold += site.business.get("sales", 0.0)
			seen_work = seen_work or site.output.count("heu") > 0
	ok(state.is_private(t.plot), "der hof besteht nach zwei jahren noch")
	ok(seen_work, "es wurde heu gemacht")
	ok(sold > 0.0, "er hat wolle oder fleisch verkauft")
	ok(state.livestock.count(site.herd, "rind") >= 8, "rinder: %d" % state.livestock.count(site.herd, "rind"))
	ok(state.livestock.count(site.herd, "schaf") >= 30, "schafe: %d" % state.livestock.count(site.herd, "schaf"))


func test_you_can_hire_a_hand_for_the_paddock() -> void:
	var state := _new()
	var people := Population.new(state, Population.load_data(), 7)
	ok(not "hueten" in people.orders(), "ohne koppel kein auftrag")
	_koppel(state)
	ok("hueten" in people.orders(), "mit koppel kann man jemanden zum hüten schicken")


func test_haulers_leave_the_hay_on_the_farm() -> void:
	var state := _new()
	var people := Population.new(state, Population.load_data(), 7)
	var store := state.start_site("vorratsschuppen", 20, 0, 0.0)
	state.finish_site(store)
	var id := _koppel(state)
	state.sites[id].output.add("heu", 20)
	var r: RefCounted = people.add_resident(Vector2(5, 5))
	r.money = 50.0
	eq(people.hire(r.id, "tragen"), "", "träger angeheuert")
	for i in 600:
		people.advance(2.0)
	eq(state.sites[id].output.count("heu"), 20, "das heu bleibt am koppel")
	eq(state.storage_of(store).count("heu"), 0, "nichts im schuppen")


func test_a_farmer_waits_with_the_next_slaughter_until_the_market_recovers() -> void:
	var t := _farmer_setup()
	var state: WorldState = t.state
	Business.found(state, t.people, true)
	state.finish_site(t.plot)
	state.sites[t.plot].herd.rind = 10
	ok(not state.livestock.blocked(state, t.plot, "rind_schlachten"), "leerer markt: er schlachtet")
	state.market["frischfleisch"] = 15.0
	ok(state.livestock.blocked(state, t.plot, "rind_schlachten"), "voller markt: er wartet")
	state.market["frischfleisch"] = 0.0
	state.sites[t.plot].output.add("frischfleisch", 15)
	ok(state.livestock.blocked(state, t.plot, "rind_schlachten"), "das letzte rind ist noch nicht verkauft")
	var own := _koppel(state)
	state.sites[own].herd.rind = 10
	state.market["frischfleisch"] = 15.0
	ok(not state.livestock.blocked(state, own, "rind_schlachten"), "du selbst entscheidest frei")


func test_a_farmer_lives_off_his_herd_for_five_years() -> void:
	var t := _farmer_setup()
	var state: WorldState = t.state
	var people: Population = t.people
	people.total_minutes = 7.0 * 60.0
	state.livestock.hard_years = []
	Business.found(state, people, true)
	state.finish_site(t.plot)
	var sold := 0.0
	for day in range(1, 301):
		while people.total_minutes < day * 1440.0:
			people.advance(2.0)
		t.r.money = maxf(t.r.money, 50.0)
		state.wagon_storage.add("verpflegung", 3)
		state.new_day(day)
		people.advance(2.0)
		sold += float(state.sites[t.plot].business.get("sales", 0.0))
	ok(state.is_private(t.plot), "der hof besteht nach fünf jahren noch (umsatz %.0f $)" % sold)


func test_meat_slaughtered_on_the_day_of_a_sale_is_fresh() -> void:
	var t := _farmer_setup()
	var state: WorldState = t.state
	Business.found(state, t.people, true)
	state.finish_site(t.plot)
	var output: RefCounted = state.sites[t.plot].output
	output.add("frischfleisch", 15)
	state.new_day(1)
	Business.daily(state, t.people)
	eq(output.count("frischfleisch"), 0, "verkauft")
	output.add("frischfleisch", 15)
	state.new_day(2)
	eq(output.count("frischfleisch"), 15, "das neue fleisch ist frisch")


func test_a_farmer_does_not_let_animals_starve_while_he_waits_for_the_market() -> void:
	var t := _farmer_setup()
	var state: WorldState = t.state
	Business.found(state, t.people, true)
	state.finish_site(t.plot)
	state.new_day(20)
	state.sites[t.plot].herd.rind = 8
	state.sites[t.plot].herd.schaf = 60
	state.market["frischfleisch"] = 15.0
	ok(not state.livestock.blocked(state, t.plot, "schaf_schlachten"), "sommer und weide zu voll: er schlachtet trotzdem")
	state.sites[t.plot].herd.schaf = 38
	ok(state.livestock.blocked(state, t.plot, "schaf_schlachten"), "weide reicht: er wartet auf den markt")
