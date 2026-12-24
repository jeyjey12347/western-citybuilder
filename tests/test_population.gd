extends "res://tests/test_case.gd"

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")

const DAY := 1440.0


func _flat(_x: float, _z: float) -> float:
	return 0.0


func _new() -> Population:
	var state := WorldState.new(Catalog.load_default())
	# hier zählen die regeln ohne wetter; was es anrichtet, prüft test_hardship.gd
	state.weather.still = true
	state.height_at = _flat
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = [Vector2(12, 0), Vector2(16, 6)]
	state.rocks = []
	state.wagon_position = Vector2.ZERO
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 7.0 * 60.0
	return people


func _run(people: Population, minutes: int) -> void:
	for i in minutes:
		people.advance(1.0)


func _finished(people: Population, building: String, x: float, z: float) -> int:
	var state: WorldState = people.state
	var id := state.start_site(building, x, z, 0.0)
	for part in state.sites[id].parts.size():
		state.sites[id].placed[part] = true
	return id


func test_a_person_has_name_origin_traits_and_story() -> void:
	var people := _new()
	var r: RefCounted = people.add_resident(Vector2.ZERO)
	ok(r.first != "" and r.last != "", "name")
	ok(r.age >= 18 and r.age <= 60, "alter")
	eq(r.traits.size(), 2, "zwei eigenschaften")
	ok(r.traits[0] != r.traits[1], "doppelte eigenschaft")
	ok(r.story.length() > 40 and not "{" in r.story, "geschichte: " + r.story)
	eq(people.data.origins.size(), 10, "herkünfte")
	eq(people.data.traits.size(), 16, "eigenschaften")


func test_same_seed_gives_the_same_people() -> void:
	eq(_new().add_resident(Vector2.ZERO).full_name(), _new().add_resident(Vector2.ZERO).full_name(), "wiederholbar")


func test_the_day_follows_the_plan() -> void:
	var people := _new()
	var r: RefCounted = people.add_resident(Vector2.ZERO)
	var expected := {5: "schlafen", 6: "aufstehen", 9: "arbeiten", 12: "essen", 15: "arbeiten", 20: "feuer", 23: "schlafen"}
	for hour: int in expected:
		eq(people.plan(r, hour * 60.0), expected[hour], "um %d uhr" % hour)
	eq(people.plan(r, 6.0 * DAY + 9.0 * 60.0), "frei", "sonntag")


func test_walking_takes_time() -> void:
	var people := _new()
	var r: RefCounted = people.add_resident(Vector2(50, 0))
	_run(people, 10)
	var walked: float = 50.0 - r.position.distance_to(Vector2.ZERO)
	ok(walked > 5.0 and walked <= 14.5, "nach 10 minuten %.1f m gegangen" % walked)


func test_a_hired_person_fells_trees_and_is_paid_in_the_evening() -> void:
	var people := _new()
	var r: RefCounted = people.add_resident(Vector2(8, 0))
	eq(people.hire(r.id, "faellen"), "", "angeheuert")
	_run(people, 120)
	ok(people.state.felled.size() >= 1, "kein baum gefällt")
	near(people.state.tools.axt, 100.0, 0.001, "eigenes werkzeug")
	eq(people.state.money, 180.0, "noch nicht bezahlt")
	_run(people, 12 * 60)
	eq(people.state.money, 178.52, "ein tagelohn")
	eq(r.order, "", "feierabend")


func test_without_money_the_wage_stays_unpaid() -> void:
	var people := _new()
	var r: RefCounted = people.add_resident(Vector2(8, 0))
	people.state.money = 0
	people.hire(r.id, "faellen")
	_run(people, 12 * 60)
	eq([people.state.money, r.opinion], [0.0, -15], "geld und meinung")


func test_nobody_is_hired_after_work_or_on_sunday() -> void:
	var people := _new()
	var r: RefCounted = people.add_resident(Vector2.ZERO)
	people.total_minutes = 19.0 * 60.0
	eq(people.hire(r.id, "faellen"), "HIRE_TOO_LATE", "abends")
	people.total_minutes = 6.0 * DAY + 9.0 * 60.0
	eq(people.hire(r.id, "faellen"), "HIRE_SUNDAY", "sonntags")


