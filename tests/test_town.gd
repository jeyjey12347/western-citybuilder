extends "res://tests/test_case.gd"
## stadtkasse, steuern und bank.

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Business = preload("res://sim/business.gd")
const Economy = preload("res://sim/economy.gd")
const Town = preload("res://sim/town.gd")
const Bank = preload("res://sim/bank.gd")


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


## ein bewohner mit ersparten, ein betrieb in seiner hand.
func _setup() -> Dictionary:
	var state := _state()
	var people := _people(state)
	var shop := _build(state, "saegemuehle", 20, 0)
	var r: RefCounted = people.add_resident(Vector2(2, 4))
	r.money = 5.0
	state.sites[shop].business = ({"owner": r.id, "deal": "pacht", "cash": 100.0, "broke": 0, "sales": 0.0, "season_sales": 200.0})
	return {"state": state, "people": people, "shop": shop, "r": r}


func test_rates_start_historical_and_snap_to_their_steps() -> void:
	var t := _setup()
	var state: WorldState = t.state
	eq(Town.rate(state, "grund"), 1.5, "vermögensteuer: 1,5 % im jahr")
	eq(Town.rate(state, "gewerbe"), 12.0, "lizenz: 12 $ im jahr")
	eq(Town.rate(state, "kopf"), 2.0, "straßen-kopfsteuer: 2 $ im jahr")
	Town.set_rate(state, t.people, "gewerbe", 999.0)
	eq(Town.rate(state, "gewerbe"), 48.0, "obergrenze")
	Town.set_rate(state, t.people, "kopf", 3.3)
	eq(Town.rate(state, "kopf"), 3.5, "stufe 0,50 $")
	Town.set_rate(state, t.people, "grund", -4.0)
	eq(Town.rate(state, "grund"), 0.0, "untergrenze")


func test_raising_a_rate_costs_opinion_but_lowering_does_not() -> void:
	var t := _setup()
	t.r.opinion = 10
	Town.set_rate(t.state, t.people, "grund", 2.5)
	eq(t.r.opinion, 8, "1 prozentpunkt vermögensteuer: −2")
	Town.set_rate(t.state, t.people, "kopf", 3.0)
	eq(t.r.opinion, 4, "2 stufen kopfsteuer (je 0,50 $): −4")
	Town.set_rate(t.state, t.people, "kopf", 0.0)
	eq(t.r.opinion, 4, "senken kostet nichts")


func test_a_building_is_worth_its_material() -> void:
	var t := _setup()
	var state: WorldState = t.state
	var want := 0.0
	var needed: Dictionary = state.catalog.materials("saegemuehle")
	for good: String in needed:
		want += Economy.base(state, good) * needed[good]
	near(Town.value(state, state.sites[t.shop]), want, 0.001, "bauwert")


func test_taxes_come_in_at_the_start_of_a_season() -> void:
	# die sätze gelten für ein jahr, eingezogen wird ein viertel je jahreszeit
	var t := _setup()
	var state: WorldState = t.state
	t.r.money = 40.0
	Town.set_rate(state, t.people, "grund", 2.0)
	var value := Town.value(state, state.sites[t.shop])
	var got: Dictionary = Town.collect(state, t.people)
	near(got.gewerbe, 3.0, 0.001, "12 $ im jahr: 3 $ je jahreszeit")
	near(got.grund, (value + 100.0) * 0.02 / 4.0 + 40.0 * 0.02 / 4.0, 0.02, "2 % im jahr auf haus, betriebskasse und erspartes")
	near(got.kopf, 0.5, 0.001, "ein bewohner, 2 $ im jahr")
	near(state.town.cash, got.gewerbe + got.grund + got.kopf, 0.001, "alles in der stadtkasse")
	near(state.sites[t.shop].business.season_sales, 0.0, 0.001, "umsatz der jahreszeit zurückgesetzt")
	near(state.sites[t.shop].business.cash, 100.0 - 3.0 - (value + 100.0) * 0.005, 0.02, "der betrieb hat gezahlt")
	near(t.r.money, 40.0 - 0.2 - 0.5, 0.02, "der bewohner hat gezahlt")


