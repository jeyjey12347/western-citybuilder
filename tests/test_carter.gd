extends "res://tests/test_case.gd"
## der fuhrmann: ein bewohner fährt für lohn nach bozeman, ohne dass du mitfährst (design 9.10).

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Business = preload("res://sim/business.gd")
const Economy = preload("res://sim/economy.gd")
const Carter = preload("res://sim/carter.gd")


func _village() -> Dictionary:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wagon_position = Vector2(-20, 0)
	state.wagon_storage.counts.clear()
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 7.0 * 60.0
	var store := state.start_site("vorratsschuppen", 0, 0, 0.0)
	state.finish_site(store)
	var r: RefCounted = people.add_resident(Vector2(-18, 2))
	state.money = 300.0
	# genug essen im lager, damit nur die fahrt zählt
	state.storage_of(store).add("verpflegung", 40)
	return {"state": state, "people": people, "store": store, "r": r}


func _loaded(t: Dictionary, good: String, amount: int) -> void:
	t.state.wagon_storage.add(good, amount)
	t.state.set_wagon_load(good, true)


func _run_until(state: WorldState, people: Population, day: int, hour: float) -> void:
	var goal := day * 1440.0 + hour * 60.0
	while people.total_minutes < goal:
		var now := int((people.total_minutes + 1.0) / 1440.0)
		if now != state.day:
			state.new_day(now)
		people.advance(1.0)


func test_there_is_no_trip_when_there_is_nothing_to_do() -> void:
	var t := _village()
	eq(Carter.plan(t.state, t.people), {}, "kein plan")
	eq(t.people.hire(t.r.id, "fuhrmann"), "HIRE_NO_TRIP", "und also keine fahrt")


func test_he_sells_only_what_you_marked_for_sale() -> void:
	var t := _village()
	_loaded(t, "brett", 80)
	t.state.wagon_storage.add("moebel", 3)
	var plan: Dictionary = Carter.plan(t.state, t.people)
	eq(plan.get("sell", {}), {"brett": 80}, "nur die markierten bretter, möbel bleiben im wagen")


func test_a_small_load_is_not_worth_the_drive() -> void:
	var t := _village()
	_loaded(t, "brett", 2)
	eq(Carter.plan(t.state, t.people), {}, "zwei bretter lohnen die fahrt nicht")


func _crowd(t: Dictionary, extra: int) -> void:
	for i in extra:
		t.people.add_resident(Vector2(-18 + i, 6))


func test_he_goes_for_food_when_the_larder_runs_low() -> void:
	var t := _village()
	_crowd(t, 19)
	t.state.storage_of(t.store).remove("verpflegung", 40)
	var plan: Dictionary = Carter.plan(t.state, t.people)
	ok(plan.get("buy", {}).get("verpflegung", 0) > 0, "verpflegung gekauft")


func test_he_leaves_the_wages_in_the_till() -> void:
	var t := _village()
	_crowd(t, 19)
	t.state.storage_of(t.store).remove("verpflegung", 40)
	t.state.money = 20.0
	var plan: Dictionary = Carter.plan(t.state, t.people)
	ok(not plan.is_empty(), "für hungrige leute fährt er auch mit wenig geld")
	var cost := Economy.cost(t.state, plan.get("buy", {}))
	ok(cost <= 20.0 * 0.6 + 0.01, "höchstens 60 %% der kasse fürs essen: %.2f" % cost)


func test_he_fetches_what_the_trades_need_from_outside() -> void:
	var t := _village()
	var mill: int = t.state.start_site("muehle", 20, 0, 0.0)
	t.state.finish_site(mill)
	_loaded(t, "brett", 80)
	var plan: Dictionary = Carter.plan(t.state, t.people)
	ok(plan.buy.get("getreide", 0) > 0, "getreide für die mühle")


func test_he_stocks_the_shop_goods_when_a_shop_stands() -> void:
	var t := _village()
	var shop: int = t.state.start_site("laden", 10, 10, 0.0)
	t.state.finish_site(shop)
	_loaded(t, "brett", 80)
	var plan: Dictionary = Carter.plan(t.state, t.people)
	ok(plan.buy.get("whiskey", 0) > 0 and plan.buy.get("kleidung", 0) > 0, "whiskey und kleidung")
	ok(not plan.buy.has("kohle") or t.state.season() == 3, "kohle nur im winter")


func test_the_wagon_cannot_be_traded_while_it_is_away() -> void:
	var t := _village()
	_loaded(t, "brett", 80)
	t.state.wagon_away = true
	eq(t.state.trade({"brett": 80}, {}, false), "TRADE_WAGON_AWAY")


func test_he_walks_to_the_wagon_and_drives_off() -> void:
	var t := _village()
	_loaded(t, "brett", 80)
	var money: float = t.state.money
	eq(t.people.hire(t.r.id, "fuhrmann"), "", "angeheuert")
	_run_until(t.state, t.people, 0, 11.0)
	ok(t.state.wagon_away, "der wagen ist weg")
	eq(t.state.wagon_storage.count("brett"), 0, "bretter verkauft")
	ok(t.state.money > money, "geld in der kasse")
	eq(t.r.away, 0, "er ist seit tag 0 unterwegs")
	eq(t.state.trip.back, 2, "zurück an tag 2")


func test_while_he_is_away_nobody_else_can_drive() -> void:
	var t := _village()
	_loaded(t, "brett", 80)
	t.people.hire(t.r.id, "fuhrmann")
	_run_until(t.state, t.people, 0, 11.0)
	var other: RefCounted = t.people.add_resident(Vector2(-18, 3))
	eq(t.people.hire(other.id, "fuhrmann"), "HIRE_WAGON_AWAY")


