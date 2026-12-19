extends "res://tests/test_case.gd"
## seifengold: ein großes waschwerk an einem festen fundort am bach (design 9.12).

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Economy = preload("res://sim/economy.gd")
const Placer = preload("res://sim/placer.gd")
const Terrain = preload("res://world/terrain.gd")

const FIELD := Vector2(100.0, 100.0)


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wagon_position = Vector2(-60, 0)
	state.wagon_storage.counts.clear()
	state.gold_fields = [{"name": "Testbach", "at": FIELD, "radius": 40.0, "grade": 1.0, "total": 4000, "left": 4000}]
	return state


func _works(state: WorldState) -> int:
	var id := state.start_site("goldwaesche", FIELD.x, FIELD.y, 0.0)
	state.finish_site(id)
	return id


func _season(state: WorldState, season: int) -> void:
	state.new_day(season * state.catalog.days_per_season)


func test_gold_dust_is_priced_by_the_ounce_and_does_not_inflate() -> void:
	var state := _state()
	var data: Dictionary = state.catalog.goods.goldstaub
	ok(data.price >= 16.0 and data.price <= 18.0, "dust zu 16 bis 18 $ je unze (staub, nicht gemünzt)")
	eq(Economy.base(state, "goldstaub"), data.price, "1865")
	state.day = 40 * 60
	ok(state.price_index() < 0.9, "testvoraussetzung: die preise sind gefallen")
	eq(Economy.base(state, "goldstaub"), data.price, "der goldpreis war fest")
	ok(Economy.base(state, "brett") < state.catalog.goods.brett.price, "bretter folgen dem index")


func test_the_merchant_pays_nearly_full_price_for_dust() -> void:
	var state := _state()
	var each := Economy.sell_price(state, "goldstaub")
	ok(each > 0.9 * Economy.base(state, "goldstaub"), "fast voller preis (%.2f)" % each)
	var many := Economy.revenue(state, {"goldstaub": 100})
	ok(many > 100.0 * each * 0.85, "auch hundert unzen drücken den preis kaum")


func test_the_placer_works_is_big_and_needs_a_find() -> void:
	var data: Dictionary = Catalog.load_default().buildings.goldwaesche
	eq(data.near, "gold", "nur am fundort")
	ok(int(data.crew) >= 4, "eine mannschaft arbeitet daran")
	eq(data.station.order, "waschen", "auftrag waschen")
	ok(data.size[0] >= 20.0 and data.size[1] >= 10.0, "groß: %s" % [data.size])
	ok(data.parts.size() >= 140, "viele bauteile (%d)" % data.parts.size())
	var catalog := Catalog.load_default()
	var needs: Dictionary = catalog.materials("goldwaesche")
	ok(needs.get("brett", 0) >= 100 and needs.get("stamm", 0) >= 15, "holz: %s" % [needs])


func test_it_can_only_be_built_in_the_find() -> void:
	var state := _state()
	eq(state.placement_problem("goldwaesche", 0, 0, 0.0), "PLACE_NEEDS_GOLD", "nicht im tal")
	eq(state.placement_problem("goldwaesche", FIELD.x, FIELD.y, 0.0), "", "im fund")
	eq(state.placement_problem("goldwaesche", FIELD.x, FIELD.y - 60.0, 0.0), "PLACE_NEEDS_GOLD", "außerhalb des fundortes")


func test_the_map_has_one_fixed_find_on_the_creek() -> void:
	var field: Dictionary = Terrain.gold_field()
	ok(field.radius >= 30.0, "groß genug für das werk")
	near(field.at.x, Terrain.creek_x(field.at.y), 3.0, "am bach")
	ok(field.total >= 3000, "einige tausend unzen")
	ok(absf(field.at.x) < 70.0, "im flachen teil der karte")


func test_the_find_is_noticed_when_you_come_close() -> void:
	var state := _state()
	eq(Placer.field_at(state, FIELD), 0, "mitten drin")
	eq(Placer.field_at(state, FIELD + Vector2(39, 0)), 0, "am rand")
	eq(Placer.field_at(state, Vector2.ZERO), -1, "weit weg")