func test_savings_are_taxed_so_hoarding_costs_money() -> void:
	var t := _setup()
	var state: WorldState = t.state
	state.sites[t.shop].business = {}
	t.r.money = 800.0
	var got: Dictionary = Town.collect(state, t.people)
	near(got.grund, 800.0 * 0.015 / 4.0, 0.02, "1,5 % im jahr auf 800 $")


func test_who_has_too_little_pays_what_he_has() -> void:
	var t := _setup()
	var state: WorldState = t.state
	t.r.money = 0.1
	state.sites[t.shop].business.cash = 1.0
	Town.set_rate(state, t.people, "kopf", 6.0)
	Town.set_rate(state, t.people, "gewerbe", 48.0)
	var got: Dictionary = Town.collect(state, t.people)
	ok(t.r.money >= 0.0, "nicht im minus")
	near(state.sites[t.shop].business.cash, 0.0, 0.001, "kasse leer, nicht im minus")
	ok(got.gewerbe + got.grund <= 1.0 + 0.001 + 0.1, "mehr als die kasse gibt es nicht")


func test_no_rates_no_taxes() -> void:
	var t := _setup()
	for kind: String in Town.KINDS:
		Town.set_rate(t.state, t.people, kind, 0.0)
	var got: Dictionary = Town.collect(t.state, t.people)
	near(got.gewerbe + got.grund + got.kopf, 0.0, 0.0001, "nichts")
	near(t.state.town.cash, 0.0, 0.0001, "kasse leer")


func test_collection_happens_once_on_the_first_day_of_a_season() -> void:
	var t := _setup()
	var state: WorldState = t.state
	_run_until(state, t.people, 14, 9.0)
	near(state.town.cash, 0.0, 0.0001, "am 14. tag noch nicht")
	_run_until(state, t.people, 15, 9.0)
	ok(state.town.cash > 0.0, "am 15. tag: neue jahreszeit")
	var cash: float = state.town.cash
	_run_until(state, t.people, 16, 9.0)
	near(state.town.cash, cash, 0.0001, "nur einmal")


func test_the_treasury_pays_wages_before_you_do() -> void:
	var t := _setup()
	var state: WorldState = t.state
	var worker: RefCounted = t.people.add_resident(Vector2(3, 3))
	state.town.cash = 5.0
	var before: float = state.money
	worker.order = "bauen"
	t.people._pay(worker)
	near(state.town.cash, 5.0 - state.wage(), 0.001, "stadtkasse zahlt")
	near(state.money, before, 0.0001, "deine kasse bleibt")
	near(worker.money, state.wage(), 0.001, "er hat den lohn")
	state.town.cash = 1.0
	worker.order = "bauen"
	t.people._pay(worker)
	near(state.town.cash, 1.0, 0.0001, "zu wenig drin: du zahlst")
	near(state.money, before - state.wage(), 0.001, "deine kasse zahlt")
	state.town.wages = false
	state.town.cash = 50.0
	worker.order = "bauen"
	t.people._pay(worker)
	near(state.town.cash, 50.0, 0.0001, "schalter aus: du zahlst")


func test_historical_rates_do_not_press_but_high_taxes_lower_satisfaction() -> void:
	var t := _setup()
	var state: WorldState = t.state
	near(Town.pressure(state), 0.0, 0.0001, "die damaligen sätze drücken nicht")
	var before: float = t.people.satisfaction(t.r)
	Town.set_rate(state, t.people, "kopf", 0.0)
	near(Town.pressure(state), 0.0, 0.0001, "weniger als damals bringt nichts")
	near(t.people.satisfaction(t.r), before, 0.0001, "keine belohnung")
	for kind: String in ["grund", "gewerbe", "kopf"]:
		Town.set_rate(state, t.people, kind, 999.0)
	near(Town.pressure(state), 1.0, 0.0001, "alles am anschlag")
	var after: float = t.people.satisfaction(t.r)
	near(before - after, 0.15 * 30.0, 0.001, "einkommen zählt 15 %, bis zu 30 punkte")