func test_he_comes_back_after_two_days_and_is_paid() -> void:
	var t := _village()
	_loaded(t, "brett", 80)
	t.people.hire(t.r.id, "fuhrmann")
	_run_until(t.state, t.people, 0, 11.0)
	var money: float = t.state.money
	var savings: float = t.r.money
	_run_until(t.state, t.people, 1, 12.0)
	ok(t.state.wagon_away, "nach einem tag noch unterwegs")
	_run_until(t.state, t.people, 2, 12.0)
	ok(not t.state.wagon_away, "nach zwei tagen zurück")
	eq(t.r.away, -1, "und wieder im dorf")
	var wage: float = float(t.state.trip.wage)
	ok(wage > state_wage(t.state) * float(t.state.catalog.carter.base_days), "mehr als der tageslohn: dazu kommt die fracht")
	near(t.r.money - savings, wage, 0.02, "lohn für die fahrt")
	ok(money - t.state.money >= wage - 0.02, "aus deiner kasse")


func state_wage(state: WorldState) -> float:
	return state.wage()


func test_an_away_resident_does_not_eat_or_pay_rent() -> void:
	var t := _village()
	_loaded(t, "brett", 80)
	t.people.hire(t.r.id, "fuhrmann")
	_run_until(t.state, t.people, 0, 11.0)
	var food: int = t.state.storage_of(t.store).count("verpflegung")
	_run_until(t.state, t.people, 1, 12.0)
	eq(t.state.storage_of(t.store).count("verpflegung"), food, "unterwegs isst er nichts von deinem essen")


func test_a_standing_order_drives_again_only_when_it_pays() -> void:
	var t := _village()
	_loaded(t, "brett", 80)
	t.people.hire(t.r.id, "fuhrmann")
	t.people.set_standing(t.r.id, true)
	_run_until(t.state, t.people, 3, 12.0)
	ok(not t.state.wagon_away, "zurück")
	eq(t.state.trip.last, 0, "nur eine fahrt, nichts neues zu verkaufen")
	_loaded(t, "brett", 80)
	_run_until(t.state, t.people, 4, 12.0)
	ok(t.state.wagon_away or t.state.trip.last == 4, "mit neuer ladung fährt er wieder")


func test_a_long_idle_time_alone_justifies_a_trip() -> void:
	var t := _village()
	_loaded(t, "brett", 4)
	t.state.day = 25
	t.state.trip.last = 0
	ok(not Carter.plan(t.state, t.people).is_empty(), "nach 20 tagen ohne fahrt lohnt auch wenig")


func test_the_trip_is_saved_with_the_game() -> void:
	var t := _village()
	t.state.wagon_away = true
	t.state.trip = {"carter": t.r.id, "back": 5, "last": 3, "wage": 4.25}
	var copy := WorldState.new(Catalog.load_default())
	copy.from_dict(t.state.to_dict())
	ok(copy.wagon_away, "wagen unterwegs")
	eq([copy.trip.carter, copy.trip.back, copy.trip.last, copy.trip.wage], [t.r.id, 5, 3, 4.25])
	t.r.away = 4
	var again: RefCounted = t.people.add_resident(Vector2(0, 0))
	again.from_dict(t.r.to_dict())
	eq(again.away, 4)


func test_the_driver_is_gone_from_the_street_scene() -> void:
	const Crowd = preload("res://world/crowd.gd")
	var t := _village()
	t.r.away = 3
	ok(Crowd.hidden(t.r), "unterwegs ist er nicht zu sehen")
	t.r.away = -1
	ok(not Crowd.hidden(t.r) or t.r.activity == "schlafen", "zurück ist er zu sehen")


func test_a_trip_must_bring_in_at_least_twice_its_wage() -> void:
	var t := _village()
	_loaded(t, "brett", 5)
	var load := Economy.revenue(t.state, {"brett": 5})
	ok(load < 2.0 * Carter.wage_for_trip(t.state, {"brett": 5}, {}), "testvoraussetzung: kleine ladung")
	eq(Carter.plan(t.state, t.people), {}, "die fahrt würde den fuhrmann nicht einmal bezahlen")


func test_the_driver_is_paid_by_the_freight() -> void:
	var t := _village()
	var base: float = state_wage(t.state) * float(t.state.catalog.carter.base_days)
	near(Carter.wage_for_trip(t.state, {}, {}), base, 0.01, "ohne ladung nur der tageslohn")
	var small := Carter.wage_for_trip(t.state, {"brett": 20}, {})
	var big := Carter.wage_for_trip(t.state, {"brett": 80}, {"verpflegung": 40})
	ok(small > base and big > small, "mehr fracht, mehr lohn")
	# 20 bretter zu 8 kg und 12 cent je kilo für eine strecke von rund 35 meilen
	near(small, base + 20.0 * 8.0 * float(t.state.catalog.carter.freight), 0.01, "tageslohn plus fracht je kilo")


func test_a_small_village_can_afford_a_small_trip() -> void:
	var t := _village()
	_loaded(t, "brett", 20)
	var plan: Dictionary = Carter.plan(t.state, t.people)
	eq(plan.get("sell", {}), {"brett": 20}, "zwanzig bretter lohnen sich jetzt, weil der lohn mit der fracht wächst")


func test_the_wage_is_fixed_when_he_leaves() -> void:
	var t := _village()
	_loaded(t, "brett", 80)
	t.people.hire(t.r.id, "fuhrmann")
	_run_until(t.state, t.people, 0, 11.0)
	ok(t.state.wagon_away, "unterwegs")
	var wage: float = float(t.state.trip.wage)
	ok(wage > 0.0, "der lohn steht fest")
	t.state.wagon_storage.add("brett", 40)
	_run_until(t.state, t.people, 2, 12.0)
	near(float(t.state.trip.wage), wage, 0.001, "ändert sich unterwegs nicht")