func test_one_ounce_takes_about_half_a_worker_day_at_a_good_claim() -> void:
	# hand-schleusen brachten 1862 in idaho im schnitt rund 10 $ je mann und tag, also etwa 0,55 unzen
	var state := _state()
	var id := _works(state)
	_season(state, 2)
	near(Placer.factor(state, id), 1.0, 0.001, "herbst, frischer fund: voller ertrag")
	var minutes: float = state.catalog.jobs.gold_waschen.minutes
	near(390.0 / minutes, 0.55, 0.02, "unzen je arbeitstag")
	state.produce(id, minutes - 10.0)
	eq(state.sites[id].output.count("goldstaub"), 0, "noch nicht")
	state.produce(id, 10.0)
	eq(state.sites[id].output.count("goldstaub"), 1, "eine unze")


func test_spring_water_helps_and_late_summer_water_is_short() -> void:
	var state := _state()
	var id := _works(state)
	_season(state, 0)
	var spring := Placer.factor(state, id)
	_season(state, 1)
	var summer := Placer.factor(state, id)
	_season(state, 2)
	var autumn := Placer.factor(state, id)
	ok(spring > autumn and autumn > summer, "frühjahr %.2f, herbst %.2f, sommer %.2f" % [spring, autumn, summer])


func test_the_ground_freezes_in_winter_and_work_stops() -> void:
	var state := _state()
	var id := _works(state)
	_season(state, 3)
	eq(Placer.factor(state, id), 0.0, "kein ertrag")
	ok(state.paused(id), "ruht")
	ok(not state.produce(id, 1000.0), "nichts wird gewaschen")
	eq(state.sites[id].output.count("goldstaub"), 0, "nichts im ausgang")


func test_the_pay_streak_thins_out_and_runs_dry() -> void:
	var state := _state()
	var id := _works(state)
	_season(state, 2)
	var full := Placer.factor(state, id)
	state.gold_fields[0].left = 2000
	var half := Placer.factor(state, id)
	state.gold_fields[0].left = 200
	var poor := Placer.factor(state, id)
	ok(full > half and half > poor and poor > 0.3, "ertrag sinkt, bleibt aber über dem sockel (%.2f %.2f %.2f)" % [full, half, poor])
	state.gold_fields[0].left = 1
	state.produce(id, 5000.0)
	eq(state.gold_fields[0].left, 0, "die letzte unze ist gewaschen")
	ok(state.paused(id), "erschöpft: das werk ruht")
	ok(not state.produce(id, 5000.0), "es gibt nichts mehr zu waschen")


func test_every_ounce_comes_out_of_the_ground() -> void:
	var state := _state()
	var id := _works(state)
	_season(state, 2)
	var minutes: float = state.catalog.jobs.gold_waschen.minutes
	for i in 3:
		state.produce(id, minutes * 1.3)
	eq(state.sites[id].output.count("goldstaub"), 3, "drei unzen")
	eq(state.gold_fields[0].left, 3997, "drei weniger im boden")


func test_the_remaining_gold_is_saved() -> void:
	var state := _state()
	state.gold_fields[0].left = 3123
	var copy := _state()
	copy.from_dict(state.to_dict())
	eq(copy.gold_fields[0].left, 3123, "bestand gespeichert")


func test_a_crew_works_one_sluice_together() -> void:
	var state := _state()
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 8.0 * 60.0
	var store := state.start_site("vorratsschuppen", 0, 0, 0.0)
	state.finish_site(store)
	var id := _works(state)
	_season(state, 2)
	var crew: int = int(state.catalog.buildings.goldwaesche.crew)
	var keys := {}
	var working := 0
	for i in crew + 2:
		var r: RefCounted = people.add_resident(Vector2(FIELD.x - 5.0, FIELD.y + i))
		r.position = Vector2(FIELD.x + 15.0, FIELD.y)
		if people._work_station(r, "waschen"):
			working += 1
			keys[r.job_key] = true
	eq(working, crew, "genau so viele, wie die schleuse fassen kann")
	eq(keys.size(), crew, "jeder hat seinen eigenen platz")
	ok(id >= 0, "werk steht")


func test_miners_get_the_montana_mining_wage_not_the_national_day_wage() -> void:
	# raymond 1870: 3 bis 7 $ je tag in montana, 4 bis 6 $ ohne kost am gold creek; der arbeiterlohn der ostküste lag 1865 bei 1,48 $
	var state := _state()
	state.day = 0
	near(state.wage(), 1.48, 0.001, "tagelohn 1865")
	var mining: float = state.wage_for("waschen")
	ok(mining >= 3.0 and mining <= 7.0, "bergmannslohn %.2f $ liegt in der spanne von 3 bis 7 $" % mining)
	eq(state.wage_for("faellen"), state.wage(), "andere arbeit bleibt beim tagelohn")
	eq(state.wage_for(""), state.wage(), "ohne auftrag auch")


