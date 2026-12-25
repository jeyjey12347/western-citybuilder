extends "res://tests/test_case.gd"
## jagd im weltzustand: gewehr und patronen, kadaver, aufbrechen, verderb, bestand im jahreslauf (design 9.14).

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Economy = preload("res://sim/economy.gd")


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wildlife.spread_degrees = 0.0
	return state


## ein einzelnes wapiti 100 m östlich; gibt die schussrichtung zurück.
func _aim(state: WorldState, species: String = "wapiti") -> Vector3:
	state.wildlife.herds = {}
	state.wildlife.animals = {}
	state.wildlife.add_herd(species, Vector2(100.0, 0.0), 1)
	var id: int = state.wildlife.animals.keys()[0]
	var at: Vector2 = state.wildlife.position_of(id)
	var body := Vector3(at.x, state.wildlife.species[species].height * 0.5, at.y)
	return (body - Vector3(0.0, 1.6, 0.0)).normalized()


func _armed(state: WorldState) -> void:
	state.inventory.add("gewehr", 1)
	state.inventory.add("patronen", 2)
	state.load_round("gewehr")


func test_goods_and_start_wagon() -> void:
	var catalog := Catalog.load_default()
	eq(catalog.errors.size(), 0, "daten ohne fehler")
	var meat: Dictionary = catalog.goods.frischfleisch
	eq(meat.kg, 10, "einheit 10 kg")
	near(float(meat.price), 1.80, 0.001, "preis 1865")
	eq(meat.spoils, 2, "zwei tage")
	eq(meat.spoils_winter, 6, "im winter sechs")
	ok(meat.has("food"), "man kann es essen")
	var hide: Dictionary = catalog.goods.haut
	near(float(hide.price), 0.70, 0.001, "haut preis")
	eq(hide.spoils, 8, "haut acht tage")
	ok(catalog.start_wagon.get("gewehr", 0) >= 1, "ein gewehr auf dem wagen")
	ok(catalog.start_wagon.get("patronen", 0) >= 5, "patronen auf dem wagen")


func test_no_shot_without_rifle_or_cartridges() -> void:
	var state := _state()
	var aim := _aim(state)
	var result := state.fire(Vector3(0.0, 1.6, 0.0), aim)
	ok(not result.ok, "ohne gewehr")
	eq(result.problem, "MSG_NO_RIFLE", "grund")
	state.inventory.add("gewehr", 1)
	result = state.fire(Vector3(0.0, 1.6, 0.0), aim)
	ok(not result.ok, "ohne patronen")
	eq(result.problem, "MSG_NO_AMMO", "grund")
	eq(state.wildlife.visible("wapiti"), 1, "das tier lebt noch, kein knall")
	eq(state.wildlife.herds.values()[0].mode, "graze", "und es weidet")


func test_a_unit_of_cartridges_lasts_twenty_shots() -> void:
	var state := _state()
	state.inventory.add("gewehr", 1)
	state.inventory.add("patronen", 1)
	var aim := Vector3(0.0, 0.0, 1.0)
	for shot in 20:
		state.load_round("gewehr")
		ok(state.fire(Vector3(0.0, 1.6, 0.0), aim).ok, "schuss %d" % (shot + 1))
	eq(state.inventory.count("patronen"), 0, "die packung ist leer")
	eq(state.fire(Vector3(0.0, 1.6, 0.0), aim).problem, "MSG_NO_AMMO", "der 21. schuss geht nicht")


func test_a_hit_leaves_a_carcass_where_the_animal_fell() -> void:
	var state := _state()
	_armed(state)
	var aim := _aim(state)
	var seen: Array = []
	state.changed.connect(func(kind: String, id: int) -> void: seen.append([kind, id]))
	var result := state.fire(Vector3(0.0, 1.6, 0.0), aim)
	ok(result.ok and result.hit, "treffer")
	eq(result.species, "wapiti", "art")
	eq(state.carcasses.size(), 1, "ein kadaver")
	var carcass: Dictionary = state.carcasses.values()[0]
	eq(carcass.species, "wapiti", "kadaver art")
	near(carcass.x, 100.0, 1.0, "ort x")
	ok(["carcass", result.carcass] in seen, "die anzeige erfährt davon")
	eq(state.wildlife.stock.wapiti, int(state.wildlife.species.wapiti.start) - 1, "bestand gesunken")


func test_a_miss_leaves_nothing_but_noise() -> void:
	var state := _state()
	_armed(state)
	_aim(state)
	var result := state.fire(Vector3(0.0, 1.6, 0.0), Vector3(0.0, 0.0, 1.0))
	ok(result.ok and not result.hit, "daneben")
	eq(state.carcasses.size(), 0, "kein kadaver")
	eq(state.wildlife.herds.values()[0].mode, "flee", "aber die herde flieht")


