extends "res://tests/test_case.gd"
## verfall, ausbessern und feuer (design 9.26).

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Upkeep = preload("res://sim/upkeep.gd")
const Blaze = preload("res://sim/blaze.gd")

const DAY := 1440.0


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.creek_gap = func(x: float, _z: float) -> float: return absf(x + 60.0)
	state.trees = []
	state.rocks = []
	state.wagon_position = Vector2(-20, 0)
	state.weather.still = true
	return state


func _people(state: WorldState, count: int = 0, hour: float = 10.0) -> Population:
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = hour * 60.0
	for i in count:
		people.add_resident(Vector2(4.0 + i, 14.0))
	return people


func _build(state: WorldState, building: String, x: float, z: float) -> int:
	var id := state.start_site(building, x, z, 0.0)
	state.finish_site(id)
	return id


# --- fehler aus 6.3b ---

func test_a_dry_field_is_still_dry_after_loading() -> void:
	var state := _state()
	var id := _build(state, "feld", 40, 0)
	state.sites[id].field = {"crop": "gemuese", "stage": "gesaet", "care": true, "water": 0.2, "dry": 3, "hail": true}
	var again := _state()
	again.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	eq(again.sites[id].field, state.sites[id].field, "feld")


# --- verfall ---

func test_wood_ages_faster_than_stone_and_tents_not_at_all() -> void:
	var state := _state()
	var hut := _build(state, "blockhuette", 0, 0)
	var bank := _build(state, "bank", 20, 0)
	var tent := _build(state, "zelt", 40, 0)
	for day in 60:
		state.new_day(day + 1)
	near(state.sites[hut].condition, 100.0 - 60 * 0.07, 0.01, "holz")
	ok(state.sites[bank].condition > state.sites[hut].condition + 1.0, "stein hält länger")
	eq(state.sites[tent].condition, 100.0, "zelt")


func test_a_run_down_house_loses_its_use_and_finally_falls() -> void:
	var state := _state()
	var hut := _build(state, "blockhuette", 0, 0)
	var shed := _build(state, "vorratsschuppen", 20, 0)
	var mill := _build(state, "saegemuehle", 40, 0)
	state.sites[mill].input.add("stamm", 2)
	ok(state.station_ready(mill), "die säge läuft")
	state.sites[mill].condition = 45.0
	state.produce(mill, 10.0)
	near(state.progress["station:%d" % mill], 8.0, 0.01, "baufällig: ein fünftel langsamer")
	state.sites[mill].condition = 15.0
	ok(not state.station_ready(mill), "unter 20 geht nichts mehr")
	var people := _people(state)
	eq(people.free_beds(), 3, "vier betten, eines für dich")
	state.sites[hut].condition = 15.0
	eq(people.free_beds(), 0, "da schläft keiner mehr")
	state.sites[shed].storage.add("brett", 12)
	state.sites[shed].condition = 0.01
	state.new_day(1)
	ok(not state.sites.has(shed), "eingestürzt")
	eq(state.items.values().filter(func(i: Dictionary) -> bool: return i.good == "brett").reduce(func(sum: int, i: Dictionary) -> int: return sum + i.count, 0), 12 + 3, "inhalt und 30 % des materials liegen da")
	ok(state.fire_log.any(func(e: Dictionary) -> bool: return e.kind == "collapsed"), "gemeldet")


func test_mending_costs_half_the_material() -> void:
	var state := _state()
	var hut := _build(state, "blockhuette", 0, 0)
	state.sites[hut].condition = 50.0
	eq(Upkeep.good_for(state.sites[hut]), "stamm", "baustoff")
	eq(Upkeep.pieces(state.sites[hut]), 6, "für den halben zustand ein viertel der 24 stämme")
	var used := 0
	for i in 20:
		if state.sites[hut].condition > 99.0:
			break
		state.inventory.add("stamm", 1)
		state.loadout.select_item("hammer")
		for step in 10:
			if state.mend(hut, 1.0):
				used += 1
				break
	eq(used, 6, "stämme")
	eq(state.sites[hut].condition, 100.0, "wie neu")


func test_a_resident_mends_what_is_run_down() -> void:
	var state := _state()
	var people := _people(state, 1)
	ok(not "ausbessern" in people.orders(), "nichts zu tun")
	var hut := _build(state, "blockhuette", 0, 0)
	state.sites[hut].condition = 60.0
	state.drop("stamm", 8, 6.0, 6.0)
	ok("ausbessern" in people.orders(), "auftrag im angebot")
	var r: RefCounted = people.residents.values()[0]
	eq(people.hire(r.id, "ausbessern"), "", "angestellt")
	for i in 300:
		people.advance(1.0)
	ok(state.sites[hut].condition >= Upkeep.GOOD, "zustand %.0f" % state.sites[hut].condition)


