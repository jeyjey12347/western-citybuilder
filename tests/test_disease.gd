extends "res://tests/test_case.gd"
## viehseuchen (design 9.27): räude bei schafen, rauschbrand bei rindern.

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Business = preload("res://sim/business.gd")
const Disease = preload("res://sim/disease.gd")


func _new(sheep: int = 0, cattle: int = 0) -> Dictionary:
	var state := WorldState.new(Catalog.load_default())
	state.weather.still = true
	state.predators.clear()
	state.horse.position = Vector2(-140, -140)
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.wagon_position = Vector2(300, 300)
	state.money = 1000.0
	state.livestock.hard_years = []
	state.disease_rng.seed = 1
	var id := _koppel(state, 0.0, sheep, cattle)
	return {"state": state, "id": id, "herd": state.sites[id].herd}


func _koppel(state: WorldState, x: float, sheep: int, cattle: int) -> int:
	var id := state.start_site("koppel", x, 0.0, 0.0)
	state.finish_site(id)
	state.sites[id].herd.schaf = sheep
	state.sites[id].herd.rind = cattle
	return id


func _kinds(state: WorldState) -> Array:
	return state.livestock.log.map(func(e: Dictionary) -> String: return e.kind)


## lässt eine arbeit an der koppel genau einmal fertig werden.
func _work(state: WorldState, id: int, job: String) -> bool:
	state.set_recipe(id, job)
	for good: String in state.station_inputs(id):
		state.sites[id].input.add(good, int(state.station_inputs(id)[good]))
	return state.produce(id, 100000.0)


# --- räude ---

func test_bought_sheep_sometimes_bring_the_scab() -> void:
	var sick := 0
	for i in 200:
		var t := _new()
		t.state.disease_rng.seed = i
		t.state.livestock.buy(t.state, t.id, "schaf", 20)
		sick += int(t.herd.scab > 0.0)
	ok(sick > 12 and sick < 60, "%d von 200 herden" % sick)
	var cows := _new()
	for i in 40:
		cows.state.disease_rng.seed = i
		cows.state.livestock.buy(cows.state, cows.id, "rind", 1)
	eq(cows.herd.scab, 0.0, "rinder bringen keine schafräude")


func test_the_scab_spreads_and_is_seen_after_a_while() -> void:
	var t := _new(40)
	Disease.infect(t.herd)
	near(t.herd.scab, 1.0 / 40.0, 0.001, "ein schaf")
	ok(not Disease.visible(t.herd), "noch fällt nichts auf")
	for day in range(1, 31):
		t.state.new_day(day)
	ok(Disease.visible(t.herd) and t.herd.scab > 0.5, "nach einem halben jahr: %.2f" % t.herd.scab)
	eq(_kinds(t.state).count("scab"), 1, "einmal gemeldet")


func test_a_sick_flock_gives_less_wool_and_loses_sheep() -> void:
	var healthy := _new(40)
	var sick := _new(40)
	sick.herd.scab = 0.9
	for day in range(1, 41):
		healthy.state.livestock.new_day(healthy.state)
		sick.state.livestock.new_day(sick.state)
	eq(healthy.herd.schaf, 40, "gesund stirbt keines")
	ok(sick.herd.schaf < 38 and sick.herd.schaf > 20, "verluste: %d" % (40 - sick.herd.schaf))
	ok(sick.herd.wool < healthy.herd.wool * 0.5, "wolle %.1f statt %.1f" % [sick.herd.wool, healthy.herd.wool])


func test_sick_sheep_bring_half_and_later_nothing() -> void:
	var t := _new(40)
	t.herd.scab = 0.5
	t.herd.seen = true
	var before: float = t.state.money
	eq(t.state.livestock.sell(t.state, t.id, "schaf", 2), 2, "1865 noch zu verkaufen")
	near(t.state.money - before, 2.0 * t.state.livestock.price(t.state, "schaf") * 0.85 * 0.5, 0.01, "halber preis")
	t.state.day = (1884 - 1865) * 60
	eq(t.state.livestock.sell(t.state, t.id, "schaf", 2), 0, "quarantäne")
	t.herd.scab = 0.0
	t.herd.seen = false
	eq(t.state.livestock.sell(t.state, t.id, "schaf", 2), 2, "gesund wieder")


