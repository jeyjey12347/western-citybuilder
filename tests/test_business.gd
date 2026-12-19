extends "res://tests/test_case.gd"
## grundstücke, eigene betriebe der bewohner, pacht und pleite.

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Business = preload("res://sim/business.gd")
const Economy = preload("res://sim/economy.gd")
const Hauling = preload("res://sim/hauling.gd")


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wagon_position = Vector2(-60, 0)
	state.wagon_storage.counts.clear()
	return state


func _people(state: WorldState) -> Population:
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 7.0 * 60.0
	return people


func _build(state: WorldState, building: String, x: float, z: float) -> int:
	var id := state.start_site(building, x, z, 0.0)
	state.finish_site(id)
	return id


func _run_until(state: WorldState, people: Population, day: int, hour: float) -> void:
	var goal := day * 1440.0 + hour * 60.0
	while people.total_minutes < goal:
		var now := int((people.total_minutes + 1.0) / 1440.0)
		if now != state.day:
			state.new_day(now)
		people.advance(1.0)


## ein dorf mit einem bewohner, einem vorratsschuppen und einem grundstück.
func _setup() -> Dictionary:
	var state := _state()
	var people := _people(state)
	var store := _build(state, "vorratsschuppen", 0, 0)
	var plot := state.start_site("grundstueck", 20, 0, 0.0)
	var r: RefCounted = people.add_resident(Vector2(2, 4))
	return {"state": state, "people": people, "store": store, "plot": plot, "r": r}


func _stock(state: WorldState, store: int, goods: Dictionary) -> void:
	for good: String in goods:
		state.storage_of(store).add(good, goods[good])


func test_a_plot_is_offered_for_rent_or_sale() -> void:
	var t := _setup()
	var state: WorldState = t.state
	var site: RefCounted = state.sites[t.plot]
	ok(site.complete(), "ein grundstück braucht kein material")
	eq(site.business, {"offer": "pacht"}, "angebot")
	eq([Business.rent(state), Business.lot_price(state)], [0.2, 10.0], "preise 1865")
	Business.set_offer(state, t.plot, "verkauf")
	eq(site.business.offer, "verkauf")
	ok(not state.is_private(t.plot), "gehört noch dir")


func test_nobody_opens_a_business_before_the_village() -> void:
	var t := _setup()
	_run_until(t.state, t.people, 2, 9.0)
	eq(t.state.sites[t.plot].building, "grundstueck")
	eq(Business.obstacles(t.state, t.people), ["people", "laden", "saegemuehle"], "was zum dorf fehlt")


func test_a_village_needs_forty_one_people_a_store_and_a_sawmill() -> void:
	var t := _setup()
	_build(t.state, "laden", -15, 0)
	_build(t.state, "saegemuehle", -15, 15)
	for i in 40:
		t.people.add_resident(Vector2(i % 8, 10 + i / 8))
	eq(Business.obstacles(t.state, t.people), [], "dorf")
	_stock(t.state, t.store, {"stamm": 200, "brett": 200, "nagelpaket": 50})
	for r: RefCounted in t.people.residents.values():
		r.money = 100.0
	Business.found(t.state, t.people)
	ok(t.state.is_private(t.plot), "jemand hat das grundstück genommen")
	ok(t.state.sites[t.plot].building != "saegemuehle", "eine sägemühle gibt es schon")


func test_the_founder_takes_the_trade_that_pays() -> void:
	var t := _setup()
	var state: WorldState = t.state
	_stock(state, t.store, {"stamm": 60})
	eq(Business.best_trade(state, t.people), "saegemuehle", "ohne sägemühle lohnt die am meisten")
	Business.found(state, t.people, true)
	var site: RefCounted = state.sites[t.plot]
	eq(site.building, "saegemuehle")
	eq(site.business.owner, t.r.id, "besitzer")
	eq(site.business.deal, "pacht")
	ok(not site.complete(), "er muss erst bauen")
	# 20 stämme 8,00, 4 nägel 2,00, 10 steine 1,50, dazu lohn und pacht für den bau
	# (34 teile, vier am tag) und 5 tage danach
	near(site.business.cash, 11.5 + (34.0 / 4.0 + 5.0) * (1.48 + 0.2), 0.001, "startkapital")