func test_butchering_takes_time_and_yields_meat_and_hide() -> void:
	var state := _state()
	_armed(state)
	var result := state.fire(Vector3(0.0, 1.6, 0.0), _aim(state))
	var id: int = result.carcass
	var minutes: float = state.wildlife.species.wapiti.minutes
	ok(not state.butcher(id, minutes * 0.5), "halbe zeit: noch nicht")
	near(state.carcass_share(id), 0.5, 0.01, "halber fortschritt")
	ok(state.butcher(id, minutes * 0.5), "ganze zeit: fertig")
	eq(state.carcasses.size(), 0, "der kadaver ist weg")
	var meat := 0
	var hides := 0
	for item: Dictionary in state.items.values():
		if item.good == "frischfleisch":
			meat += item.count
		if item.good == "haut":
			hides += item.count
	eq(meat, 7, "7 einheiten fleisch (74 kg)")
	eq(hides, 1, "eine haut")


func test_each_species_gives_its_own_yield() -> void:
	for entry: Array in [["maultierhirsch", 2], ["gabelbock", 2]]:
		var state := _state()
		_armed(state)
		var result := state.fire(Vector3(0.0, 1.6, 0.0), _aim(state, entry[0]))
		ok(result.hit, "treffer " + entry[0])
		state.butcher(result.carcass, 1000.0)
		var meat := 0
		for item: Dictionary in state.items.values():
			if item.good == "frischfleisch":
				meat += item.count
		eq(meat, entry[1], "fleisch " + entry[0])


func test_an_unbutchered_carcass_spoils_after_a_day_and_in_winter_after_three() -> void:
	var state := _state()
	_armed(state)
	var result := state.fire(Vector3(0.0, 1.6, 0.0), _aim(state))
	state.new_day(1)
	eq(state.carcasses.size(), 1, "nach einem tag noch zu verwerten")
	state.new_day(2)
	eq(state.carcasses.size(), 0, "nach zwei tagen verdorben")
	ok(not state.butcher(result.carcass, 1000.0), "und nicht mehr aufzubrechen")
	var winter := _state()
	_armed(winter)
	winter.day = 3 * winter.catalog.days_per_season
	var shot := winter.fire(Vector3(0.0, 1.6, 0.0), _aim(winter))
	winter.new_day(winter.day + 3)
	eq(winter.carcasses.size(), 1, "im winter nach drei tagen noch gut")
	winter.new_day(winter.day + 1)
	eq(winter.carcasses.size(), 0, "nach vier tagen nicht mehr")
	ok(shot.hit, "es war ein treffer")


func test_meat_keeps_three_times_longer_in_winter() -> void:
	var summer := _state()
	summer.wagon_storage.add("frischfleisch", 1)
	summer.new_day(1)
	eq(summer.wagon_storage.count("frischfleisch"), 0, "sommer: im wagen nach einem tag verdorben")
	var winter := _state()
	winter.day = 3 * winter.catalog.days_per_season
	winter.wagon_storage.add("frischfleisch", 1)
	winter.new_day(winter.day + 2)
	eq(winter.wagon_storage.count("frischfleisch"), 1, "winter: nach zwei tagen noch da")
	winter.new_day(winter.day + 1)
	eq(winter.wagon_storage.count("frischfleisch"), 0, "winter: nach drei tagen weg")


func test_a_wapiti_is_worth_more_than_a_week_of_wages() -> void:
	var state := _state()
	var meat := Economy.sell_price(state, "frischfleisch")
	near(meat, 1.44, 0.01, "80 % von 1,80 $")
	var wapiti := 7.0 * meat + Economy.sell_price(state, "haut")
	ok(wapiti > 5.0 * state.wage(), "ein wapiti bringt mehr als fünf tagelöhne: %.2f $" % wapiti)


func test_summer_brings_young_and_the_year_changes_the_stock() -> void:
	var state := _state()
	var before: int = state.wildlife.stock.wapiti
	state.new_day(state.catalog.days_per_season)
	ok(state.wildlife.stock.wapiti > before, "im sommer wächst der bestand: %d → %d" % [before, state.wildlife.stock.wapiti])


func test_save_keeps_carcasses_rounds_and_wildlife() -> void:
	var state := _state()
	state.inventory.add("gewehr", 1)
	state.inventory.add("patronen", 1)
	state.load_round("gewehr")
	var result := state.fire(Vector3(0.0, 1.6, 0.0), _aim(state))
	ok(result.hit, "treffer")
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	var copy := _state()
	copy.from_dict(data)
	eq(copy.carcasses.size(), 1, "kadaver")
	eq(copy.wildlife.stock.wapiti, state.wildlife.stock.wapiti, "bestand")
	eq(copy.rounds, 19, "noch 19 schuss in der packung")
	copy.inventory.counts.clear()
	var older := _state()
	var plain: Dictionary = state.to_dict()
	plain.erase("wildlife")
	plain.erase("carcasses")
	plain.erase("rounds")
	older.from_dict(JSON.parse_string(JSON.stringify(plain)))
	eq(older.carcasses.size(), 0, "alter spielstand: keine kadaver")
	ok(older.wildlife.stock.wapiti > 0, "und wild aus den daten")