# --- feuer ---

func test_fire_breaks_out_rarely_and_more_often_where_it_is_hot_or_dry() -> void:
	var state := _state()
	var hut := _build(state, "blockhuette", 0, 0)
	var forge := _build(state, "schmiede", 30, 0)
	var fence := _build(state, "koppel", 100, 0)
	state.weather.yesterday.mean = 12.0
	var house := Blaze.risk(state, state.sites[hut])
	near(house, 0.0002, 0.00001, "haus")
	ok(Blaze.risk(state, state.sites[forge]) > house * 2.0, "schmiede")
	eq(Blaze.risk(state, state.sites[fence]), 0.0, "ein zaun brennt nicht von selbst")
	state.weather.yesterday.mean = -5.0
	near(Blaze.risk(state, state.sites[hut]), house * 2.0, 0.00001, "geheizt")
	state.weather.yesterday.mean = 25.0
	state.dry_days = 5
	near(Blaze.risk(state, state.sites[hut]), house * 3.0, 0.00001, "trocken")


func test_an_unattended_fire_burns_the_house_down_with_everything_in_it() -> void:
	var state := _state()
	var people := _people(state)
	var shed := _build(state, "vorratsschuppen", 0, 0)
	state.sites[shed].storage.add("brett", 50)
	Blaze.ignite(state, shed)
	var minutes := 0
	while state.sites.has(shed) and minutes < 1000:
		people.advance(1.0)
		minutes += 1
	ok(not state.sites.has(shed), "abgebrannt")
	ok(minutes > 90 and minutes < 300, "nach %d minuten" % minutes)
	eq(state.items.size(), 0, "nichts bleibt übrig")
	ok(state.fire_log.any(func(e: Dictionary) -> bool: return e.kind == "lost"), "gemeldet")


func test_a_village_with_a_well_saves_the_house() -> void:
	var state := _state()
	var hut := _build(state, "blockhuette", 0, 0)
	_build(state, "brunnen", 12, 0)
	var people := _people(state, 8, 23.0)
	var r: RefCounted = people.residents.values()[0]
	eq(people.plan(r, 23.0 * 60.0), "schlafen", "nachts")
	Blaze.ignite(state, hut)
	for i in 120:
		people.advance(1.0)
	ok(state.sites.has(hut) and state.sites[hut].burning == 0.0, "gelöscht")
	ok(state.sites[hut].condition < 100.0 and state.sites[hut].condition > 30.0, "aber beschädigt: %.0f" % state.sites[hut].condition)
	ok(state.fire_log.any(func(e: Dictionary) -> bool: return e.kind == "out"), "gemeldet")
	eq(people.plan(r, 23.0 * 60.0), "schlafen", "danach geht alles schlafen")


func test_a_fire_is_noticed_later_at_night() -> void:
	var after := {}
	for hour: float in [11.0, 2.0]:
		var state := _state()
		var hut := _build(state, "blockhuette", 0, 0)
		var people := _people(state, 0, hour)
		state.weather.advance_to(people.total_minutes)
		Blaze.ignite(state, hut)
		ok(not state.fire_alarm, "ein kleiner brand fällt noch keinem auf")
		var minutes := 0
		while not state.fire_alarm and minutes < 200:
			people.advance(1.0)
			minutes += 1
		after[hour] = minutes
		eq(state.fire_log.map(func(e: Dictionary) -> String: return e.kind), ["start"], "gemeldet")
	ok(after[2.0] > after[11.0] + 5, "tag %d, nacht %d minuten" % [after[11.0], after[2.0]])


func test_without_water_nearby_the_same_village_loses_it() -> void:
	var state := _state()
	state.creek_gap = func(_x: float, _z: float) -> float: return 500.0
	var hut := _build(state, "blockhuette", 0, 0)
	var people := _people(state, 8)
	Blaze.ignite(state, hut)
	for i in 400:
		people.advance(1.0)
	ok(not state.sites.has(hut), "ohne wasser verloren")


