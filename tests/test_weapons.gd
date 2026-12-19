extends "res://tests/test_case.gd"
## die waffenschmiede: revolver, gewehre und patronen zu historischen preisen, nur für manche (design 9.11).

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Business = preload("res://sim/business.gd")
const Economy = preload("res://sim/economy.gd")
const Carter = preload("res://sim/carter.gd")


func _village(residents: int) -> Dictionary:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wagon_position = Vector2(-60, 0)
	state.wagon_storage.counts.clear()
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 7.0 * 60.0
	var store := state.start_site("vorratsschuppen", 0, 0, 0.0)
	state.finish_site(store)
	var smith := state.start_site("waffenschmiede", 25, 0, 0.0)
	state.finish_site(smith)
	state.storage_of(smith).add("revolver", 30)
	state.storage_of(smith).add("gewehr", 30)
	state.storage_of(smith).add("patronen", 100)
	for i in residents:
		var r: RefCounted = people.add_resident(Vector2(2 + i % 8, 4 + i / 8))
		r.money = 200.0
	return {"state": state, "people": people, "smith": smith, "store": store}


func test_the_weapons_cost_what_they_cost_in_1865() -> void:
	var goods: Dictionary = Catalog.load_default().goods
	# colt-armeerevolver: 1865 für 14,50 $ vom staat gekauft, im handel 20 $ und mehr
	eq(goods.revolver.price, 14.5, "revolver")
	# vorderlader gebraucht 8 $, repetierer 50 $: ein einschüssiges hinterladergewehr dazwischen
	ok(goods.gewehr.price > 8.0 and goods.gewehr.price < 50.0, "gewehr")
	# eine schachtel patronen 50 cent (katalog 1872)
	eq(goods.patronen.price, 0.5, "patronen")


func test_the_gunsmith_is_a_shop_for_arms_only() -> void:
	var data: Dictionary = Catalog.load_default().buildings.waffenschmiede
	ok(data.shop and data.business, "laden und betrieb")
	eq(data.sells, ["revolver", "gewehr", "patronen"], "waffen und munition")
	var general: Dictionary = Catalog.load_default().buildings.laden
	for good: String in data.sells:
		ok(not good in general.sells, "der general store führt kein " + good)


func test_only_about_half_of_the_village_carries_a_revolver() -> void:
	var t := _village(40)
	for r: RefCounted in t.people.residents.values():
		t.people._spend(r, 0)
	var revolvers := 0
	var rifles := 0
	for r: RefCounted in t.people.residents.values():
		revolvers += 1 if r.bought.has("revolver") else 0
		rifles += 1 if r.bought.has("gewehr") else 0
	ok(revolvers >= 10 and revolvers <= 30, "etwa die hälfte (%d von 40)" % revolvers)
	ok(rifles >= 5 and rifles <= 20, "weniger gewehre (%d von 40)" % rifles)


func test_ammunition_is_for_those_with_a_gun() -> void:
	var t := _village(40)
	for r: RefCounted in t.people.residents.values():
		t.people._spend(r, 0)
	var with_ammo := 0
	for r: RefCounted in t.people.residents.values():
		var gun: bool = r.bought.has("revolver") or r.bought.has("gewehr")
		if r.bought.has("patronen"):
			with_ammo += 1
			ok(gun, "patronen nur mit waffe")
		else:
			ok(not gun, "wer eine waffe hat, kauft auch patronen")
	ok(with_ammo > 0, "es wird munition gekauft")


func test_a_gun_is_bought_once_in_a_lifetime_ammunition_every_month() -> void:
	var t := _village(10)
	var r: RefCounted = null
	for each: RefCounted in t.people.residents.values():
		t.people._spend(each, 0)
		if each.bought.has("revolver"):
			r = each
	ok(r != null, "einer hat einen revolver")
	var rounds: int = t.state.storage_of(t.smith).count("patronen")
	t.people._spend(r, 5)
	eq(t.state.storage_of(t.smith).count("patronen"), rounds, "nach fünf tagen noch nicht")
	t.people._spend(r, 31)
	eq(t.state.storage_of(t.smith).count("patronen"), rounds - 1, "nach einem monat eine neue schachtel")
	var guns: int = t.state.storage_of(t.smith).count("revolver")
	t.people._spend(r, 400)
	eq(t.state.storage_of(t.smith).count("revolver"), guns, "einen revolver kauft man nicht jedes jahr")


func test_a_poor_man_cannot_buy_a_revolver() -> void:
	var t := _village(10)
	for r: RefCounted in t.people.residents.values():
		r.money = 5.0
		t.people._spend(r, 0)
		ok(not r.bought.has("revolver"), "zu teuer")


func test_the_shelf_goals_follow_the_share_of_buyers() -> void:
	var t := _village(1)
	eq(Economy.shelf_goal(t.state, "waffenschmiede", "revolver", 44, 10.0), 1, "ein revolver für zehn tage")
	eq(Economy.shelf_goal(t.state, "waffenschmiede", "patronen", 44, 10.0), ceili(44 * 0.5 * 10.0 / 30.0), "patronen für zehn tage")
	eq(Economy.shelf_goal(t.state, "laden", "kleidung", 45, 10.0), ceili(45 * 10.0 / 45.0), "kleidung wie bisher")


func test_the_driver_brings_ammunition_for_the_gunsmith() -> void:
	var t := _village(30)
	t.state.money = 300.0
	t.state.storage_of(t.smith).remove("patronen", 100)
	t.state.storage_of(t.store).add("verpflegung", 80)
	t.state.wagon_storage.add("brett", 80)
	t.state.set_wagon_load("brett", true)
	var plan: Dictionary = Carter.plan(t.state, t.people)
	ok(plan.buy.get("patronen", 0) > 0, "patronen aus bozeman")


func test_a_gunsmith_pays_in_a_big_village() -> void:
	var t := _village(44)
	t.state.sites.erase(t.smith)
	var need: float = float(t.state.catalog.business.margin) * (t.state.wage() + Business.rent(t.state))
	ok(Business.day_profit(t.state, t.people, "waffenschmiede") >= need, "lohnt sich bei vierzig leuten")
	ok(Business._wanted(t.state, t.people, "waffenschmiede"), "gefragt")
	var small := _village(25)
	small.state.sites.erase(small.smith)
	ok(not Business._wanted(small.state, small.people, "waffenschmiede"), "in einem kleinen dorf nicht")


func test_the_merchant_sells_arms_too() -> void:
	for good: String in ["revolver", "gewehr", "patronen"]:
		ok(Economy.MERCHANT_STOCK.get(good, 0) > 0, good + " beim händler")


func test_one_gunsmith_and_one_saloon_serve_a_village_of_forty_five() -> void:
	var t := _village(46)
	ok(not Business._wanted(t.state, t.people, "waffenschmiede"), "eine waffenschmiede genügt")
	var bar: int = t.state.start_site("saloon", 40, 0, 0.0)
	t.state.finish_site(bar)
	ok(not Business._wanted(t.state, t.people, "saloon"), "ein saloon genügt")
