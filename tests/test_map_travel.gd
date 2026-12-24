extends "res://tests/test_case.gd"
## karte und schnellreise (design 9.25).

const Terrain = preload("res://world/terrain.gd")
const Survey = preload("res://sim/survey.gd")
const Journey = preload("res://sim/journey.gd")
const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")

const DAY := 1440.0


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.weather.still = true
	state.landmarks = [{"id": "mine", "at": Vector2(-4900, -4300), "radius": 120.0}, {"id": "north", "at": Vector2(0, -6900), "radius": 500.0}]
	return state


# --- erkunden ---

func test_the_survey_fills_where_you_walk() -> void:
	var survey := Survey.new()
	ok(survey.knows(Vector2.ZERO), "die talmitte ist bekannt")
	ok(not survey.knows(Vector2(4000, 0)), "der hangwald nicht")
	var before := survey.share()
	for i in 80:
		survey.walk(Vector2(i * 50.0, 0))
	ok(survey.knows(Vector2(4000, 0)), "nach dem weg schon")
	ok(survey.knows(Vector2(3000, 700)), "auch was neben dem weg liegt")
	ok(not survey.knows(Vector2(3000, 2000)), "aber nicht zwei kilometer daneben")
	ok(survey.share() > before and survey.share() < 0.3, "anteil %.2f" % survey.share())
	survey.reveal(Vector2(7490, 7490))
	survey.reveal(Vector2(-9000, 20000))


func test_the_survey_survives_saving_and_old_saves_know_their_places() -> void:
	var state := _state()
	state.survey.reveal(Vector2(3000, -3000))
	var again := _state()
	again.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	ok(again.survey.knows(Vector2(3000, -3000)), "gespeichert")
	var old: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	old.erase("survey")
	old.known_places = {"mine": 3}
	var older := _state()
	older.from_dict(old)
	ok(older.survey.knows(Vector2(-4900, -4300)) and not older.survey.knows(Vector2(3000, -3000)), "alter spielstand")


# --- ziele und hindernisse ---

func test_only_known_places_and_own_houses_are_goals() -> void:
	var state := _state()
	eq(Journey.goals(state).map(func(g: Dictionary) -> String: return g.id), ["home"], "am anfang nur die siedlung")
	state.known_places.mine = 2
	var hut := state.start_site("blockhuette", 3000, 500, 0.0)
	eq(Journey.goals(state).size(), 2, "ein bauplatz ist noch kein ziel")
	state.finish_site(hut)
	state.finish_site(state.start_site("lagerfeuer", 3010, 500, 0.0))
	eq(Journey.goals(state).map(func(g: Dictionary) -> String: return g.id), ["home", "mine", "site:%d" % hut], "stollen und eigene hütte")


func test_a_ride_takes_as_long_as_the_design_says() -> void:
	var state := _state()
	# 15 km im trab mit pausen: 68 minuten sind bei 24 minuten je tag 68 * 60 minuten spielzeit
	near(Journey.minutes(state, 15000.0 / Journey.DETOUR, true), 68 * 60.0, 60.0, "zu pferd")
	near(Journey.minutes(state, 15000.0 / Journey.DETOUR, false), 93 * 60.0, 60.0, "zu fuß")
	state.weather.snow = 100.0
	ok(Journey.minutes(state, 1000.0, true) > 1.5 * 1000.0 * Journey.DETOUR / Journey.RIDE, "tiefschnee dauert")