func test_two_workers_never_share_a_tree() -> void:
	var people := _new()
	var a: RefCounted = people.add_resident(Vector2(8, 0))
	var b: RefCounted = people.add_resident(Vector2(8, 1))
	people.hire(a.id, "faellen")
	people.hire(b.id, "faellen")
	_run(people, 12)
	ok(a.job_key != b.job_key and a.job_key != "", "beide am selben baum: %s %s" % [a.job_key, b.job_key])


func test_workers_carry_material_and_build() -> void:
	var people := _new()
	var state: WorldState = people.state
	var site := state.start_site("lagerfeuer", 4.0, 4.0, 0.0)
	state.drop("stamm", 2, 10.0, 10.0)
	var r: RefCounted = people.add_resident(Vector2(8, 8))
	people.hire(r.id, "bauen")
	_run(people, 180)
	ok(state.sites[site].complete(), "feuer nicht gebaut")
	eq(state.items.size(), 0, "stämme verbraucht")


func test_fetching_brings_material_to_the_pile() -> void:
	var people := _new()
	var state: WorldState = people.state
	var site := state.start_site("blockhuette", 30.0, 30.0, 0.0)
	state.drop("stamm", 2, 10.0, 10.0)
	var r: RefCounted = people.add_resident(Vector2(8, 8))
	people.hire(r.id, "holen")
	_run(people, 240)
	eq(state.sites[site].pile.get("stamm", 0), 2, "auf dem stapel")
	eq(state.sites[site].placed.size(), 0, "nicht gebaut")


func test_vanished_work_does_not_stall_a_worker() -> void:
	var people := _new()
	var r: RefCounted = people.add_resident(Vector2(0, 0))
	people.hire(r.id, "faellen")
	_run(people, 3)
	var first: String = r.job_key
	var tree := int(first.get_slice(":", 1))
	people.state.felled[tree] = 0
	_run(people, 3)
	ok(r.job_key != first, "hängt am verschwundenen baum")


func test_newcomers_need_a_free_bed() -> void:
	var people := _new()
	_run(people, 3 * int(DAY))
	eq(people.residents.size(), 0, "niemand ohne bett")
	_finished(people, "zelt", 6.0, 6.0)
	_run(people, int(DAY))
	eq(people.residents.size(), 1, "ein freies bett (eins gehört dir)")
	_run(people, 3 * int(DAY))
	eq(people.residents.size(), 1, "kein bett mehr frei")
	_finished(people, "blockhuette", -12.0, 6.0)
	_run(people, 40 * int(DAY))
	eq(people.residents.size(), 5, "alle betten belegt")
	for r: RefCounted in people.residents.values():
		ok(r.home >= 0, "ohne wohnung")


func test_satisfaction_follows_home_work_and_company() -> void:
	var people := _new()
	var r: RefCounted = people.add_resident(Vector2.ZERO)
	var homeless := people.satisfaction(r)
	_finished(people, "blockhuette", 6.0, 6.0)
	people.assign_homes()
	ok(people.satisfaction(r) > homeless + 10.0, "hütte zählt nicht: %.0f %.0f" % [homeless, people.satisfaction(r)])
	ok(homeless >= 30.0 and homeless <= 55.0, "obdachlos: %.0f" % homeless)


func test_eight_miserable_days_and_they_leave() -> void:
	var people := _new()
	var r: RefCounted = people.add_resident(Vector2.ZERO)
	for i in 7:
		people.judge(r, 25.0)
	eq(people.residents.size(), 1, "nach 7 tagen noch da")
	people.judge(r, 25.0)
	eq(people.residents.size(), 0, "nach 8 tagen weg")


func test_requests_change_the_opinion() -> void:
	var people := _new()
	var a: RefCounted = people.add_resident(Vector2.ZERO)
	a.request = {"good": "verpflegung", "amount": 2}
	eq(people.fulfil(a.id), "REQUEST_MISSING", "nichts dabei")
	people.state.inventory.add("verpflegung", 5)
	eq(people.fulfil(a.id), "", "erfüllt")
	eq([a.opinion, people.state.inventory.count("verpflegung"), a.request], [10, 3, {}], "danach")
	a.request = {"good": "brett", "amount": 3}
	people.decline(a.id)
	eq(a.opinion, 5, "abgelehnt")


