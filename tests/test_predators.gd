extends "res://tests/test_case.gd"
## wolf, puma und bär: angriffe auf die herde, schutz, jagd, fell und prämie, angriff auf die figur (design 9.18).

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const MainScene = preload("res://main.tscn")
const PATH := "user://settings_predators_test.cfg"


func _new() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.disease_on = false
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wagon_position = Vector2(-120, -120)
	return state


func _koppel(state: WorldState, rinder: int = 8, schafe: int = 36) -> int:
	var id := state.start_site("koppel", 0.0, 0.0, 0.0)
	state.finish_site(id)
	state.sites[id].herd.rind = rinder
	state.sites[id].herd.schaf = schafe
	return id


## tiere, die in `nights` nächten gerissen werden; die herde wird jeden tag aufgefüllt.
func _taken(state: WorldState, id: int, nights: int) -> int:
	var total := 0
	for i in nights:
		state.sites[id].herd.rind = 8
		state.sites[id].herd.schaf = 36
		state.predators.quiet.clear()
		state.predators.log.clear()
		state.predators.raid(state, state.sites[id])
		for event: Dictionary in state.predators.log:
			total += int(event.count)
	return total


func test_catalog_names_three_predators_with_pelts() -> void:
	var catalog := Catalog.load_default()
	eq(catalog.predators.species.keys(), ["wolf", "puma", "baer"], "arten")
	for id: String in catalog.predators.species:
		ok(catalog.goods.has(catalog.predators.species[id].pelt), "fell von " + id)


func test_predators_take_animals_from_an_unguarded_herd() -> void:
	var state := _new()
	var id := _koppel(state)
	var taken := _taken(state, id, 600)
	ok(taken >= 40 and taken <= 120, "etwa 7 tiere im jahr (60 nächte), in 600 nächten: %d" % taken)


func test_an_empty_paddock_is_left_alone() -> void:
	var state := _new()
	var id := _koppel(state, 0, 0)
	for i in 300:
		state.predators.raid(state, state.sites[id])
	eq(state.predators.log.size(), 0, "nichts zu holen")


func test_bears_sleep_in_winter() -> void:
	var state := _new()
	var id := _koppel(state)
	state.day = 50
	state.predators.stock = {"wolf": 0, "puma": 0, "baer": 10}
	eq(_taken(state, id, 400), 0, "kein bär im winter")


func test_each_guard_lowers_the_losses() -> void:
	var state := _new()
	var id := _koppel(state)
	var site: RefCounted = state.sites[id]
	eq(state.predators.guards(state, site), [], "ohne schutz")
	near(state.predators.protection(state, site), 1.0, 0.001)
	state.money = 100.0
	ok(state.buy_dog(id), "hund gekauft")
	near(state.money, 95.0, 0.001, "5 $")
	ok(not state.buy_dog(id), "ein hund reicht")
	near(state.predators.protection(state, site), 0.4, 0.001, "hund")
	var pen := state.start_site("pferch", 42.0, 0.0, 0.0)
	eq(state.predators.guards(state, site), ["hund"], "ein halber pferch hilft nicht")
	state.finish_site(pen)
	near(state.predators.protection(state, site), 0.12, 0.001, "hund und pferch")
	state.tended[id] = state.day
	eq(state.predators.guards(state, site), ["hund", "pferch", "hirte"], "alle drei")
	near(state.predators.protection(state, site), 0.06, 0.001)
	ok(_taken(state, id, 600) <= 15, "kaum noch verluste")


func test_a_pen_must_stand_near_a_paddock() -> void:
	var state := _new()
	eq(state.placement_problem("pferch", 42.0, 0.0, 0.0), "PLACE_NEEDS_HERD", "ohne koppel")
	_koppel(state)
	eq(state.placement_problem("pferch", 42.0, 0.0, 0.0), "", "neben der koppel")