func test_wind_carries_the_fire_to_the_neighbour_but_not_across_the_street() -> void:
	var spread := 0
	var far := 0
	for start in 12:
		var state := _state()
		state.creek_gap = func(_x: float, _z: float) -> float: return 500.0
		state.weather.force("chinook", 12.0)
		var hut := _build(state, "blockhuette", 0, 0)
		var close := _build(state, "blockhuette", 9, 0)
		var away := _build(state, "blockhuette", 0, 40)
		var people := _people(state)
		state.fire_rng.seed = start
		Blaze.ignite(state, hut)
		for i in 300:
			people.advance(1.0)
		spread += int(not state.sites.has(close) or state.sites[close].burning > 0.0)
		far += int(not state.sites.has(away) or state.sites[away].condition < 100.0)
	ok(spread >= 3, "nachbarhaus fängt feuer: %d von 12" % spread)
	eq(far, 0, "weit weg passiert nichts")


func test_your_bucket_helps_and_people_notice() -> void:
	var state := _state()
	var hut := _build(state, "blockhuette", 0, 0)
	var people := _people(state, 3)
	Blaze.ignite(state, hut)
	state.sites[hut].burning = 0.3
	ok(not state.throw_bucket(hut), "leerer eimer")
	for i in 3:
		state.bucket = true
		state.throw_bucket(hut)
	eq(state.sites[hut].burning, 0.0, "aus")
	ok(not state.bucket, "eimer leer")
	people.advance(1.0)
	ok(not state.fire_alarm, "der alarm ist vorbei")
	for r: RefCounted in people.residents.values():
		ok(r.opinion >= 5, "dank: %d" % r.opinion)


func test_a_burnt_down_business_ends() -> void:
	var state := _state()
	var people := _people(state, 1)
	var r: RefCounted = people.residents.values()[0]
	var shop := _build(state, "laden", 0, 0)
	state.sites[shop].business = {"owner": r.id, "cash": 20.0, "broke": 0, "sales": 0.0}
	r.order = "betrieb"
	state.creek_gap = func(_x: float, _z: float) -> float: return 500.0
	Blaze.ignite(state, shop)
	for i in 400:
		people.advance(1.0)
	ok(not state.sites.has(shop) and not people.owns_business(r), "kein betrieb mehr")
	eq(people.count(), 1, "der besitzer lebt")


func test_condition_and_fire_survive_saving() -> void:
	var state := _state()
	var hut := _build(state, "blockhuette", 0, 0)
	state.sites[hut].condition = 61.5
	state.sites[hut].burning = 0.4
	var again := _state()
	again.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	near(again.sites[hut].condition, 61.5, 0.001, "zustand")
	near(again.sites[hut].burning, 0.4, 0.001, "feuer")
	var old: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	for entry: Dictionary in old.sites:
		entry.erase("condition")
		entry.erase("burning")
	again.from_dict(old)
	eq(again.sites[hut].condition, 100.0, "alter spielstand")


# --- im spiel ---

func _main() -> Node:
	var main: Node = preload("res://main.tscn").instantiate()
	main.settings_path = "user://settings_fire_test.cfg"
	main.save_folder = "user://saves_fire_test"
	tree.root.add_child(main)
	for i in 10:
		await tree.physics_frame
	await tree.process_frame
	main.state.weather.still = true
	return main


func test_a_fire_can_be_seen_and_keeps_you_awake() -> void:
	var main := await _main()
	var state: WorldState = main.state
	var id: int = state.start_site("blockhuette", 0.0, 30.0, 0.0)
	state.finish_site(id)
	main.clock.total_minutes = 23.0 * 60.0
	main.population.skip_to(main.clock.total_minutes)
	state.needs.values.rest = 10.0
	Blaze.ignite(state, id)
	state.sites[id].burning = 0.5
	await tree.process_frame
	main.clock.total_minutes += 2.0
	await tree.process_frame
	ok(state.fire_alarm, "alarm")
	main.sleep()
	ok(main.clock.hour_float() > 22.0 or main.clock.hour_float() < 2.0, "neben einem feuer schläft niemand ein: %.1f" % main.clock.hour_float())
	await tree.process_frame
	await tree.process_frame
	eq(main.fire_view.count(), 1, "flammen")
	ok(main.hud.compass_text().contains("Feuer"), "wo es brennt, steht oben: " + main.hud.compass_text())
	state.sites[id].burning = 0.0
	await tree.process_frame
	await tree.process_frame
	eq(main.fire_view.count(), 0, "aus")
	main.free()