func test_the_start_capital_lasts_until_the_house_is_built() -> void:
	# schreinerei: 59 teile; ein besitzer allein schafft vier am tag (lauf 5.5)
	var t := _setup()
	var material := 0.0
	var needed: Dictionary = t.state.catalog.materials("schreinerei")
	for good: String in needed:
		material += needed[good] * t.state.price(good)
	var living: float = t.state.wage() + Business.rent(t.state)
	ok(Business.capital(t.state, "schreinerei") - material >= (59.0 / 4.0) * living, "lohn und pacht reichen bis zum fertigen haus")


func test_a_sale_pays_you_once() -> void:
	var t := _setup()
	Business.set_offer(t.state, t.plot, "verkauf")
	Business.found(t.state, t.people, true)
	eq(t.state.money, 190.0, "kaufpreis")
	eq(t.state.ledger.today.grundstueck, 10.0)


func test_savings_go_into_the_business() -> void:
	var t := _setup()
	t.r.money = 100.0
	Business.found(t.state, t.people, true)
	var capital: float = 11.5 + (34.0 / 4.0 + 5.0) * 1.68
	near(t.state.sites[t.plot].business.cash, capital, 0.001)
	near(t.r.money, 100.0 - capital, 0.001, "der rest bleibt ihm")


func test_the_owner_buys_your_material_and_builds_himself() -> void:
	var t := _setup()
	var state: WorldState = t.state
	_stock(state, t.store, {"stamm": 16, "nagelpaket": 4})
	# mehr passt nicht in den schuppen
	state.drop("stamm", 4, 3.0, 3.0)
	state.drop("stein", 10, -3.0, 3.0)
	Business.found(state, t.people, true)
	_run_until(state, t.people, 3, 17.0)
	var site: RefCounted = state.sites[t.plot]
	ok(site.complete(), "nicht fertig: %d von %d, fehlt %s" % [site.placed.size(), site.parts.size(), site.missing()])
	eq(state.storage_of(t.store).count("stamm"), 0, "aus deinem lager")
	ok(state.money > 180.0, "du bekommst das geld: %.2f" % state.money)
	eq(t.r.order, "betrieb")


func test_nails_come_from_bozeman_if_you_have_none() -> void:
	var t := _setup()
	var state: WorldState = t.state
	state.drop("stamm", 20, 3.0, 3.0)
	state.drop("stein", 10, -3.0, 3.0)
	Business.found(state, t.people, true)
	_run_until(state, t.people, 4, 17.0)
	ok(state.sites[t.plot].complete(), "fehlt: %s" % state.sites[t.plot].missing())


func test_a_commission_owner_orders_nothing_himself() -> void:
	# auf anteil bringen die kunden das material, auch die nägel kommen aus deinem lager
	var t := _setup()
	var state: WorldState = t.state
	state.convert_site(t.plot, "schreinerei", {"owner": t.r.id, "deal": "pacht", "cash": 50.0, "broke": 0, "sales": 0.0, "season_sales": 0.0})
	state.finish_site(t.plot)
	Business._order(state, t.people, state.sites[t.plot])
	eq(state.sites[t.plot].input.count("nagelpaket"), 0, "er kauft keine nägel")
	eq(state.sites[t.plot].business.cash, 50.0, "und gibt nichts aus")


