extends "res://tests/test_case.gd"
## das wetter wirkt auf dorf, felder und vieh (design 9.24).

const Weather = preload("res://sim/weather.gd")
const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Hardship = preload("res://sim/hardship.gd")
const Farming = preload("res://sim/farming.gd")
const Carter = preload("res://sim/carter.gd")
const Economy = preload("res://sim/economy.gd")
const Placer = preload("res://sim/placer.gd")

const DAY := 1440.0


## der bach läuft bei x = 0 von nord nach süd.
func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(x: float, _z: float) -> bool: return absf(x) < 4.5
	state.creek_gap = func(x: float, _z: float) -> float: return absf(x)
	state.trees = []
	state.rocks = []
	state.wagon_position = Vector2(60, 0)
	state.weather.still = true
	state.disease_on = false
	return state


func _people(state: WorldState) -> Population:
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 7.0 * 60.0
	return people


func _build(state: WorldState, building: String, x: float, z: float) -> int:
	var id := state.start_site(building, x, z, 0.0)
	state.finish_site(id)
	return id


func _weather_day(mean := 18.0, rain := 0, storm := 0, hail := false, flood := 0.0) -> Dictionary:
	return {"mean": mean, "rain": rain, "storm": storm, "hail": hail, "flood": flood}


func _pass_day(state: WorldState, what: Dictionary) -> void:
	state.weather.yesterday = what
	state.new_day(state.day + 1)


# --- tagebuch ---

func test_the_weather_keeps_a_diary() -> void:
	var weather := Weather.new()
	weather.restart(1)
	var rainy := 0
	var hail := 0
	var floods := {}
	for day in range(1, 60 * 41):
		weather.advance_to(day * DAY)
		rainy += int(weather.yesterday.rain > 0)
		hail += int(weather.yesterday.hail)
		if weather.yesterday.flood > 0.0:
			floods[day / 60] = true
			ok((day - 1) % 60 < 25, "hochwasser nur im frühling und frühsommer, war tag %d" % (day % 60))
	ok(rainy > 300, "regentage: %d" % rainy)
	ok(hail >= 3 and hail <= 25, "hagel in 41 jahren: %d" % hail)
	ok(floods.size() >= 4 and floods.size() <= 18, "jahre mit hochwasser: %d" % floods.size())


func test_skipping_days_brings_every_single_day() -> void:
	var state := _state()
	state.weather.still = false
	state.weather.restart(4)
	state.new_day(20)
	near(state.weather.minutes, 20 * DAY, 0.1, "wetter läuft mit")


# --- felder ---

func _sown(state: WorldState, x: float) -> int:
	var id := _build(state, "feld", x, 0)
	state.sites[id].field.stage = "gesaet"
	state.sites[id].field.care = true
	return id


func _harvest(state: WorldState, id: int) -> int:
	state.day = 30
	state.sites[id].field.stage = "reif"
	for i in 200:
		if state.field_task(id) != "ernten":
			break
		state.work_field(id, 10.0)
	return state.sites[id].output.count("getreide")


func test_a_normal_summer_brings_the_full_harvest() -> void:
	var state := _state()
	var id := _sown(state, 60)
	state.day = 15
	for i in 14:
		_pass_day(state, _weather_day(18.0, 6 if i % 3 == 0 else 0))
	eq(int(state.sites[id].field.get("dry", 0)), 0, "keine dürretage")
	eq(_harvest(state, id), 8, "volle ernte")


func test_a_summer_without_rain_costs_half() -> void:
	var state := _state()
	var id := _sown(state, 60)
	state.day = 15
	for i in 14:
		_pass_day(state, _weather_day(24.0))
	ok(int(state.sites[id].field.dry) >= 5, "dürretage: %d" % state.sites[id].field.dry)
	ok(state.weather_log.any(func(e: Dictionary) -> bool: return e.kind == "drought"), "die dürre wird gemeldet")
	eq(state.field_task(id), "", "weit vom bach kann niemand bewässern")
	eq(_harvest(state, id), 4, "halbe ernte")
	ok(not state.sites[id].field.has("dry") or int(state.sites[id].field.dry) == 0, "im neuen jahr ist alles vergessen")


func test_water_from_the_creek_saves_the_field() -> void:
	var state := _state()
	var id := _sown(state, 30)
	state.day = 15
	for i in 14:
		_pass_day(state, _weather_day(24.0))
		if state.field_task(id) == "bewaessern":
			for step in 6:
				state.work_field(id, 10.0)
			ok(state.sites[id].field.water > 0.9, "gewässert")
	eq(int(state.sites[id].field.get("dry", 0)), 0, "kein dürretag")
	eq(_harvest(state, id), 8, "volle ernte")


func test_hail_takes_a_third() -> void:
	var state := _state()
	var id := _sown(state, 60)
	state.day = 20
	_pass_day(state, _weather_day(18.0, 3, 0, true))
	eq(_harvest(state, id), 6, "acht weniger dreißig prozent")