func test_two_dips_cure_and_one_does_not() -> void:
	var t := _new(40)
	t.herd.scab = 0.6
	t.herd.seen = true
	ok(_work(t.state, t.id, "baden"), "zwanzig schafe")
	eq(t.herd.dips, 0, "das erste bad ist erst halb fertig")
	ok(_work(t.state, t.id, "baden"), "die anderen zwanzig")
	eq(t.herd.dips, 1, "erstes bad fertig")
	near(t.herd.scab, 0.06, 0.001, "neun von zehn milben sind weg")
	ok(not _work(t.state, t.id, "baden"), "das zweite bad braucht abstand")
	t.state.day += 2
	_work(t.state, t.id, "baden")
	_work(t.state, t.id, "baden")
	eq(t.herd.scab, 0.0, "geheilt")
	ok("scab_cured" in _kinds(t.state), "gemeldet")
	ok(t.state.livestock.blocked(t.state, t.id, "baden"), "jetzt sind sie erst einmal geschützt")
	# zu spät: die milben sind wieder da
	var late := _new(20)
	late.herd.scab = 0.6
	_work(late.state, late.id, "baden")
	for day in range(1, 7):
		late.state.new_day(day)
	eq(late.herd.dips, 0, "das zweite bad ist verpasst")
	_work(late.state, late.id, "baden")
	ok(late.herd.scab > 0.0, "wieder nur das erste bad")


func test_the_neighbours_flock_catches_it() -> void:
	var caught := 0
	var far := 0
	for i in 10:
		var t := _new(40)
		var near_id := _koppel(t.state, 70.0, 40, 0)
		var far_id := _koppel(t.state, 700.0, 40, 0)
		t.state.disease_rng.seed = i
		# im herbst ziehen keine fremden herden durch
		t.state.day = 35
		t.herd.scab = 1.0
		for day in 20:
			Disease.contact(t.state)
		caught += int(t.state.sites[near_id].herd.scab > 0.0)
		far += int(t.state.sites[far_id].herd.scab > 0.0)
	ok(caught >= 4, "nachbar: %d von 10" % caught)
	eq(far, 0, "weit weg nicht")


# --- rauschbrand ---

func test_blackleg_was_worst_in_the_late_seventies() -> void:
	var t := _new(0, 10)
	var normal := Disease.blackleg_risk(t.state, t.herd, 1866)
	ok(Disease.blackleg_risk(t.state, t.herd, 1878) > normal * 2.0, "1875 bis 1880")
	near(Disease.blackleg_risk(t.state, t.herd, 1885), normal, 0.0001, "danach wieder normal")
	t.herd.shots = 100
	eq(Disease.blackleg_risk(t.state, t.herd, 1898), 0.0, "geimpft")
	var sheep := _new(10)
	eq(Disease.blackleg_risk(sheep.state, sheep.herd, 1878), 0.0, "ohne rinder nicht")


func test_a_carcass_left_lying_costs_more() -> void:
	var left := 0
	var burnt := 0
	for i in 30:
		var t := _new(0, 14)
		t.state.disease_rng.seed = i
		Disease.outbreak(t.state, t.state.sites[t.id])
		ok(t.herd.dead >= 1 and t.herd.rind == 14 - t.herd.dead, "tote rinder liegen auf der weide")
		var other := _new(0, 14)
		other.state.disease_rng.seed = i
		Disease.outbreak(other.state, other.state.sites[other.id])
		ok(_work(other.state, other.id, "kadaver"), "verbrannt")
		eq(other.herd.dead, 0, "weide sauber")
		for day in 15:
			t.state.day += 1
			other.state.day += 1
			Disease.herd_day(t.state, t.state.sites[t.id])
			Disease.herd_day(other.state, other.state.sites[other.id])
		ok(t.herd.soil > 0, "die weide bleibt verseucht")
		eq(other.herd.soil, 0, "die andere nicht")
		left += t.herd.rind
		burnt += other.herd.rind
	ok(left < burnt - 20, "liegen gelassen %d, verbrannt %d rinder übrig" % [left, burnt])


func test_vaccination_starts_in_1897() -> void:
	var t := _new(0, 10)
	ok(not _work(t.state, t.id, "impfen"), "1865 gibt es keinen impfstoff")
	ok(not Disease.offered(t.state, t.id, "impfen"), "und keinen knopf")
	t.state.day = (1897 - 1865) * 60
	ok(Disease.offered(t.state, t.id, "impfen"), "ab 1897")
	ok(_work(t.state, t.id, "impfen"), "geimpft")
	eq(Disease.blackleg_risk(t.state, t.herd, 1897), 0.0, "sicher")
	ok(t.state.livestock.blocked(t.state, t.id, "impfen"), "ein jahr lang")
	t.state.day += 61
	ok(Disease.blackleg_risk(t.state, t.herd, 1898) > 0.0, "nach einem jahr wieder fällig")


# --- leute ---

