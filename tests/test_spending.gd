extends "res://tests/test_case.gd"
## was die bewohner von ihrem lohn ausgeben: kleidung, whiskey, heizen im winter (design 9.10).

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Business = preload("res://sim/business.gd")
const Economy = preload("res://sim/economy.gd")


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wagon_position = Vector2(-60, 0)
	state.wagon_storage.counts.clear()
	return state


func _village() -> Dictionary:
	var state := _state()
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 7.0 * 60.0
	var shop := state.start_site("laden", 10, 0, 0.0)
	state.finish_site(shop)
	var r: RefCounted = people.add_resident(Vector2(2, 4))
	r.money = 100.0
	return {"state": state, "people": people, "shop": shop, "r": r}


func test_the_shop_sells_clothes_whiskey_and_coal() -> void:
	var state := _state()
	var sells: Array = state.catalog.buildings.laden.sells
	for good: String in ["kleidung", "whiskey", "kohle"]:
		ok(good in sells, good + " im laden")
		ok(state.catalog.goods[good].get("import", false), good + " kommt aus bozeman")
	ok(state.catalog.goods.kleidung.price > 0.0 and state.catalog.goods.whiskey.price > 0.0, "preise da")


func test_the_bozeman_merchant_carries_them() -> void:
	for good: String in ["kleidung", "whiskey", "kohle"]:
		ok(Economy.MERCHANT_STOCK.get(good, 0) > 0, good + " beim händler")


func test_a_resident_buys_clothes_when_the_shop_has_them() -> void:
	var t := _village()
	var state: WorldState = t.state
	var r: RefCounted = t.r
	state.storage_of(t.shop).add("kleidung", 3)
	var before: float = r.money
	t.people._spend(r, 10)
	eq(state.storage_of(t.shop).count("kleidung"), 2, "ein satz kleidung weg")
	near(r.money, before - state.price("kleidung"), 0.001, "bezahlt zum ladenpreis")
	near(state.ledger.today.get("laden", 0.0), state.price("kleidung"), 0.001, "das geld geht in deine kasse")
	eq(r.bought.kleidung, 10, "gemerkt, wann")


func test_clothes_wear_out_slowly() -> void:
	var t := _village()
	var state: WorldState = t.state
	state.storage_of(t.shop).add("kleidung", 3)
	t.people._spend(t.r, 10)
	t.people._spend(t.r, 11)
	eq(state.storage_of(t.shop).count("kleidung"), 2, "nicht schon wieder")
	t.people._spend(t.r, 10 + int(state.catalog.goods.kleidung.habit.every))
	eq(state.storage_of(t.shop).count("kleidung"), 1, "nach der tragezeit ein neuer satz")


func test_nothing_in_the_shop_nothing_bought_and_nothing_lost() -> void:
	var t := _village()
	var before: float = t.r.money
	t.people._spend(t.r, 10)
	eq(t.r.money, before)
	ok(not t.r.bought.has("kleidung"), "nichts gekauft, also nicht gemerkt")


func test_a_poor_resident_keeps_his_money_for_food() -> void:
	var t := _village()
	var state: WorldState = t.state
	state.storage_of(t.shop).add("kleidung", 3)
	t.r.money = state.price("kleidung") + 0.5
	t.people._spend(t.r, 10)
	eq(state.storage_of(t.shop).count("kleidung"), 3, "für essen und miete muss etwas bleiben")


func test_whiskey_is_a_small_regular_pleasure() -> void:
	var t := _village()
	var state: WorldState = t.state
	state.storage_of(t.shop).add("whiskey", 10)
	t.people._spend(t.r, 10)
	eq(state.storage_of(t.shop).count("whiskey"), 9)
	t.people._spend(t.r, 11)
	eq(state.storage_of(t.shop).count("whiskey"), 9, "nicht jeden tag")
	t.people._spend(t.r, 10 + int(state.catalog.goods.whiskey.habit.every))
	eq(state.storage_of(t.shop).count("whiskey"), 8)


func test_heating_coal_is_only_bought_in_winter() -> void:
	var t := _village()
	var state: WorldState = t.state
	state.storage_of(t.shop).add("kohle", 5)
	t.people._spend(t.r, 5)
	eq(state.storage_of(t.shop).count("kohle"), 5, "im frühling heizt keiner")
	state.day = 3 * state.catalog.days_per_season + 1
	t.people._spend(t.r, state.day)
	eq(state.storage_of(t.shop).count("kohle"), 4, "im winter schon")