func test_the_mining_wage_follows_the_wage_series() -> void:
	var state := _state()
	state.day = 0
	var early: float = state.wage_for("waschen") / state.wage()
	state.day = 30 * 60
	near(state.wage_for("waschen") / state.wage(), early, 0.001, "das verhältnis bleibt")


func test_a_rich_claim_pays_about_twice_the_wage_and_a_poor_one_does_not_pay() -> void:
	# historisch: 10 bis 14 $ je mann in den reichsten claims 1863/64, 3 bis 4 $ in den armen; lohn 4 $
	var state := _state()
	var id := _works(state)
	_season(state, 2)
	var wage: float = state.wage_for("waschen")
	var rich := Placer.per_day(state, id) * Economy.sell_price(state, "goldstaub")
	ok(rich / wage > 1.5 and rich / wage < 3.0, "reicher fund: %.2f $ gegen %.2f $ lohn" % [rich, wage])
	ok(rich < 14.0, "nicht mehr als die besten claims (%.2f $)" % rich)
	state.gold_fields[0].left = 1
	var poor := Placer.per_day(state, id) * Economy.sell_price(state, "goldstaub")
	ok(poor < wage, "ein ausgebeuteter fund trägt den lohn nicht mehr (%.2f $)" % poor)
	ok(poor > 2.5, "aber er bringt noch ungefähr so viel wie die armen claims (%.2f $)" % poor)


func test_the_resident_is_paid_the_wage_of_the_order() -> void:
	var state := _state()
	state.money = 100.0
	var people := Population.new(state, Population.load_data(), 7)
	var r: RefCounted = people.add_resident(Vector2(0, 0))
	r.money = 0.0
	r.order = "waschen"
	people._pay(r)
	near(r.money, state.wage_for("waschen"), 0.01, "bergmannslohn ausgezahlt")
	var other: RefCounted = people.add_resident(Vector2(1, 1))
	other.money = 0.0
	other.order = "faellen"
	people._pay(other)
	near(other.money, state.wage(), 0.01, "tagelohn ausgezahlt")


func test_the_real_find_has_room_for_the_works() -> void:
	var terrain := Terrain.new()
	var state := _state()
	state.gold_fields = [Terrain.gold_field()]
	state.height_at = terrain.height_at
	state.water_at = func(x: float, z: float) -> bool: return absf(x - Terrain.creek_x(z)) < 4.5
	var field: Dictionary = state.gold_fields[0]
	var free := 0
	for dx in range(-30, 31, 3):
		for dz in range(-30, 31, 3):
			var at: Vector2 = field.at + Vector2(dx, dz)
			if state.placement_problem("goldwaesche", at.x, at.y, 0.0) == "" or state.placement_problem("goldwaesche", at.x, at.y, PI / 2.0) == "":
				free += 1
	ok(free >= 8, "im fund lässt sich bauen (%d stellen)" % free)


func test_the_per_day_yield_follows_the_season() -> void:
	var state := _state()
	var id := _works(state)
	_season(state, 2)
	near(Placer.per_day(state, id), 0.55, 0.02, "herbst")
	_season(state, 3)
	eq(Placer.per_day(state, id), 0.0, "winter")


func test_nobody_is_hired_for_the_frozen_or_empty_find() -> void:
	var state := _state()
	var people := Population.new(state, Population.load_data(), 7)
	var id := _works(state)
	var r: RefCounted = people.add_resident(Vector2(0, 0))
	_season(state, 2)
	people.total_minutes = 8.0 * 60.0
	eq(people.hire(r.id, "waschen"), "", "im herbst geht es")
	r.order = ""
	_season(state, 3)
	eq(people.hire(r.id, "waschen"), "HIRE_FROZEN", "im winter wird niemand bezahlt, der nichts waschen kann")
	_season(state, 2)
	state.gold_fields[0].left = 0
	eq(people.hire(r.id, "waschen"), "HIRE_FROZEN", "ohne gold auch nicht")
	ok(id >= 0, "werk steht")