func test_your_workers_keep_their_hands_off_a_private_business() -> void:
	var t := _setup()
	var state: WorldState = t.state
	Business.found(state, t.people, true)
	var id: int = t.plot
	state.finish_site(id)
	state.sites[id].input.add("stamm", 2)
	state.sites[id].output.add("brett", 6)
	var worker: RefCounted = t.people.add_resident(Vector2(16, 4))
	eq(t.people.hire(worker.id, "saegen"), "HIRE_NO_SAWMILL", "da darf keiner von dir ran")
	eq(t.people.hire(t.r.id, "faellen"), "HIRE_OWNER", "der besitzer arbeitet nicht für dich")
	eq(t.people.hire(worker.id, "tragen"), "")
	_run_until(state, t.people, 0, 12.0)
	ok(state.sites[id].output.count("brett") >= 6, "bretter bleiben liegen")
	eq(state.storage_of(t.store).count("brett"), 0, "keiner trägt sie zu dir")
	eq(state.stock("brett"), 0, "zählt nicht zu deinem vorrat")
	eq(state.collect(id), 0, "nicht zum mitnehmen")
	state.inventory.add("stamm", 1)
	eq(state.supply(id), 0, "nicht zum einlegen")


func test_you_cannot_build_or_take_on_his_site() -> void:
	var t := _setup()
	var state: WorldState = t.state
	Business.found(state, t.people, true)
	state.inventory.add("stamm", 1)
	eq(state.deliver(t.plot), 0, "liefern")
	ok(not state.build(t.plot, state.sites[t.plot].available()[0], 999.0), "bauen")
	ok(not state.abandon(t.plot), "aufheben")


func test_you_can_buy_from_him_at_the_valley_price() -> void:
	var t := _setup()
	var state: WorldState = t.state
	Business.found(state, t.people, true)
	state.finish_site(t.plot)
	state.sites[t.plot].output.add("brett", 6)
	var before: float = state.sites[t.plot].business.cash
	eq(Business.buy(state, t.plot, "brett"), 3, "mehr als drei bretter trägst du nicht")
	eq(state.inventory.count("brett"), 3)
	near(state.money, 180.0 - 2.55, 0.001, "bezahlt")
	near(state.sites[t.plot].business.cash, before + 2.55, 0.001, "in seine kasse")
	eq(state.ledger.today.einkauf, -2.55)


func test_every_morning_he_sells_pays_rent_and_pays_himself() -> void:
	var t := _setup()
	var state: WorldState = t.state
	Business.found(state, t.people, true)
	state.finish_site(t.plot)
	state.sites[t.plot].output.add("brett", 36)
	var cash: float = state.sites[t.plot].business.cash
	var income := Economy.revenue(state, {"brett": 36})
	Business.daily(state, t.people)
	eq(state.sites[t.plot].output.count("brett"), 0, "verkauft")
	eq(state.money, 180.2, "pacht")
	eq(state.ledger.today.pacht, 0.2)
	eq(t.r.money, 1.48, "sein lohn")
	near(state.sites[t.plot].business.cash, cash + income - 0.2 - 1.48, 0.011, "kasse")
	ok(state.sell_price("brett") < 0.68, "er drückt auch deinen preis")


func test_five_days_without_money_and_the_house_is_yours() -> void:
	var t := _setup()
	var state: WorldState = t.state
	Business.found(state, t.people, true)
	state.finish_site(t.plot)
	state.sites[t.plot].business.cash = 0.0
	var closed: Array = []
	t.people.closed.connect(func(who: RefCounted, building: String) -> void: closed.append([who.id, building]))
	for i in 4:
		Business.daily(state, t.people)
	ok(state.is_private(t.plot), "noch nicht")
	Business.daily(state, t.people)
	ok(not state.is_private(t.plot), "pleite")
	eq(closed, [[t.r.id, "saegemuehle"]])
	eq(t.r.order, "")
	eq(t.people.hire(t.r.id, "saegen"), "", "er arbeitet wieder für dich")


func test_if_the_owner_leaves_the_business_closes() -> void:
	var t := _setup()
	Business.found(t.state, t.people, true)
	t.people.remove_resident(t.r.id)
	ok(not t.state.is_private(t.plot), "geschlossen")