func test_the_town_is_saved() -> void:
	var t := _setup()
	var state: WorldState = t.state
	Town.set_rate(state, t.people, "kopf", 3.5)
	state.town.cash = 12.34
	state.town.wages = false
	state.bank.deposit = 5.0
	state.sites[t.shop].business.season_sales = 42.0
	var copy := _state()
	copy.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	eq(copy.town.rates.kopf, 3.5, "satz")
	near(copy.town.cash, 12.34, 0.0001, "kasse")
	eq(copy.town.wages, false, "schalter")
	near(copy.bank.deposit, 5.0, 0.0001, "einlage")
	near(copy.sites[t.shop].business.season_sales, 42.0, 0.0001, "umsatz")


func test_an_old_save_has_an_empty_treasury() -> void:
	var state := _state()
	var data := state.to_dict()
	data.erase("town")
	data.erase("bank")
	var copy := _state()
	copy.from_dict(data)
	near(copy.town.cash, 0.0, 0.0001, "leer")
	eq(copy.town.rates.kopf, 2.0, "ohne gespeicherte sätze gelten die damaligen")
	eq(copy.town.wages, true, "löhne aus der stadtkasse ist der standard")


func test_selling_adds_to_the_season_turnover() -> void:
	var t := _setup()
	var state: WorldState = t.state
	state.sites[t.shop].business.season_sales = 0.0
	state.sites[t.shop].output.add("brett", 6)
	Business.daily(state, t.people)
	ok(state.sites[t.shop].business.season_sales > 0.0, "umsatz gezählt")
	near(state.sites[t.shop].business.season_sales, state.sites[t.shop].business.sales, 0.0001, "gleich dem heutigen")


# --- bank ---

func _with_bank() -> Dictionary:
	var t := _setup()
	_build(t.state, "bank", -20, 0)
	return t


func test_without_a_bank_there_is_no_banking() -> void:
	var t := _setup()
	eq(Bank.available(t.state), false, "keine bank")
	eq(Bank.deposit(t.state, 10.0), "BANK_NONE", "einzahlen")
	eq(Bank.borrow(t.state, t.people, 10.0), "BANK_NONE", "leihen")


func test_a_bank_that_is_still_being_built_does_not_count() -> void:
	var t := _setup()
	t.state.start_site("bank", -20, 0, 0.0)
	eq(Bank.available(t.state), false, "baustelle")


func test_deposits_move_money_and_can_be_taken_back() -> void:
	var t := _with_bank()
	var state: WorldState = t.state
	eq(Bank.deposit(state, 80.0), "", "einzahlen")
	near(state.money, 100.0, 0.001, "geld")
	near(state.bank.deposit, 80.0, 0.001, "einlage")
	eq(Bank.deposit(state, 500.0), "BANK_NO_MONEY", "mehr als du hast")
	eq(Bank.withdraw(state, 500.0), "BANK_NO_DEPOSIT", "mehr als eingelegt")
	eq(Bank.withdraw(state, 30.0), "", "abheben")
	near(state.money, 130.0, 0.001, "geld zurück")


func test_a_deposit_earns_four_percent_a_year() -> void:
	var t := _with_bank()
	var state: WorldState = t.state
	state.bank.deposit = 60.0
	for day in 60:
		Bank.daily(state, t.people, day)
	near(state.bank.deposit, 60.0 * pow(1.0 + 0.04 / 60.0, 60.0), 0.05, "zins aufs jahr")


func test_the_loan_rate_follows_the_opinion_of_the_people() -> void:
	var t := _with_bank()
	t.r.opinion = 100
	near(Bank.loan_rate(t.state, t.people), 10.0, 0.001, "beste meinung")
	t.r.opinion = -100
	near(Bank.loan_rate(t.state, t.people), 18.0, 0.001, "schlechteste")
	t.r.opinion = 0
	near(Bank.loan_rate(t.state, t.people), 14.0, 0.001, "mitte")


