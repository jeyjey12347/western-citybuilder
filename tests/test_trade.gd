extends "res://tests/test_case.gd"
## handel mit aussen: bozeman, markttiefe, träger am wagen, händler.

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wagon_position = Vector2(-6, 0)
	return state


func _build(state: WorldState, building: String, x: float, z: float) -> int:
	var id := state.start_site(building, x, z, 0.0)
	state.finish_site(id)
	return id


func _people(state: WorldState) -> Population:
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 7.0 * 60.0
	return people


func _run_until(people: Population, day: int, hour: float) -> void:
	var goal := day * 1440.0 + hour * 60.0
	while people.total_minutes < goal:
		people.advance(1.0)


func test_outside_you_sell_low_and_buy_high() -> void:
	var state := _state()
	near(state.sell_price("brett"), 0.68, 0.0001, "80 %")
	near(state.buy_price("nagelpaket"), 0.625, 0.0001, "125 %")


func test_a_flooded_market_pays_less_and_recovers() -> void:
	var state := _state()
	state.wagon_storage.counts.clear()
	state.wagon_storage.add("brett", 100)
	eq(state.trade({"brett": 100}, {}), "")
	near(state.sell_price("brett"), 0.51, 0.0001, "nach 100 brettern 25 % weniger")
	# 100 bretter zwischen 0,68 und 0,51 je stück
	near(state.money, 180.0 + 59.18, 0.02, "erlös")
	state.new_day(1)
	near(state.sell_price("brett"), 0.68 * pow(0.75, 0.7), 0.0001, "30 % erholt")


## stühle und tische müssen mehr bringen als die bretter, aus denen sie sind.
func test_joinery_pays_more_than_selling_the_boards() -> void:
	var state := _state()
	var material: float = 6 * state.sell_price("brett") + state.buy_price("nagelpaket")
	ok(state.sell_price("moebel") > material, "möbel %.2f, material %.2f" % [state.sell_price("moebel"), material])


func test_a_trade_moves_goods_in_and_out_of_the_wagon() -> void:
	var state := _state()
	state.wagon_storage.add("brett", 30)
	var nails := state.wagon_storage.count("nagelpaket")
	eq(state.trade({"brett": 30}, {"nagelpaket": 20}), "")
	eq(state.wagon_storage.count("brett"), 0)
	eq(state.wagon_storage.count("nagelpaket"), nails + 20)
	ok(state.money > 180.0 and state.ledger.today.handel > 0.0, "30 bretter bringen mehr als 20 nägel kosten")


func test_what_cannot_be_traded() -> void:
	var state := _state()
	var before := state.wagon_storage.counts.duplicate()
	eq(state.trade({}, {}), "TRADE_NOTHING")
	eq(state.trade({"brett": 1}, {}), "TRADE_NOT_IN_WAGON")
	eq(state.trade({}, {"stamm": 1}), "TRADE_NOT_SOLD")
	eq(state.trade({}, {"werkzeug": 40}), "TRADE_NO_MONEY")
	eq(state.trade({}, {"kohle": 100}), "TRADE_TOO_HEAVY")
	eq(state.money, 180.0, "nichts passiert")
	eq(state.wagon_storage.counts, before)


func test_porters_load_the_wagon_with_what_you_mark() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 10, 0)
	state.storage_of(shed).add("brett", 9)
	state.storage_of(shed).add("stein", 2)
	state.set_wagon_load("brett", true)
	var people := _people(state)
	var r := people.add_resident(Vector2(0, 0))
	eq(people.hire(r.id, "tragen"), "")
	_run_until(people, 0, 12.0)
	eq(state.wagon_storage.count("brett"), 9, "bretter im wagen")
	eq(state.storage_of(shed).count("stein"), 2, "steine bleiben")


func test_porters_unload_only_if_allowed() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 10, 0)
	var people := _people(state)
	var r := people.add_resident(Vector2(0, 0))
	eq(people.hire(r.id, "tragen"), "")
	var iron := state.wagon_storage.count("roheisen")
	_run_until(people, 0, 9.0)
	eq(state.wagon_storage.count("roheisen"), iron, "ohne erlaubnis bleibt alles im wagen")
	state.wagon_unload = true
	_run_until(people, 0, 16.0)
	eq(state.wagon_storage.count("roheisen"), 0, "ausgeladen")
	eq(state.storage_of(shed).count("roheisen"), iron)


func _settlement(state: WorldState) -> Population:
	_build(state, "brunnen", 20, 20)
	for i in 3:
		_build(state, "blockhuette", i * 10.0, -20)
	var people := _people(state)
	for i in 11:
		people.add_resident(Vector2(0, 0))
	return people


func test_the_merchant_visits_a_settlement_every_fourth_day() -> void:
	var state := _state()
	var people := _people(state)
	state.new_day(4)
	ok(not state.merchant_here(10.0), "ein lager ist ihm zu klein")
	state = _state()
	people = _settlement(state)
	ok(people.count() == 11 and state.is_settlement(), "siedlung")
	state.new_day(3)
	ok(not state.merchant_here(10.0), "tag 3")
	state.new_day(4)
	ok(state.merchant_here(10.0), "tag 4")
	ok(not state.merchant_here(7.0) and not state.merchant_here(19.0), "nur von 8 bis 18 uhr")


func test_the_merchant_carries_limited_goods() -> void:
	var state := _state()
	var people := _settlement(state)
	ok(people.count() == 11, "leute da")
	state.new_day(4)
	var nails: int = state.merchant.stock.nagelpaket
	ok(nails > 0, "er hat nägel")
	eq(state.trade({}, {"nagelpaket": nails + 1}, true), "TRADE_MERCHANT_STOCK")
	eq(state.trade({}, {"nagelpaket": nails}, true), "")
	eq(state.merchant.stock.nagelpaket, 0)


func test_nothing_reaches_the_wagon_while_it_is_away() -> void:
	var state := _state()
	var shed := _build(state, "vorratsschuppen", 10, 0)
	state.storage_of(shed).add("brett", 9)
	state.set_wagon_load("brett", true)
	state.wagon_away = true
	var people := _people(state)
	var r := people.add_resident(Vector2(0, 0))
	eq(people.hire(r.id, "tragen"), "")
	_run_until(people, 0, 12.0)
	eq(state.storage_of(shed).count("brett"), 9)