func test_a_repelled_raid_is_reported() -> void:
	var state := _new()
	var id := _koppel(state)
	state.sites[id].herd.dog = true
	var repelled := 0
	for i in 400:
		state.predators.quiet.clear()
		state.predators.raid(state, state.sites[id])
	for event: Dictionary in state.predators.log:
		if event.guard == "hund":
			eq(event.count, 0, "nichts gerissen")
			repelled += 1
	ok(repelled > 0, "der hund hat welche vertrieben")


func test_a_hired_hand_watches_even_when_there_is_nothing_to_do() -> void:
	var state := _new()
	var id := _koppel(state, 2, 4)
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 8.0 * 60.0
	var r: RefCounted = people.add_resident(Vector2(36, 0))
	r.money = 50.0
	state.set_recipe(id, "rind_schlachten")
	eq(people.hire(r.id, "hueten"), "", "angeheuert")
	for i in 120:
		people.advance(1.0)
	eq(state.tended.get(id, -1), state.day, "er passt auf")


func test_after_a_raid_the_pack_lingers_and_shooting_one_brings_peace() -> void:
	var state := _new()
	var id := _koppel(state)
	state.predators.stock = {"wolf": 30, "puma": 0, "baer": 0}
	while state.predators.packs.is_empty():
		state.predators.raid(state, state.sites[id])
	var pack: Dictionary = state.predators.packs.values()[0]
	eq(pack.species, "wolf")
	ok(Vector2(pack.x, pack.z).length() < 90.0, "in der nähe der koppel")
	state.inventory.add("gewehr", 1)
	state.inventory.add("patronen", 1)
	state.load_round("gewehr")
	state.wildlife.spread_degrees = 0.0
	state.wildlife.animals = {}
	state.wildlife.herds = {}
	var at: Vector2 = state.predators.member_at(pack, 0)
	var shot := state.fire(Vector3(at.x, 0.4, at.y + 40.0), Vector3(0, 0, -1))
	ok(shot.hit, "getroffen")
	eq(shot.species, "wolf")
	eq(state.predators.stock.wolf, 29, "einer weniger im gebiet")
	eq(state.carcasses.size(), 1, "kadaver")
	ok(state.predators.is_quiet(state, id), "an der koppel ist ruhe")
	eq(_raids_with_quiet(state, id), 0, "keine angriffe solange")
	state.day += 16
	ok(not state.predators.is_quiet(state, id), "nach gut zwei wochen kommen sie wieder")


func _raids_with_quiet(state: WorldState, id: int) -> int:
	state.predators.log.clear()
	for i in 300:
		state.predators.raid(state, state.sites[id])
	return state.predators.log.size()


func _skin(state: WorldState, species: String) -> void:
	state.carcasses[900] = {"species": species, "x": 0.0, "z": 0.0, "day": state.day}
	ok(state.butcher(900, 500.0), "abgezogen")


func test_skinning_gives_the_pelt_and_no_empty_piles() -> void:
	var state := _new()
	_skin(state, "wolf")
	eq(state.items.values().map(func(item: Dictionary) -> String: return item.good), ["wolfsfell"], "nur das fell")


func test_the_bounty_follows_history() -> void:
	var state := _new()
	var money := state.money
	_skin(state, "wolf")
	near(state.money, money, 0.001, "1865 zahlt keiner")
	state.day = (1883 - 1865) * 60
	_skin(state, "wolf")
	near(state.money, money + 1.0, 0.001, "1883: ein dollar je wolf")
	_skin(state, "baer")
	near(state.money, money + 9.0, 0.001, "acht je bär")
	state.day = (1888 - 1865) * 60
	_skin(state, "wolf")
	near(state.money, money + 9.0, 0.001, "1887 gestrichen")
	state.day = (1905 - 1865) * 60
	_skin(state, "wolf")
	near(state.money, money + 19.0, 0.001, "1905: zehn dollar")