func test_a_private_store_sells_at_a_markup() -> void:
	var t := _setup()
	var state: WorldState = t.state
	_build(state, "saegemuehle", -15, 15)
	_build(state, "schmiede", -15, -15)
	_build(state, "schreinerei", 0, 20)
	_build(state, "muehle", 0, -20)
	_build(state, "baeckerei", -30, 0)
	_build(state, "schneiderei", 30, 0)
	Business.found(state, t.people, true)
	var site: RefCounted = state.sites[t.plot]
	eq(site.building, "laden")
	state.finish_site(t.plot)
	site.storage.add("verpflegung", 2)
	var cash: float = site.business.cash
	var meal := state.buy_meal(5.0)
	eq(meal, {"good": "verpflegung", "price": 0.38}, "0,30 und ein viertel dazu")
	near(site.business.cash, cash + 0.38, 0.001, "in seine kasse")
	eq(state.take_meal(), "", "umsonst gibt es dort nichts")


func test_business_is_saved() -> void:
	var t := _setup()
	Business.found(t.state, t.people, true)
	var copy := _state()
	copy.from_dict(JSON.parse_string(JSON.stringify(t.state.to_dict())))
	eq(copy.sites[t.plot].building, "saegemuehle")
	eq(copy.sites[t.plot].business.owner, t.r.id)
	ok(copy.is_private(t.plot), "fremd")
	near(copy.sites[t.plot].business.cash, t.state.sites[t.plot].business.cash, 0.001)


# --- 5.7: warum betriebe nicht pleitegehen sollen ---

func test_the_profit_of_a_miller_is_his_share() -> void:
	var t := _setup()
	var state: WorldState = t.state
	# mühle: so viele durchgänge wie ein werktag hergibt, je 1 mehl; ihm bleibt ein achtel
	near(Business.day_profit(state, t.people, "muehle"), Economy.revenue(state, {"mehl": int(Business._cycles(state, "muehle"))}) * 0.125, 0.001, "gewinn der mühle")
	# sägemühle: stämme kauft man im tal, bretter verkauft er selbst
	near(Business.day_profit(state, t.people, "saegemuehle"), Economy.revenue(state, {"brett": 36}) - 6.0 * state.price("stamm"), 0.001, "gewinn der sägemühle")


func test_a_trade_must_earn_clearly_more_than_it_costs_to_live() -> void:
	var t := _setup()
	var state: WorldState = t.state
	_stock(state, t.store, {"stamm": 200, "brett": 200})
	var living: float = state.wage() + Business.rent(state)
	for trade: String in Business.trades(state):
		if trade == "laden":
			continue
		var profit := Business.day_profit(state, t.people, trade)
		var chosen := Business.best_trade(state, t.people)
		if chosen == trade:
			ok(profit >= float(state.catalog.business.margin) * living, "%s: gewinn %.2f ist zu knapp" % [trade, profit])


func test_a_trade_needs_its_wood_or_boards_in_stock() -> void:
	var t := _setup()
	var state: WorldState = t.state
	eq(Business.best_trade(state, t.people), "", "ohne stämme keine sägemühle")
	_stock(state, t.store, {"stamm": 5})
	eq(Business.best_trade(state, t.people), "", "ein paar stämme reichen nicht")
	_stock(state, t.store, {"stamm": 60})
	eq(Business.best_trade(state, t.people), "saegemuehle", "genug stämme für ein paar tage")


func test_a_schreinerei_needs_boards_before_it_opens() -> void:
	var t := _setup()
	var state: WorldState = t.state
	_build(state, "saegemuehle", 30, 0)
	_stock(state, t.store, {"nagelpaket": 20})
	ok(not Business.supplied(state, "schreinerei"), "keine bretter")
	_stock(state, t.store, {"brett": 100})
	ok(Business.supplied(state, "schreinerei"), "bretter da")


func test_nobody_founds_a_trade_into_a_flooded_market() -> void:
	var t := _setup()
	var state: WorldState = t.state
	_stock(state, t.store, {"stamm": 200})
	eq(Business.best_trade(state, t.people), "saegemuehle", "erst gefragt")
	state.market["brett"] = 300.0
	eq(Business.best_trade(state, t.people), "", "brettermarkt ist voll")