func test_what_stops_a_journey() -> void:
	var state := _state()
	var here := Vector2(3000, 0)
	var goal := Vector2.ZERO
	eq(Journey.problem(state, here, goal), "", "frei")
	eq(Journey.problem(state, Vector2(50, 0), goal), "TRAVEL_CLOSE", "schon da")
	state.weather.force("schneesturm", -10.0)
	eq(Journey.problem(state, here, goal), "TRAVEL_BLIZZARD", "schneesturm")
	state.weather.force("klar", 10.0)
	state.predators.add_pack("baer", here + Vector2(30, 0), 1, state.day + 2)
	eq(Journey.problem(state, here, goal), "TRAVEL_DANGER", "bär")
	state.predators.packs.clear()
	state.inventory.add("stamm", 1)
	eq(Journey.problem(state, here, goal), "TRAVEL_LOAD", "stamm")
	state.inventory.remove("stamm", 1)
	state.needs.values.health = 20.0
	eq(Journey.problem(state, here, goal), "TRAVEL_WEAK", "verletzt")


func test_the_horse_comes_along_only_when_it_is_near_and_trusts_you() -> void:
	var state := _state()
	var here := Vector2(1000, 0)
	state.horse.position = here + Vector2(20, 0)
	ok(Journey.with_horse(state, here), "in der nähe")
	state.horse.position = here + Vector2(400, 0)
	ok(not Journey.with_horse(state, here), "zu weit weg")
	state.horse.position = here
	state.horse.trust = 10.0
	ok(not Journey.with_horse(state, here), "es traut dir nicht")


# --- ablauf ---

func _travel(state: WorldState, metres: float, mounted: bool, start := 8.0) -> Dictionary:
	var trip := Journey.new(state, metres, mounted)
	var now := state.day * DAY + start * 60.0
	var steps := 0
	while not trip.over() and steps < 1000:
		var step := trip.step(now)
		state.needs.tick(step.minutes, {"asleep": step.asleep, "outside": 15.0, "warm": step.asleep})
		now += step.minutes
		state.day = int(now / DAY)
		steps += 1
	return {"trip": trip, "minutes": now - (now - steps * Journey.STEP), "now": now, "steps": steps}


func test_nights_are_spent_in_camp() -> void:
	var state := _state()
	state.inventory.add("verpflegung", 20)
	var run := _travel(state, 9000.0, true)
	ok(run.trip.arrived, "angekommen")
	var awake := Journey.minutes(state, 9000.0, true)
	ok(run.steps * Journey.STEP > awake + 7 * 60.0, "mindestens eine nacht im lager")
	ok(state.needs.values.rest > 20.0, "ausgeschlafen: %.0f" % state.needs.values.rest)
	ok(state.needs.values.food > 20.0 and state.needs.values.water > 20.0, "gegessen und getrunken")
	ok(state.inventory.count("verpflegung") < 20, "das kostet vorräte")


func test_the_saddlebags_feed_you_too() -> void:
	var state := _state()
	state.horse.bags.add("verpflegung", 10)
	state.needs.values.food = 20.0
	var trip := Journey.new(state, 5000.0, true)
	trip.step(8 * 60.0)
	eq(state.horse.bags.count("verpflegung"), 9, "aus den satteltaschen")
	ok(state.needs.values.food > 60.0, "satt")


func test_a_blizzard_or_weakness_ends_the_journey_on_the_way() -> void:
	var state := _state()
	state.inventory.add("verpflegung", 20)
	var trip := Journey.new(state, 6000.0, true)
	for i in 4:
		trip.step(8 * 60.0 + i * Journey.STEP)
	ok(trip.share() > 0.05 and trip.share() < 0.95, "unterwegs: %.2f" % trip.share())
	state.weather.force("schneesturm", -10.0)
	trip.step(12 * 60.0)
	ok(trip.over() and not trip.arrived, "abgebrochen")
	eq(trip.trouble, "TRAVEL_CAUGHT_BLIZZARD", "grund")
	var weak := Journey.new(_state(), 6000.0, true)
	weak._state.needs.values.health = 25.0
	weak.step(8 * 60.0)
	eq(weak.trouble, "TRAVEL_CAUGHT_WEAK", "zu schwach")


# --- karte und spiel ---