func test_people_water_the_field_on_their_own() -> void:
	var state := _state()
	var people := _people(state)
	var id := _sown(state, 30)
	state.day = 16
	people.total_minutes = 16 * DAY + 8 * 60.0
	state.sites[id].field.water = 0.1
	var r := people.add_resident(Vector2(35, 5))
	eq(people.hire(r.id, "feld"), "", "angestellt")
	for i in 200:
		people.advance(1.0)
	ok(state.sites[id].field.water > 0.9, "wasser: %.2f" % state.sites[id].field.water)


# --- hochwasser ---

func test_a_flood_takes_what_lies_at_the_creek() -> void:
	var state := _state()
	var near_field := _sown(state, 18)
	var far_field := _sown(state, 60)
	state.drop("brett", 5, 7.0, 40.0)
	state.drop("brett", 5, 50.0, 40.0)
	state.day = 10
	_pass_day(state, _weather_day(10.0, 12, 0, false, 1.0))
	eq(state.items.size(), 1, "nur was weit weg liegt, bleibt")
	eq(state.sites[near_field].field.stage, "brach", "die saat am bach ist weg")
	eq(state.sites[far_field].field.stage, "gesaet", "das andere feld nicht")
	ok(state.weather_log.any(func(e: Dictionary) -> bool: return e.kind == "flood"), "gemeldet")


# --- heizen ---

func _winter_house(logs: int) -> Dictionary:
	var state := _state()
	var people := _people(state)
	_build(state, "blockhuette", 40, 20)
	_build(state, "blockhuette", 40, 40)
	var shed := _build(state, "vorratsschuppen", 80, 0)
	state.sites[shed].storage.add("stamm", logs)
	state.sites[shed].storage.add("verpflegung", 100)
	for i in 3:
		people.add_resident(Vector2(50, i))
	people.assign_homes()
	return {"state": state, "people": people, "shed": shed}


func test_a_winter_burns_wood_for_every_house() -> void:
	var t := _winter_house(16)
	t.state.weather.yesterday = _weather_day(-3.8)
	for day in range(46, 60):
		Hardship.heat(t.state, t.people, day)
	var used: int = 16 - t.state.stock("stamm")
	# drei leute wohnen in einer hütte: ein halber stamm am tag
	ok(used >= 6 and used <= 8, "in 14 tagen verheizt: %d" % used)
	eq(t.state.cold_homes, 0, "niemand friert")
	for r: RefCounted in t.people.residents.values():
		eq(r.cold_days, 0, "warm")


func test_mild_days_need_no_fire_and_frost_needs_more() -> void:
	var state := _state()
	eq(Hardship.wood_need(state, "blockhuette", 8.0), 0.0, "bei 8 grad")
	near(Hardship.wood_need(state, "blockhuette", -3.8), 0.5, 0.02, "wintertag")
	ok(Hardship.wood_need(state, "blockhuette", -20.0) > 1.2, "frost")
	ok(Hardship.wood_need(state, "zelt", -3.8) > 0.65, "ein zelt hält die wärme schlechter")


func test_without_wood_people_freeze_and_fall_ill_but_nobody_dies() -> void:
	var t := _winter_house(0)
	t.state.weather.yesterday = _weather_day(-6.0)
	var r: RefCounted = t.people.residents.values()[0]
	t.people.total_minutes = 46 * DAY + 480.0
	var before: float = t.people.satisfaction_parts(r).wohnen
	Hardship.heat(t.state, t.people, 46)
	eq(t.state.cold_homes, 1, "ein kaltes haus")
	ok(t.people.satisfaction_parts(r).wohnen < before - 20.0, "kalt wohnen macht unzufrieden")
	for day in range(47, 50):
		Hardship.heat(t.state, t.people, day)
	ok(r.hurt_until >= 49, "krank")
	eq(t.people.count(), 3, "alle leben")


func test_coal_from_the_shop_halves_the_wood() -> void:
	var t := _winter_house(10)
	t.state.weather.yesterday = _weather_day(-3.8)
	for r: RefCounted in t.people.residents.values():
		r.bought["kohle"] = 46
	for day in range(46, 49):
		Hardship.heat(t.state, t.people, day)
	ok(t.state.stock("stamm") >= 9, "höchstens ein stamm in drei tagen: %d" % (10 - t.state.stock("stamm")))


# --- schneesturm, wege, fahrten ---

func test_everybody_stays_home_in_a_blizzard() -> void:
	var state := _state()
	var people := _people(state)
	var r := people.add_resident(Vector2(60, 5))
	eq(people.plan(r, 10.0 * 60.0), "arbeiten", "sonst wird gearbeitet")
	state.weather.force("schneesturm", -15.0)
	eq(people.plan(r, 10.0 * 60.0), "unterstand", "jetzt nicht")
	eq(people.plan(r, 23.0 * 60.0), "schlafen", "nachts schläft man")


func test_deep_snow_makes_ways_longer() -> void:
	var ways := []
	for depth: float in [0.0, 60.0]:
		var state := _state()
		state.weather.force("klar", -5.0)
		state.weather.snow = depth
		var people := _people(state)
		var r := people.add_resident(Vector2.ZERO)
		people._hourly()
		for i in 10:
			people._walk_to(r, Vector2(0, 100))
		ways.append(r.position.y)
	near(ways[1] / ways[0], 0.55, 0.03, "tiefschnee")