func test_the_founder_must_bring_part_of_the_money_himself() -> void:
	var t := _setup()
	var state: WorldState = t.state
	for i in 41:
		t.people.add_resident(Vector2(i % 8, 10 + i / 8))
	_build(state, "laden", -15, 0)
	_build(state, "saegemuehle", -15, 15)
	_stock(state, t.store, {"stamm": 200, "brett": 200, "nagelpaket": 50})
	for r: RefCounted in t.people.residents.values():
		r.money = 0.0
	ok(not Business.found(state, t.people), "ohne erspartes gründet keiner")
	var rich: RefCounted = t.people.founder()
	rich.money = 0.5 * Business.capital(state, Business.best_trade(state, t.people)) + 1.0
	ok(Business.found(state, t.people), "mit der hälfte des kapitals schon")


func test_the_founder_is_one_who_can_pay_even_if_the_unemployed_are_broke() -> void:
	# lauf 5.8: die arbeitslosen neuen hatten nie geld, also gründete im ganzen lauf keiner
	var t := _setup()
	var state: WorldState = t.state
	for i in 41:
		t.people.add_resident(Vector2(i % 8, 10 + i / 8))
	_build(state, "laden", -15, 0)
	_build(state, "saegemuehle", -15, 15)
	_stock(state, t.store, {"stamm": 200, "brett": 200, "nagelpaket": 50})
	var broke: RefCounted = null
	var rich: RefCounted = null
	for r: RefCounted in t.people.residents.values():
		r.money = 0.0
		r.standing = "feld"
		r.order = "feld"
	broke = t.people.residents.values()[0]
	broke.standing = ""
	broke.order = ""
	rich = t.people.residents.values()[1]
	rich.money = Business.capital(state, "schreinerei")
	eq(t.people.founder(0.5 * Business.capital(state, "schreinerei")), rich, "der mit dem geld, auch wenn er arbeitet")
	eq(t.people.founder(0.0), broke, "ohne mindestgeld ist der arbeitslose dran")
	ok(Business.found(state, t.people), "es wird gegründet")


func test_a_bankruptcy_closes_that_trade_for_thirty_days() -> void:
	var t := _setup()
	var state: WorldState = t.state
	Business.found(state, t.people, true)
	Business.close(state, t.people, t.plot)
	eq(state.lockout.get("saegemuehle", -1), state.day + 30, "gesperrt bis")


func test_a_locked_trade_is_not_chosen_until_the_lock_runs_out() -> void:
	var t := _setup()
	var state: WorldState = t.state
	_stock(state, t.store, {"stamm": 200})
	state.lockout["saegemuehle"] = 30
	eq(Business.best_trade(state, t.people), "", "gesperrt")
	state.day = 29
	eq(Business.best_trade(state, t.people), "", "noch gesperrt")
	state.day = 30
	eq(Business.best_trade(state, t.people), "saegemuehle", "wieder erlaubt")


func test_the_lockout_is_saved() -> void:
	var t := _setup()
	Business.found(t.state, t.people, true)
	Business.close(t.state, t.people, t.plot)
	var copy := _state()
	copy.from_dict(JSON.parse_string(JSON.stringify(t.state.to_dict())))
	eq(copy.lockout, t.state.lockout, "sperrfrist")
	ok(copy.lockout.has("saegemuehle"), "gemerkt")


# --- 5.7: lohnarbeit wie damals (mühlenabgabe, handwerkerlohn) ---

func test_every_trade_pays_at_1865_prices() -> void:
	var t := _setup()
	var state: WorldState = t.state
	for i in 44:
		t.people.add_resident(Vector2(i % 8, 10 + i / 8))
	var need: float = float(state.catalog.business.margin) * (state.wage() + Business.rent(state))
	for trade: String in Business.trades(state):
		var profit := Business.day_profit(state, t.people, trade)
		ok(profit >= need, "%s lohnt sich nicht: %.2f < %.2f" % [trade, profit, need])


