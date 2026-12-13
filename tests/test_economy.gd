extends "res://tests/test_case.gd"
## geld, haushalte, laden und preise im tal.

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Economy = preload("res://sim/economy.gd")


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = [Vector2(12, 0), Vector2(16, 6), Vector2(18, -4), Vector2(20, 8)]
	state.rocks = []
	state.wagon_position = Vector2(-30, 0)
	return state


func _build(state: WorldState, building: String, x: float, z: float) -> int:
	var id := state.start_site(building, x, z, 0.0)
	state.finish_site(id)
	return id


func _people(state: WorldState) -> Population:
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 7.0 * 60.0
	return people


## lässt bis zur angegebenen stunde an tag `day` rechnen.
func _run_until(state: WorldState, people: Population, day: int, hour: float) -> void:
	var goal := day * 1440.0 + hour * 60.0
	while people.total_minutes < goal:
		var now := int((people.total_minutes + 1.0) / 1440.0)
		if now != state.day:
			state.new_day(now)
		people.advance(1.0)


func test_money_is_counted_in_cents() -> void:
	var state := _state()
	eq(state.money, 180.0)
	for i in 3:
		state.pay("laden", 0.1)
	eq(state.money, 180.3, "keine rundungsreste")
	eq(state.ledger.today.laden, 0.3, "bilanz")
	eq(Economy.text(state.money), "180,30")


func test_wages_become_savings() -> void:
	var state := _state()
	var people := _people(state)
	var r := people.add_resident(Vector2(0, 0))
	eq(people.hire(r.id, "faellen"), "")
	_run_until(state, people, 0, 19.0)
	eq(r.money, 1.48, "erspartes")
	eq(state.money, 178.52)
	eq(state.ledger.today.lohn, -1.48)


func test_tenants_pay_rent_for_their_bed() -> void:
	var state := _state()
	_build(state, "blockhuette", 0, 0)
	var people := _people(state)
	var r := people.add_resident(Vector2(0, 0))
	r.money = 1.0
	_run_until(state, people, 1, 8.5)
	eq(r.money, 0.75, "eine nacht in der blockhütte")
	eq(state.money, 180.25)


func test_the_shop_only_takes_food() -> void:
	var state := _state()
	var shop := _build(state, "laden", 0, 0)
	ok(state.accepts(shop, "brot"), "brot")
	ok(state.accepts(shop, "verpflegung"), "verpflegung")
	ok(not state.accepts(shop, "brett"), "keine bretter")


func test_people_with_money_buy_in_the_shop() -> void:
	var state := _state()
	var shop := _build(state, "laden", 0, 0)
	# zehn im regal: angebot gleich nachfrage, der preis bleibt
	state.storage_of(shop).add("verpflegung", 10)
	var people := _people(state)
	var buyer := people.add_resident(Vector2(0, 0))
	buyer.money = 2.0
	var poor := people.add_resident(Vector2(1, 0))
	_run_until(state, people, 1, 8.5)
	eq(buyer.money, 1.7, "bezahlt 0,30")
	eq(state.money, 180.3)
	eq(state.ledger.today.laden, 0.3)
	ok(poor.fed_day == 1 and poor.money == 0.0, "ohne geld isst man trotzdem")


func test_porters_keep_one_day_of_food_in_the_shop() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 20, 0)
	var shop := _build(state, "laden", 8, 0)
	state.storage_of(shed).add("verpflegung", 20)
	var people := _people(state)
	for i in 5:
		people.add_resident(Vector2(0, 0))
	var porter: RefCounted = people.residents.values()[0]
	eq(people.hire(porter.id, "tragen"), "")
	_run_until(state, people, 0, 12.0)
	# fünf leute, je 2 einheiten in einer verpflegung
	eq(state.storage_of(shop).count("verpflegung"), 3)


func test_prices_follow_supply_and_demand() -> void:
	var state := _state()
	eq(state.price("brot"), 0.3, "am anfang der grundpreis")
	state.new_day(1)
	near(state.price("brot"), 0.39, 0.001, "nichts da: 20 % richtung 2,5-fach")
	var shed := _build(state, "vorratsschuppen", 0, 0)
	state.storage_of(shed).add("brett", 200)
	for day in range(2, 30):
		state.new_day(day)
	near(state.price("brett"), 0.425, 0.002, "schwemme: halber preis")


func test_demand_is_what_was_used_in_five_days() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 0, 0)
	state.storage_of(shed).add("stein", 25)
	state.note_use("stein", 100)
	state.new_day(1)
	near(state.price("stein"), 0.15 + 0.2 * (0.3 - 0.15), 0.001, "wurzel aus 100/25 = 2-fach")
	for day in range(2, 15):
		state.new_day(day)
	ok(state.price("stein") < 0.15, "der verbrauch ist vergessen, es gilt das minimum 10")


func test_the_economy_is_saved() -> void:
	var state := _state()
	state.pay("laden", 0.45)
	state.note_use("brot", 7)
	state.new_day(1)
	var people := _people(state)
	var r := people.add_resident(Vector2(0, 0))
	r.money = 3.25
	var loaded := _state()
	loaded.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	eq(loaded.money, 180.45)
	eq(loaded.price("brot"), state.price("brot"))
	eq(loaded.ledger.yesterday.laden, 0.45)
	var folk := _people(loaded)
	folk.from_dict(JSON.parse_string(JSON.stringify(people.to_dict())))
	eq(folk.residents[r.id].money, 3.25)


func test_an_old_save_still_loads() -> void:
	var state := _state()
	var data := state.to_dict()
	data.money = 87
	for key in ["prices", "used", "ledger", "market", "wagon_load", "wagon_unload", "merchant"]:
		data.erase(key)
	var loaded := _state()
	loaded.from_dict(JSON.parse_string(JSON.stringify(data)))
	eq(loaded.money, 87.0)
	eq(loaded.price("brot"), 0.3)