func test_a_herder_fetches_the_dip_himself() -> void:
	var t := _new(20)
	var state: WorldState = t.state
	state.wagon_position = Vector2(-60, 0)
	t.herd.scab = 0.5
	state.set_recipe(t.id, "baden")
	state.drop("raeudebad", 1, 40.0, 6.0)
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 8.0 * 60.0
	var r: RefCounted = people.add_resident(Vector2(38, 4))
	eq(people.hire(r.id, "hueten"), "", "angestellt")
	for i in 400:
		people.advance(1.0)
	eq(t.herd.dips, 1, "erstes bad")


func test_a_farmer_looks_after_his_own_flock() -> void:
	var t := _new(30, 4)
	var state: WorldState = t.state
	state.sites[t.id].business = {"owner": 1, "cash": 20.0, "broke": 0, "sales": 0.0}
	t.herd.scab = 0.4
	t.herd.dead = 1
	var cost: float = 4.0 * state.buy_price("raeudebad") + state.price("stamm")
	for day in range(1, 8):
		state.new_day(day)
	eq(t.herd.scab, 0.0, "geheilt")
	eq(t.herd.dead, 0, "kadaver weg")
	near(20.0 - state.sites[t.id].business.cash, cost, 0.3, "vier pakete und ein stamm aus seiner kasse")


func test_a_farmer_does_not_bathe_healthy_sheep() -> void:
	var t := _new(30, 4)
	t.state.sites[t.id].business = {"owner": 1, "cash": 20.0, "broke": 0, "sales": 0.0}
	for job: String in Disease.JOBS:
		ok(t.state.livestock.blocked(t.state, t.id, job), "das erledigt er nebenbei: " + job)
	t.state.new_day(1)
	eq(t.state.sites[t.id].business.cash, 20.0, "kein geld für gesunde schafe")


func test_old_saves_and_new_ones() -> void:
	var t := _new(30, 4)
	t.herd.scab = 0.4
	t.herd.dips = 1
	t.herd.dead = 2
	t.herd.soil = 90
	t.herd.dog = false
	var data: Dictionary = JSON.parse_string(JSON.stringify(t.state.to_dict()))
	var copy: WorldState = _new().state
	copy.from_dict(data)
	eq(copy.sites[t.id].herd, t.herd, "alles wieder da")
	for entry: Dictionary in data.sites:
		for key: String in ["scab", "seen", "bath", "dips", "dip_day", "safe", "dead", "dead_day", "soil", "shots"]:
			entry.herd.erase(key)
	copy.from_dict(data)
	eq(copy.sites[t.id].herd.scab, 0.0, "alte spielstände sind gesund")
	copy.new_day(copy.day + 1)


# --- im spiel ---

func _main() -> Node:
	var main: Node = preload("res://main.tscn").instantiate()
	main.settings_path = "user://settings_disease_test.cfg"
	main.save_folder = "user://saves_disease_test"
	tree.root.add_child(main)
	for i in 10:
		await tree.physics_frame
	await tree.process_frame
	main.state.weather.still = true
	return main


func test_you_see_it_on_the_pasture_and_in_the_window() -> void:
	var main := await _main()
	var state: WorldState = main.state
	var at: Vector3 = main.player.position
	var id: int = state.start_site("koppel", at.x, at.z - 45.0, 0.0)
	state.finish_site(id)
	state.sites[id].herd.schaf = 10
	state.sites[id].herd.rind = 5
	main.run_test_aid("sick")
	var herd: Dictionary = state.sites[id].herd
	ok(Disease.visible(herd) and herd.dead > 0, "beides ausgebrochen")
	await tree.process_frame
	await tree.process_frame
	eq(main.livestock_view.shown_sick(id), ceili(herd.scab * herd.schaf), "schafe mit kahlen stellen")
	eq(main.livestock_view.shown_dead(id), herd.dead, "tote rinder")
	ok(main.hud.message_text().contains("Rauschbrand") or main.hud.message_text().contains("Räude"), "meldung: " + main.hud.message_text())
	main.panels.open_station(id)
	var text := ""
	for node: Node in main.panels.find_children("*", "Label", true, false):
		text += (node as Label).text + "\n"
	ok(text.contains("Räude"), "zustand der schafe im fenster")
	ok(text.contains("Rauschbrand"), "tote rinder im fenster")
	ok(main.panels._buttons.has("recipe:baden") and main.panels._buttons.has("recipe:kadaver"), "knöpfe")
	ok(not main.panels._buttons.has("recipe:impfen"), "impfen gibt es 1865 noch nicht")
	main.panels.close()
	main.free()