func test_millers_smiths_and_joiners_work_for_a_share() -> void:
	var state := _state()
	eq(Business.toll(state, "muehle"), 0.125, "ein achtel mehl als mühlenabgabe")
	for trade: String in ["baeckerei", "schmiede", "schreinerei"]:
		ok(Business.toll(state, trade) > 0.0 and Business.toll(state, trade) < 0.5, trade + ": anteil")
	eq(Business.toll(state, "saegemuehle"), 0.0, "die sägemühle kauft und verkauft selbst")
	eq(Business.toll(state, "laden"), 0.0, "der laden auch")


func test_a_commission_owner_does_not_pay_for_the_material_you_bring() -> void:
	var t := _setup()
	var state: WorldState = t.state
	var mill := _build(state, "muehle", 40, 0)
	state.sites[mill].business = {"owner": t.r.id, "deal": "pacht", "cash": 5.0, "broke": 0, "sales": 0.0, "season_sales": 0.0}
	var money: float = state.money
	var porter: RefCounted = t.people.add_resident(Vector2(40, 3))
	porter.carrying = "getreide"
	porter.carried = 2
	porter.haul = {"to": "in:%d" % mill, "from": "store:%d" % t.store, "good": "getreide", "amount": 2}
	Hauling._deliver(t.people, porter)
	eq(state.sites[mill].input.count("getreide"), 2, "geliefert")
	eq(state.sites[mill].business.cash, 5.0, "er zahlt nichts, es ist dein getreide")
	eq(state.money, money, "und du bekommst nichts dafür")


func test_a_miller_keeps_one_eighth_and_you_get_the_rest_back() -> void:
	var t := _setup()
	var state: WorldState = t.state
	var mill := _build(state, "muehle", 40, 0)
	state.sites[mill].business = {"owner": t.r.id, "deal": "pacht", "cash": 5.0, "broke": 0, "sales": 0.0, "season_sales": 0.0}
	state.sites[mill].output.add("mehl", 16)
	var before: float = state.sites[mill].business.cash
	Business.daily(state, t.people)
	ok(state.sites[mill].business.sales > 0.0, "zwei von sechzehn verkauft")
	ok(state.sites[mill].business.sales < Economy.revenue(state, {"mehl": 3}), "nicht mehr als zwei")
	eq(state.sites[mill].output.count("mehl"), 0, "alles ist aus der mühle")
	eq(state.stock("mehl"), 14, "vierzehn liegen vor der tür für dich")
	ok(state.sites[mill].business.cash > before - 3.0, "einnahmen aus dem anteil")


func test_a_miller_does_not_lose_a_fraction_of_a_sack() -> void:
	var t := _setup()
	var state: WorldState = t.state
	var mill := _build(state, "muehle", 40, 0)
	state.sites[mill].business = {"owner": t.r.id, "deal": "pacht", "cash": 50.0, "broke": 0, "sales": 0.0, "season_sales": 0.0}
	var sold := 0
	var returned := 0
	for day in 8:
		state.sites[mill].output.add("mehl", 1)
		Business.daily(state, t.people)
	returned = state.stock("mehl")
	sold = 8 - returned
	eq(sold, 1, "acht einzelne säcke ergeben genau eine abgabe")


func test_a_commission_trade_needs_only_two_rounds_of_material_to_start() -> void:
	# auf anteil kommt das material von den kunden nach bedarf, nicht für zwei volle arbeitstage
	var t := _setup()
	var state: WorldState = t.state
	_stock(state, t.store, {"getreide": 1})
	ok(not Business.supplied(state, "muehle"), "ein sack ist zu wenig")
	_stock(state, t.store, {"getreide": 1})
	ok(Business.supplied(state, "muehle"), "zwei säcke reichen für den anfang")


func test_a_commission_trade_needs_all_the_material_in_town() -> void:
	var t := _setup()
	var state: WorldState = t.state
	ok(not Business.supplied(state, "muehle"), "kein getreide")
	_stock(state, t.store, {"getreide": 40})
	ok(Business.supplied(state, "muehle"), "getreide da, auch wenn es aus bozeman kommt")