func test_no_trip_to_bozeman_through_a_blizzard() -> void:
	var state := _state()
	state.money = 100.0
	state.weather.force("schneesturm", -15.0)
	eq(Economy.problem(state, {}, {"nagelpaket": 1}, false), "TRADE_SNOWED_IN", "schneesturm")
	eq(Economy.problem(state, {}, {"nagelpaket": 1}, true) != "TRADE_SNOWED_IN", true, "der händler ist ja schon da")
	state.weather.force("klar", -5.0)
	eq(Hardship.trip_days(state), 2, "trocken: zwei tage")
	state.weather.snow = 20.0
	eq(Hardship.trip_days(state), 3, "im schnee drei")
	state.weather.snow = 60.0
	eq(Economy.problem(state, {}, {"nagelpaket": 1}, false), "TRADE_SNOWED_IN", "tiefschnee")


func test_the_gold_works_stop_when_the_creek_freezes_or_floods() -> void:
	var state := _state()
	state.gold_fields = [{"name": "a", "at": Vector2.ZERO, "radius": 40.0, "grade": 1.0, "total": 100, "left": 100}]
	state.day = 32
	var id := state.start_site("goldwaesche", 20, 0, 0.0)
	ok(Placer.factor(state, id) > 0.0, "im herbst läuft es")
	state.weather.ice = 0.9
	eq(Placer.factor(state, id), 0.0, "eis")
	state.weather.ice = 0.0
	state.weather.flow = 2.0
	eq(Placer.factor(state, id), 0.0, "hochwasser")


# --- vieh ---

func test_a_blizzard_hits_the_open_range_harder_than_a_pen() -> void:
	var lost := []
	for guard: String in ["", "pferch", "hirte"]:
		var state := _state()
		state.predators.clear()
		var id := _build(state, "koppel", 100, 100)
		state.sites[id].herd.schaf = 60
		state.sites[id].herd.rind = 0
		if guard == "pferch":
			_build(state, "pferch", 140, 100)
		state.day = 46
		if guard == "hirte":
			state.tended[id] = 46
		_pass_day(state, _weather_day(-18.0, 0, 12))
		lost.append(60 - int(state.sites[id].herd.schaf))
	eq(lost[0], 3, "fünf prozent der schafe")
	eq(lost[1], 0, "im pferch keins")
	eq(lost[2], 1, "ein hirte treibt sie in den windschatten")


# --- speichern ---

func test_hearth_and_diary_survive_saving() -> void:
	var state := _state()
	state.hearth = {3: 0.4}
	state.weather.flow = 0.9
	state.weather.yesterday = _weather_day(-9.0, 0, 5)
	var again := WorldState.new(Catalog.load_default())
	again.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	near(again.hearth[3], 0.4, 0.001, "rest im herd")
	near(again.weather.flow, 0.9, 0.001, "bach")
	near(again.weather.yesterday.mean, -9.0, 0.001, "tagebuch")


# --- im spiel ---

func _main() -> Node:
	var main: Node = preload("res://main.tscn").instantiate()
	main.settings_path = "user://settings_hardship_test.cfg"
	main.save_folder = "user://saves_hardship_test"
	tree.root.add_child(main)
	for i in 10:
		await tree.physics_frame
	await tree.process_frame
	return main


func test_the_test_aid_shows_every_disaster_with_its_news() -> void:
	var main := await _main()
	var state: WorldState = main.state
	# ein feld direkt am ufer, saat und etwas holz am bach
	var creek: float = preload("res://world/terrain.gd").creek_x(20.0)
	var id: int = state.start_site("feld", creek + 16.0, 20.0, 0.0)
	state.finish_site(id)
	state.sites[id].field.stage = "gesaet"
	state.drop("brett", 3, creek + 6.0, 0.0)
	main.run_test_aid("disaster")
	ok(state.sites[id].field.get("hail", false), "hagel")
	main.run_test_aid("disaster")
	eq(state.sites[id].field.stage, "brach", "hochwasser")
	await tree.process_frame
	await tree.process_frame
	ok("Bach" in main.hud.message_text(), main.hud.message_text())
	state.sites[id].field = {"crop": "getreide", "stage": "gesaet", "care": false}
	main.run_test_aid("disaster")
	ok(int(state.sites[id].field.dry) >= 1, "dürre")
	main.panels.open_field(id)
	main.panels.close()
	main.run_test_aid("disaster")
	main.panels.open_overview()
	main.panels.close()
	main.free()


func test_a_trip_through_snow_takes_three_days() -> void:
	var main := await _main()
	main.state.money = 100.0
	main.state.weather.still = true
	main.state.weather.snow = 20.0
	var before: int = main.clock.day_index()
	main.trade({}, {"nagelpaket": 1}, false)
	eq(main.clock.day_index() - before, 3, "drei tage")
	ok("3 Tage" in main.hud.message_text(), main.hud.message_text())
	main.free()