func test_people_survive_saving() -> void:
	var people := _new()
	var r: RefCounted = people.add_resident(Vector2(8, 0))
	people.hire(r.id, "faellen")
	_run(people, 30)
	var copy := _new()
	copy.from_dict(JSON.parse_string(JSON.stringify(people.to_dict())))
	eq(copy.to_dict(), people.to_dict(), "gleicher zustand")
	eq(copy.residents[r.id].full_name(), r.full_name(), "name")


func test_five_hundred_people_are_cheap_to_simulate() -> void:
	var people := _new()
	people.spawn_test(500)
	var start := Time.get_ticks_usec()
	for i in 1200:
		people.advance(1.0 / 120.0)
	var per_frame := (Time.get_ticks_usec() - start) / 1000.0 / 1200.0
	print("   500 bewohner: %.3f ms rechenzeit je bild" % per_frame)
	ok(per_frame < 1.5, "%.2f ms je bild" % per_frame)
	eq(people.to_dict().residents.size(), 0, "testbewohner werden nicht gespeichert")


# --- 5.7: zuzug nur, wenn die bewohner satt sind und das geld und das essen reichen ---

func _town_of(count: int) -> Population:
	var people := _new()
	for i in 3:
		_finished(people, "blockhuette", -12.0 + i * 14.0, 6.0)
	for i in count:
		people.add_resident(Vector2(i, 3))
	people.state.money = 0.0
	people.state.town.cash = 0.0
	return people


func _feed(people: Population, share: float, day: int) -> void:
	var n := 0
	for r: RefCounted in people.residents.values():
		r.fed_day = day if n < int(round(share * people.residents.size())) else -9
		n += 1


func test_growth_is_never_held_back_in_a_small_camp() -> void:
	var people := _town_of(5)
	eq(people.growth_held(10), "", "unter sechs bewohnern kommen alle")


func test_growth_waits_until_seventy_percent_are_fed() -> void:
	var people := _town_of(10)
	people.state.money = 1000.0
	people.state.drop("verpflegung", 200, 0.0, 0.0)
	_feed(people, 0.6, 10)
	eq(people.growth_held(10), "fed", "nur sechs von zehn satt")
	_feed(people, 0.7, 10)
	eq(people.growth_held(10), "", "sieben von zehn reichen")


func test_growth_waits_for_a_wage_cushion_of_three_days() -> void:
	var people := _town_of(10)
	people.state.drop("verpflegung", 200, 0.0, 0.0)
	_feed(people, 1.0, 10)
	eq(people.growth_held(10), "wages", "kein geld")
	var need: float = 3.0 * people.state.wage() * 11.0
	people.state.money = need - 1.0
	eq(people.growth_held(10), "wages", "knapp zu wenig")
	people.state.money = need - 1.0
	people.state.town.cash = 2.0
	eq(people.growth_held(10), "", "die stadtkasse zählt mit")


func test_growth_waits_for_a_food_reserve() -> void:
	var people := _town_of(10)
	people.state.money = 1000.0
	_feed(people, 1.0, 10)
	eq(people.growth_held(10), "food", "kein essen im lager")
	# eine verpflegung sättigt für zwei tage: drei tage für elf esser sind 33 nahrungseinheiten
	people.state.drop("verpflegung", 16, 0.0, 0.0)
	eq(people.growth_held(10), "food", "32 einheiten fehlen noch eine")
	people.state.drop("verpflegung", 1, 0.0, 0.0)
	eq(people.growth_held(10), "", "34 einheiten reichen")


func test_newcomers_stay_away_while_growth_is_held() -> void:
	var people := _town_of(10)
	_feed(people, 1.0, 5)
	people._arrival_pool = 0.0
	for day in range(5, 15):
		people._new_day(day)
	eq(people._arrival_pool, 0.0, "kein zuzug ohne geld und essen")
	eq(people.eaters(), 10, "niemand kommt")
	ok(people.growth_note != "", "der grund wird gemerkt")