func test_a_loan_is_limited_to_half_of_what_you_own() -> void:
	var t := _with_bank()
	var state: WorldState = t.state
	state.money = 180.0
	var house := Town.value(state, state.sites[_bank_id(state)])
	var most := Economy.cents(0.5 * (180.0 + house))
	near(Bank.limit(state), most, 0.01, "50 % von geld plus bankhaus")
	eq(Bank.borrow(state, t.people, most + 1.0), "BANK_LIMIT", "zu viel")
	eq(Bank.borrow(state, t.people, most), "", "gerade noch")
	near(state.money, 180.0 + most, 0.001, "geld")
	near(state.bank.loan, most, 0.001, "schuld")
	near(Bank.limit(state), 0.0, 0.01, "mehr geht nicht")
	eq(Bank.borrow(state, t.people, 1.0), "BANK_LIMIT", "voll")


func test_houses_count_towards_what_you_own() -> void:
	var t := _with_bank()
	var state: WorldState = t.state
	state.money = 0.0
	near(Bank.limit(state), 0.5 * Town.value(state, state.sites[_bank_id(state)]), 0.01, "dein bankhaus zählt, die sägemühle in fremder hand nicht")


func _bank_id(state: WorldState) -> int:
	for site: RefCounted in state.sites.values():
		if site.building == "bank":
			return site.id
	return -1


func test_a_loan_grows_with_interest_and_can_be_paid_back() -> void:
	var t := _with_bank()
	var state: WorldState = t.state
	t.r.opinion = 0
	state.money = 180.0
	Bank.borrow(state, t.people, 60.0)
	near(state.bank.rate, 14.0, 0.001, "zinssatz bei aufnahme")
	for day in 60:
		Bank.daily(state, t.people, day)
	near(state.bank.loan, 60.0 * pow(1.0 + 0.14 / 60.0, 60.0), 0.05, "ein jahr zinsen")
	eq(Bank.repay(state, 1000.0), "", "zurückzahlen")
	near(state.bank.loan, 0.0, 0.0001, "alles bezahlt, nicht mehr als die schuld")
	ok(state.money > 0.0, "der rest bleibt dir")


func test_you_cannot_pay_back_more_than_you_have() -> void:
	var t := _with_bank()
	var state: WorldState = t.state
	state.bank.loan = 50.0
	state.money = 10.0
	Bank.repay(state, 50.0)
	near(state.money, 0.0, 0.0001, "alles")
	near(state.bank.loan, 40.0, 0.0001, "nur 10 $ zurück")
	eq(Bank.repay(state, 5.0), "BANK_NO_MONEY", "nichts mehr da")


func test_the_bank_warns_and_then_takes_cash_and_deposit() -> void:
	var t := _with_bank()
	var state: WorldState = t.state
	state.day = 0
	state.bank = {"deposit": 20.0, "loan": 100.0, "rate": 14.0, "paid_day": 0, "seized": false, "warned": false}
	state.money = 30.0
	var events: Array = []
	for day in range(1, 121):
		events.append_array(Bank.daily(state, t.people, day))
	var kinds := events.map(func(e: Dictionary) -> String: return e.kind)
	eq(kinds.count("warning"), 1, "eine warnung (nach 100 tagen)")
	eq(kinds.count("foreclosed"), 1, "eine pfändung (nach 120 tagen)")
	near(state.money, 0.0, 0.001, "geld genommen")
	near(state.bank.deposit, 0.0, 0.001, "einlage genommen")
	ok(state.bank.loan > 0.0, "der rest der schuld bleibt")
	eq(state.bank.seized, true, "gesperrt")
	eq(Bank.borrow(state, t.people, 1.0), "BANK_SEIZED", "kein neuer kredit")