func test_a_fire_at_night_interrupts_your_sleep() -> void:
	var main := await _main()
	var state: WorldState = main.state
	var id: int = state.start_site("blockhuette", 0.0, 30.0, 0.0)
	state.finish_site(id)
	main.clock.total_minutes = 22.0 * 60.0
	main.population.skip_to(main.clock.total_minutes)
	state.needs.values.rest = 10.0
	# ein zufall, bei dem es in der zweiten stunde brennt
	var chance := Blaze.risk(state, state.sites[id]) / 24.0
	var luck := 0
	while true:
		state.fire_rng.seed = luck
		if state.fire_rng.randf() >= chance and state.fire_rng.randf() < chance:
			break
		luck += 1
	state.fire_rng.seed = luck
	main.sleep()
	ok(state.has_fire(), "es brennt")
	ok(main.clock.hour_float() < 2.0 or main.clock.hour_float() > 22.5, "wach um %.1f" % main.clock.hour_float())
	main.free()


func test_you_fill_a_bucket_and_throw_it() -> void:
	var main := await _main()
	var state: WorldState = main.state
	var id: int = state.start_site("blockhuette", 0.0, 30.0, 0.0)
	state.finish_site(id)
	var what := {"kind": "building", "site": id, "part": 0}
	state.needs.values.water = 20.0
	main.interaction.act_interact({"kind": "water"})
	ok(not state.bucket and state.needs.values.water > 20.0, "ohne feuer trinkt man")
	Blaze.ignite(state, id)
	ok(main.interaction._hint(what).contains("Wasser holen"), "hinweis: " + main.interaction._hint(what))
	main.interaction.act_interact({"kind": "water"})
	ok(state.bucket, "eimer voll")
	ok(main.interaction._hint(what).contains("löschen"), "hinweis: " + main.interaction._hint(what))
	var before: float = state.sites[id].burning
	main.interaction.act_interact(what)
	ok(state.sites[id].burning < before and not state.bucket, "gelöscht")
	main.free()


func test_you_mend_with_hammer_and_wood() -> void:
	var main := await _main()
	var state: WorldState = main.state
	var id: int = state.start_site("blockhuette", 0.0, 30.0, 0.0)
	state.finish_site(id)
	state.sites[id].condition = 60.0
	var what := {"kind": "building", "site": id, "part": 0}
	eq(main.interaction.act_use(what, 100.0), -1.0, "ohne holz geht es nicht")
	state.inventory.add("stamm", 1)
	state.sync_loadout()
	state.loadout.select_item("hammer")
	ok(main.interaction._hint(what).contains("60 %"), "hinweis: " + main.interaction._hint(what))
	eq(main.interaction.act_use(what, 100.0), 1.0, "ausgebessert")
	ok(state.sites[id].condition > 68.0, "zustand")
	main.free()


func test_test_aids_light_and_age_a_house() -> void:
	var main := await _main()
	var state: WorldState = main.state
	var id: int = state.start_site("blockhuette", 0.0, 30.0, 0.0)
	state.finish_site(id)
	main.run_test_aid("age")
	near(state.sites[id].condition, 60.0, 0.1, "vierzig punkte älter")
	main.run_test_aid("fire")
	ok(state.sites[id].burning > 0.0, "es brennt")
	main.free()


func test_all_test_aids_fit_on_the_screen() -> void:
	var main := await _main()
	main.menu.open()
	main.menu.show_page("testaid")
	await tree.process_frame
	await tree.process_frame
	# ohne fenster ist das bild quadratisch, im spiel sind es 1080 zeilen
	var top := INF
	var bottom := -INF
	for node: Node in main.menu.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree():
			top = minf(top, button.get_global_rect().position.y)
			bottom = maxf(bottom, button.get_global_rect().end.y)
	ok(bottom - top < 940.0, "liste der testhilfen ist %.0f hoch" % (bottom - top))
	main.menu.close()
	main.free()


func test_you_read_in_the_morning_what_happened_at_night() -> void:
	var main := await _main()
	var state: WorldState = main.state
	var id: int = state.start_site("vorratsschuppen", 0.0, 30.0, 0.0)
	state.finish_site(id)
	main.clock.total_minutes = 22.0 * 60.0
	main.population.skip_to(main.clock.total_minutes)
	state.needs.values.rest = 10.0
	state.fire_log.append({"kind": "out", "building": "vorratsschuppen", "near": true})
	main.sleep()
	ok(main.hud.message_text().contains("Gelöscht"), "meldung am morgen: " + main.hud.message_text())
	state.sites[id].condition = 0.01
	main.clock.total_minutes += 1440.0
	await tree.process_frame
	await tree.process_frame
	ok(not state.sites.has(id), "eingestürzt")
	ok(main.hud.message_text().contains("Eingestürzt"), "meldung nach dem tageswechsel: " + main.hud.message_text())
	main.free()