func test_money_goes_to_the_owner_of_a_private_shop() -> void:
	var t := _village()
	var state: WorldState = t.state
	var owner: RefCounted = t.people.add_resident(Vector2(3, 3))
	state.sites[t.shop].business = {"owner": owner.id, "deal": "pacht", "cash": 10.0, "broke": 0, "sales": 0.0, "season_sales": 0.0}
	state.storage_of(t.shop).add("whiskey", 2)
	t.people._spend(t.r, 10)
	near(state.sites[t.shop].business.cash, 10.0 + state.price("whiskey") * float(state.catalog.business.shop_markup), 0.001)


func test_every_day_spending_is_part_of_the_new_day() -> void:
	var t := _village()
	var state: WorldState = t.state
	state.storage_of(t.shop).add("whiskey", 4)
	state.new_day(1)
	t.people._new_day(1)
	eq(state.storage_of(t.shop).count("whiskey"), 3)


func test_what_was_bought_survives_saving() -> void:
	var t := _village()
	t.r.bought = {"kleidung": 12}
	var copy: RefCounted = t.people.add_resident(Vector2(0, 0))
	copy.from_dict(t.r.to_dict())
	eq(copy.bought.kleidung, 12)
	eq(typeof(copy.bought.kleidung), TYPE_INT)


func test_a_private_shop_orders_what_the_villagers_buy() -> void:
	var t := _village()
	var state: WorldState = t.state
	for i in 7:
		t.people.add_resident(Vector2(i, 6))
	var owner: RefCounted = t.people.add_resident(Vector2(3, 3))
	state.sites[t.shop].business = {"owner": owner.id, "deal": "pacht", "cash": 100.0, "broke": 0, "sales": 0.0, "season_sales": 0.0}
	Business._order(state, t.people, state.sites[t.shop])
	ok(state.storage_of(t.shop).count("kleidung") > 0, "kleidung bestellt")
	ok(state.storage_of(t.shop).count("whiskey") > 0, "whiskey bestellt")
	ok(state.sites[t.shop].business.cash < 100.0, "und bezahlt")


func test_haulers_stock_the_shop_with_what_villagers_buy() -> void:
	const Hauling = preload("res://sim/hauling.gd")
	var t := _village()
	var state: WorldState = t.state
	var shed := state.start_site("vorratsschuppen", 0, 0, 0.0)
	state.finish_site(shed)
	state.storage_of(shed).add("whiskey", 20)
	state.storage_of(shed).add("kohle", 20)
	for i in 4:
		t.people.add_resident(Vector2(i, 6))
	eq(Hauling.room(t.people, "store:%d" % t.shop, "whiskey"), 10, "für zehn tage: fünf bewohner, alle fünf tage eine flasche")
	eq(Hauling.room(t.people, "store:%d" % t.shop, "kohle"), 0, "kohle nur im winter")
	state.day = 3 * state.catalog.days_per_season
	ok(Hauling.room(t.people, "store:%d" % t.shop, "kohle") > 0, "im winter schon")


func test_other_goods_on_the_shelf_do_not_confuse_the_food_count() -> void:
	# lauf 5.8: kleidung im regal ließ die verpflegungsrechnung abstürzen
	const Hauling = preload("res://sim/hauling.gd")
	var t := _village()
	var state: WorldState = t.state
	var shed := state.start_site("vorratsschuppen", 0, 0, 0.0)
	state.finish_site(shed)
	state.storage_of(shed).add("verpflegung", 20)
	for i in 3:
		t.people.add_resident(Vector2(i, 6))
	var before: int = Hauling.room(t.people, "store:%d" % t.shop, "verpflegung")
	state.storage_of(t.shop).add("whiskey", 5)
	state.storage_of(t.shop).add("kleidung", 2)
	eq(Hauling.room(t.people, "store:%d" % t.shop, "verpflegung"), before, "regalware zählt nicht als essen")
	# der private laden bestellt ebenso nach den echten portionen
	state.storage_of(shed).remove("verpflegung", 20)
	var owner: RefCounted = t.people.add_resident(Vector2(3, 3))
	state.sites[t.shop].business = {"owner": owner.id, "deal": "pacht", "cash": 100.0, "broke": 0, "sales": 0.0, "season_sales": 0.0}
	Business._order(state, t.people, state.sites[t.shop])
	ok(state.storage_of(t.shop).count("verpflegung") * 2 >= t.people.eaters(), "essen für alle bestellt, trotz whiskey im regal")