func test_wolves_run_from_a_person() -> void:
	var state := _new()
	var id: int = state.predators.add_pack("wolf", Vector2(0, 30), 4, 99)
	var hits := 0.0
	for i in 200:
		hits += state.predators.update(0.1, Vector2.ZERO, 1.0)
	eq(hits, 0.0, "kein angriff")
	var pack: Dictionary = state.predators.packs[id]
	ok(Vector2(pack.x, pack.z).length() > 60.0, "geflohen")


func test_a_wounded_bear_charges_and_a_second_shot_kills_it() -> void:
	var state := _new()
	var id: int = state.predators.add_pack("baer", Vector2(0, 50), 1, 99)
	state.predators.strike(id, 0, state)
	ok(state.predators.packs.has(id), "ein treffer reicht nicht")
	eq(state.predators.packs[id].mode, "charge", "er greift an")
	var harm := 0.0
	for i in 100:
		harm += state.predators.update(0.1, Vector2.ZERO, 1.0)
	eq(harm, 45.0, "ein prankenhieb, dann lässt er ab")
	state.predators.strike(id, 0, state)
	ok(not state.predators.packs.has(id), "der zweite treffer tötet")


func test_a_bear_surprised_at_close_range_charges_but_not_from_afar() -> void:
	var state := _new()
	var close: int = state.predators.add_pack("baer", Vector2(0, 8), 1, 99)
	state.predators.update(0.01, Vector2.ZERO, 0.5)
	eq(state.predators.packs[close].mode, "charge", "überrascht")
	state.predators.packs.clear()
	var far: int = state.predators.add_pack("baer", Vector2(0, 25), 1, 99)
	state.predators.update(0.01, Vector2.ZERO, 1.0)
	eq(state.predators.packs[far].mode, "flee", "von weitem gehört: er geht")


func test_you_can_outlast_a_charge_by_getting_away() -> void:
	var state := _new()
	var id: int = state.predators.add_pack("puma", Vector2(0, 5), 1, 99)
	var harm := state.predators.update(0.01, Vector2.ZERO, 0.5)
	for i in 300:
		harm += state.predators.update(0.1, Vector2(1000, 0), 1.0)
	eq(harm, 0.0, "nicht erreicht")
	ok(state.predators.packs[id].mode != "charge", "er gibt auf")


func test_hunting_can_empty_the_area_and_light_hunting_does_not() -> void:
	var state := _new()
	state.predators.stock.wolf = 20
	state.predators.on_season(1)
	eq(state.predators.stock.wolf, 23, "20 × 0,3 × (1 − 20/40) = 3 junge")
	state.predators.stock.wolf = 0
	state.predators.on_season(1)
	eq(state.predators.stock.wolf, 0, "ausgerottet bleibt ausgerottet")


func test_packs_leave_after_two_days() -> void:
	var state := _new()
	state.predators.add_pack("wolf", Vector2(0, 100), 3, state.day + 2)
	state.predators.data.roam_chance = 0.0
	state.new_day(2)
	eq(state.predators.packs.size(), 1, "noch da")
	state.new_day(3)
	eq(state.predators.packs.size(), 0, "weitergezogen")


func test_predators_and_dog_survive_saving() -> void:
	var state := _new()
	var id := _koppel(state)
	state.sites[id].herd.dog = true
	state.predators.stock.wolf = 17
	state.predators.quiet[id] = 12
	state.predators.add_pack("baer", Vector2(20, 30), 1, 5)
	state.carcasses[900] = {"species": "wolf", "x": 1.0, "z": 2.0, "day": 0}
	var copy := _new()
	copy.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	eq(copy.predators.stock.wolf, 17, "bestand")
	ok(copy.predators.is_quiet(copy, id), "ruhe")
	eq(copy.predators.packs.size(), 1, "bär")
	ok(copy.sites[id].herd.dog, "hund")
	eq(copy.carcasses[900].species, "wolf", "kadaver")