func test_the_drawn_map_matches_the_land() -> void:
	var samples: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/map/proben.json"))
	var terrain := Terrain.new()
	eq(samples.samples.size(), 40, "proben")
	for sample: Array in samples.samples:
		near(terrain.height_at(sample[0], sample[1]), sample[2], 0.5, "gelände geändert: karte neu malen (tools/karte_hoehen.gd)")
	var listed := FileAccess.get_file_as_string("res://assets.md")
	for file: String in ["tal.webp", "papier.webp"]:
		ok(file in listed, "fehlt in assets.md: " + file)


func _main() -> Node:
	var main: Node = preload("res://main.tscn").instantiate()
	main.settings_path = "user://settings_travel_test.cfg"
	main.save_folder = "user://saves_travel_test"
	tree.root.add_child(main)
	for i in 10:
		await tree.physics_frame
	await tree.process_frame
	main.state.weather.still = true
	return main


func test_travelling_to_a_place_from_the_map() -> void:
	var main := await _main()
	var state: WorldState = main.state
	state.known_places.meadows = 1
	state.inventory.add("verpflegung", 10)
	state.horse.position = Vector2(main.player.position.x + 3.0, main.player.position.z)
	var before: float = main.clock.total_minutes
	main.panels.open_map()
	main.panels.map_view.choose("meadows")
	await tree.process_frame
	main.panels.press("travel")
	ok(not main.panels.is_open, "karte zu")
	var goal: Vector2 = Terrain.places()[2].at
	ok(Vector2(main.player.position.x, main.player.position.z).distance_to(goal) < 30.0, "bei den flusswiesen")
	ok(state.horse.position.distance_to(goal) < 30.0, "das pferd auch")
	var expected := Journey.minutes(state, goal.length(), true)
	ok(main.clock.total_minutes - before >= expected - 120.0, "die zeit ist vergangen: %.0f von %.0f" % [main.clock.total_minutes - before, expected])
	eq(state.day, main.clock.day_index(), "tage gezählt")
	near(main.population.total_minutes, main.clock.total_minutes, 1.0, "das dorf hat weitergelebt")
	ok(state.survey.knows(goal / 2.0), "der weg steht auf der karte")
	main.free()


func test_on_foot_the_horse_stays_behind() -> void:
	var main := await _main()
	main.state.known_places.meadows = 1
	main.state.horse.position = Vector2(-700, 0)
	main.travel("meadows")
	ok(main.state.horse.position.distance_to(Vector2(-700, 0)) < 1.0, "es steht noch da")
	main.free()


func test_the_map_opens_with_its_key_and_zooms_and_moves() -> void:
	var main := await _main()
	var event := InputEventAction.new()
	event.action = "map"
	event.pressed = true
	main._unhandled_input(event)
	ok(main.panels.is_open and main.panels.map_view != null, "offen")
	var view: Control = main.panels.map_view
	var spot := Vector2(1000, -2000)
	near(view.to_world(view.to_screen(spot)).distance_to(spot), 0.0, 1.0, "hin und zurück")
	view.zoom_at(view.size / 2.0, 100.0)
	ok(view.zoom <= view.MAX_ZOOM, "begrenzt")
	near(view.to_world(view.to_screen(spot)).distance_to(spot), 0.0, 1.0, "auch gezoomt")
	view.zoom_at(view.size / 2.0, 0.001)
	eq(view.zoom, 1.0, "ganz")
	# ein ziel außerhalb des ausschnitts: die karte zeigt dich und das ziel
	main.state.known_places.north = 1
	view.look_at_world(Vector2.ZERO, 8.0)
	view.choose("north")
	for at: Vector2 in [Terrain.places()[3].at, Vector2(main.player.position.x, main.player.position.z)]:
		ok(Rect2(Vector2.ZERO, view.size).has_point(view.to_screen(at)), "zu sehen: %s" % at)
	main.panels._input(event)
	ok(not main.panels.is_open, "dieselbe taste schließt")
	main.free()