func test_paying_resets_the_clock_and_clears_the_lock() -> void:
	var t := _with_bank()
	var state: WorldState = t.state
	state.bank = {"deposit": 0.0, "loan": 50.0, "rate": 14.0, "paid_day": 0, "seized": true, "warned": true}
	state.money = 20.0
	state.day = 90
	Bank.repay(state, 10.0)
	eq(state.bank.paid_day, 90, "zahlung am tag 90")
	eq(state.bank.warned, false, "warnung neu")
	var events: Array = []
	for day in range(91, 150):
		events.append_array(Bank.daily(state, t.people, day))
	eq(events.size(), 0, "keine pfändung, 59 tage nach der zahlung")
	state.money = 500.0
	Bank.repay(state, 500.0)
	eq(state.bank.seized, false, "schuld weg, sperre weg")


# --- 5.7: die bank überbrückt leere kassen ---

func test_an_empty_purse_borrows_the_wage_when_the_switch_is_on() -> void:
	var t := _with_bank()
	var state: WorldState = t.state
	state.money = 0.0
	state.bank.auto = false
	eq(Bank.cover(state, t.people, 5.0), false, "schalter aus")
	state.bank.auto = true
	ok(Bank.can_cover(state, 5.0), "genug spielraum")
	eq(Bank.cover(state, t.people, 5.0), true, "geliehen")
	ok(state.money >= 5.0, "das geld liegt in der kasse")
	ok(state.bank.loan >= 5.0, "und steht als schuld im buch")


func test_the_bank_lends_nothing_beyond_the_limit_or_after_a_foreclosure() -> void:
	var t := _with_bank()
	var state: WorldState = t.state
	state.bank.auto = true
	var limit := Bank.limit(state)
	eq(Bank.cover(state, t.people, limit + 1.0), false, "über der grenze")
	state.bank.seized = true
	eq(Bank.can_cover(state, 1.0), false, "nach der pfändung gesperrt")


func test_the_cushion_borrows_a_few_days_at_once() -> void:
	var t := _with_bank()
	var state: WorldState = t.state
	state.money = 0.0
	state.bank.auto = true
	for i in 10:
		t.people.add_resident(Vector2(i, 3))
	Bank.cover(state, t.people, state.wage())
	near(state.bank.loan, minf(3.0 * state.wage() * 11.0, Bank.limit(state) + state.bank.loan), 0.011, "drei tage für alle")


func test_surplus_cash_repays_the_automatic_loan_every_morning() -> void:
	var t := _with_bank()
	var state: WorldState = t.state
	state.bank.auto = true
	state.money = 0.0
	Bank.cover(state, t.people, 5.0)
	var loan: float = state.bank.loan
	state.money = 500.0
	Bank.daily(state, t.people, state.day + 1)
	ok(state.bank.loan < loan, "zurückgezahlt")
	state.money = 0.2
	var left: float = state.bank.loan
	Bank.daily(state, t.people, state.day + 2)
	ok(state.bank.loan >= left - 0.001, "ohne überschuss nichts")


func test_the_wage_is_paid_with_the_loan_when_the_purse_and_treasury_are_empty() -> void:
	var t := _with_bank()
	var state: WorldState = t.state
	state.money = 0.0
	state.town.cash = 0.0
	state.bank.auto = true
	var r: RefCounted = t.people.add_resident(Vector2(2, 2))
	r.order = "saegen"
	var before: float = r.money
	t.people._pay(r)
	near(r.money - before, state.wage(), 0.001, "lohn bekommen")
	ok(state.bank.loan > 0.0, "durch kredit")


func test_the_automatic_loan_switch_is_saved_and_defaults_to_off() -> void:
	var t := _with_bank()
	eq(t.state.bank.auto, false, "standard: aus")
	t.state.bank.auto = true
	var copy := _state()
	copy.from_dict(JSON.parse_string(JSON.stringify(t.state.to_dict())))
	eq(copy.bank.auto, true, "gemerkt")
	var data: Dictionary = JSON.parse_string(JSON.stringify(t.state.to_dict()))
	data.bank.erase("auto")
	copy.from_dict(data)
	eq(copy.bank.auto, false, "alter spielstand")