func test_old_saves_without_predators_load() -> void:
	var state := _new()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	saved.erase("predators")
	var copy := _new()
	copy.from_dict(saved)
	eq(copy.predators.stock.wolf, 30, "startbestand")


# --- im spiel ---

func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame
	await tree.process_frame


func _setup() -> Node:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var main: Node = MainScene.instantiate()
	main.settings_path = PATH
	main.save_folder = "user://saves_predators_test"
	tree.root.add_child(main)
	await _frames(30)
	return main


func _done(main: Node) -> void:
	tree.paused = false
	Engine.max_fps = 0
	main.free()


func test_the_window_sells_a_dog_and_names_the_guards() -> void:
	var main := await _setup()
	var id := _koppel(main.state)
	main.state.money = 100.0
	main._on_special({"kind": "building", "site": id})
	await _frames(3)
	ok(main.panels._buttons.has("dog"), "knopf für den hund")
	main.panels._buttons["dog"].pressed.emit()
	await _frames(3)
	ok(main.state.sites[id].herd.dog, "hund gekauft")
	ok(not main.panels._buttons.has("dog"), "knopf weg")
	_done(main)


func test_the_window_says_why_a_job_at_the_paddock_waits() -> void:
	var main := await _setup()
	var id := _koppel(main.state, 2, 4)
	main.state.sites[id].herd.wool = 0.0
	main._on_special({"kind": "building", "site": id})
	await _frames(3)
	var texts := []
	for label: Label in main.panels.find_children("*", "Label", true, false):
		texts.append(label.text)
	ok(not texts.has(main.tr("PANEL_PAUSED")), "nicht das vorratsziel")
	ok(texts.has(main.tr("PANEL_WAIT_scheren")), "die wolle muss erst wachsen")
	_done(main)


func test_the_herd_spends_the_night_in_the_pen() -> void:
	var main := await _setup()
	var state: WorldState = main.state
	var id := _koppel(state, 0, 6)
	state.finish_site(state.start_site("pferch", 42.0, 0.0, 0.0))
	var view: Node = main.livestock_view
	view.viewer = func() -> Vector3: return Vector3.ZERO
	view.hour = func() -> float: return 23.0
	view.set_process(false)
	for i in 400:
		view._process(0.5)
	for animal: Dictionary in view._herds[id].schaf:
		var at := Vector2(animal.node.position.x, animal.node.position.z)
		ok(absf(at.x - 42.0) < 7.0 and absf(at.y) < 5.0, "nachts im pferch: %s" % at)
	view.hour = func() -> float: return 12.0
	for i in 400:
		view._process(0.5)
	for animal: Dictionary in view._herds[id].schaf:
		ok(animal.node.position.x < 32.0, "tags auf der weide")
	_done(main)


func test_news_of_the_night_are_still_there_in_the_morning() -> void:
	var main := await _setup()
	var id := _koppel(main.state)
	main.state.needs.values.rest = 10.0
	main._sleeping = true
	main.state.predators.log.append({"site": id, "species": "wolf", "victim": "schaf", "count": 2, "guard": ""})
	main.state.changed.emit("raid", id)
	main._sleeping = false
	main.state.predators.stock = {"wolf": 0, "puma": 0, "baer": 0}
	main.sleep()
	ok(main.hud.message_text().contains("Wölfe 2 Schafe"), "beim aufwachen: " + main.hud.message_text())
	_done(main)


func test_a_bear_hurts_the_player_and_is_drawn() -> void:
	var main := await _setup()
	var at := Vector2(main.player.position.x, main.player.position.z)
	var id: int = main.state.predators.add_pack("baer", at + Vector2(0, 3), 1, 99)
	main.state.predators.packs[id].mode = "charge"
	main.state.predators.packs[id].timer = 12.0
	var before: float = main.state.needs.values.health
	await _frames(40)
	ok(main.wildlife_view.predator_nodes.has(id), "gezeichnet")
	ok(main.state.needs.values.health <= before - 40.0, "verletzt")
	_done(main)
