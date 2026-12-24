extends RefCounted
## der fuhrmann (design 9.10): ein bewohner fährt mit dem planwagen nach bozeman, ohne dass du mitfährst.
## verkauft wird, was du im wagen zum verkauf markiert hast; gekauft wird, was dem dorf fehlt:
## essen, material für die betriebe, saatgut und die waren, die die dörfler im laden kaufen.

const Economy = preload("res://sim/economy.gd")
const Hardship = preload("res://sim/hardship.gd")
const Bank = preload("res://sim/bank.gd")


static func _data(state: RefCounted, key: String) -> float:
	return float(state.catalog.carter[key])


## was auf der fahrt verkauft und gekauft würde: {"sell", "buy"}; leer, wenn sich keine fahrt lohnt.
static func plan(state: RefCounted, people: RefCounted) -> Dictionary:
	# last = -1: noch nie gefahren
	var since: int = state.day - int(state.trip.last) if int(state.trip.last) >= 0 else state.day
	if Hardship.snowed_in(state):
		return {}
	if not state.wagon_here() or state.wagon_busy or int(state.trip.last) >= 0 and since < int(_data(state, "trip_days")):
		return {}
	var sell := {}
	for good: String in state.wagon_load:
		var have: int = state.wagon_storage.count(good)
		if have > 0 and Economy.base(state, good) > 0.0:
			sell[good] = have
	var load := Economy.revenue(state, sell)
	var need := _needs(state, people)
	var cash: float = state.money + load
	var budget: float = cash - _data(state, "reserve_days") * people.eaters() * state.wage()
	var buy := {}
	if need.wants.has("verpflegung"):
		# essen zuerst, auch wenn danach der lohn knapp wird
		var price: float = maxf(state.buy_price("verpflegung"), 0.01)
		var meals := mini(int(need.wants.verpflegung), int(cash * 0.6 / price))
		if meals > 0:
			buy.verpflegung = meals
			budget -= meals * price
	for good: String in need.wants:
		if good == "verpflegung":
			continue
		var amount := mini(int(need.wants[good]), int(budget / maxf(state.buy_price(good), 0.01)))
		if amount > 0:
			buy[good] = amount
			budget -= amount * state.buy_price(good)
	if sell.is_empty() and buy.is_empty():
		return {}
	var idle: bool = since >= int(_data(state, "idle_days"))
	# eine fahrt kostet lohn und einen arbeiter: sie lohnt für eine volle ladung, hunger, lange pause oder einen großen einkauf
	var spend := Economy.cost(state, buy)
	var worth: bool = load >= _data(state, "min_load") or need.hungry or idle or need.urgent and spend >= _data(state, "min_load") / 2.0
	# und er muss mindestens das doppelte seines lohns einbringen oder sparen
	# (wer hungert, fährt auch dann, wenn es für mindestens einen tag essen für alle reicht)
	var feeds: bool = need.hungry and int(buy.get("verpflegung", 0)) >= people.eaters()
	if not worth or not idle and not feeds and load + spend < 2.0 * wage_for_trip(state, sell, buy):
		return {}
	buy = _fit(state, sell, buy)
	if sell.is_empty() and buy.is_empty():
		return {}
	return {"sell": sell, "buy": buy}


## was eine fahrt an lohn kostet.
## ein tageslohn für das anspannen und zurückkommen, dazu fracht je kilo (rund 1,2 cent: etwa 35 meilen nach
## den heeres-frachtsätzen von 1866) für alles, was er hin- und herfährt.
static func wage_for_trip(state: RefCounted, sell: Dictionary = {}, buy: Dictionary = {}) -> float:
	var kg := 0.0
	for goods: Dictionary in [sell, buy]:
		for good: String in goods:
			kg += int(goods[good]) * float(state.catalog.goods[good].kg)
	return Economy.cents(state.wage() * _data(state, "base_days") + kg * _data(state, "freight"))


## so lange verkleinern, bis es auf den wagen passt und das geld reicht.
static func _fit(state: RefCounted, sell: Dictionary, buy: Dictionary) -> Dictionary:
	buy = buy.duplicate()
	while Economy.problem(state, sell, buy, false) in ["TRADE_TOO_HEAVY", "TRADE_NO_MONEY"] and not buy.is_empty():
		var biggest: String = buy.keys()[0]
		for good: String in buy:
			if buy[good] > buy[biggest]:
				biggest = good
		buy[biggest] = int(buy[biggest]) / 2
		if buy[biggest] <= 0:
			buy.erase(biggest)
	return buy


## was dem dorf von draußen fehlt, und ob es dringend ist (leer statt nur knapp).
static func _needs(state: RefCounted, people: RefCounted) -> Dictionary:
	var wants := {}
	var urgent := false
	var hungry := false
	var days := _data(state, "stock_days")
	var eaters: int = people.eaters()
	# was die läden führen und für wie viel sie reichen soll: je ware die summe der läden
	var goals := {}
	for site: RefCounted in state.near_sites():
		if state.is_shop(site):
			var building: Dictionary = state.catalog.buildings[site.building]
			for good: String in building.sells:
				var habit: Dictionary = state.catalog.goods[good].get("habit", {})
				if (habit.is_empty() and not building.has("pour")) or (habit.has("season") and state.season() != int(habit.season)):
					continue
				goals[good] = int(goals.get(good, 0)) + Economy.shelf_goal(state, site.building, good, eaters, days)
		if site.input == null or not site.complete():
			continue
		# nur die gewählte rezeptur zählt (schneiderei: wolle oder baumwolle)
		for good: String in state.station_inputs(site.id):
			if good == "saatgut" or not state.catalog.goods[good].get("import", false):
				continue
			wants[good] = int(days)
			if state.stock(good) == 0:
				urgent = true
	var fields: int = people._fields().size()
	var seeds: int = state.stock("saatgut") + state.wagon_storage.count("saatgut")
	if fields > 0 and seeds < fields:
		wants["saatgut"] = fields - seeds
		urgent = true
	var food: int = state.stock("verpflegung") + state.stock("brot") + state.stock("gemuese") * 4
	if eaters > 0 and food < eaters * 3:
		wants["verpflegung"] = eaters * int(_data(state, "food_days"))
		hungry = true
	for good: String in goals:
		var have: int = state.stock(good) + _on_shelves(state, good)
		if have == 0 and eaters > 0 and goals[good] > 0:
			urgent = true
		if goals[good] > have:
			wants[good] = maxi(int(wants.get(good, 0)), int(goals[good]) - have)
	# was schon im lager liegt, muss nicht noch einmal gekauft werden
	for good: String in wants.keys():
		if good in ["verpflegung", "saatgut"] or good in state.catalog.goods and state.catalog.goods[good].has("habit"):
			continue
		wants[good] = int(wants[good]) - state.stock(good)
		if wants[good] <= 0:
			wants.erase(good)
	return {"wants": wants, "urgent": urgent, "hungry": hungry}


static func _on_shelves(state: RefCounted, good: String) -> int:
	var total := 0
	for site: RefCounted in state.near_sites():
		if state.is_private(site.id) and site.storage != null:
			total += site.storage.count(good)
	return total


## der fuhrmann fährt los: handel am wagen, dann zwei tage unterwegs.
static func depart(state: RefCounted, people: RefCounted, r: RefCounted) -> String:
	var trip := plan(state, people)
	if trip.is_empty():
		return "HIRE_NO_TRIP"
	if OS.get_cmdline_user_args().has("fortschritt"):
		print("  fuhrmann tag %d: verkauft %s gekauft %s kasse %.1f" % [state.day, trip.sell, trip.buy, state.money])
	var trouble: String = state.trade(trip.sell, trip.buy, false)
	if trouble != "":
		return trouble
	state.wagon_away = true
	state.trip = {"carter": r.id, "back": state.day + Hardship.trip_days(state), "last": state.day, "wage": wage_for_trip(state, trip.sell, trip.buy)}
	r.away = state.day
	return ""


## morgens: ist der wagen zurück? dann bekommt der fuhrmann seinen lohn.
static func daily(state: RefCounted, people: RefCounted, day: int) -> void:
	if not state.wagon_away or int(state.trip.back) < 0 or day < int(state.trip.back):
		return
	state.wagon_away = false
	var r: RefCounted = people.residents.get(int(state.trip.carter))
	state.trip.carter = -1
	state.trip.back = -1
	if r == null:
		return
	r.away = -1
	r.position = state.wagon_position + Vector2(3.0, 0.0)
	r.previous = r.position
	r.path = PackedVector2Array()
	r.clock = maxf(r.clock, people.total_minutes)
	var wage := float(state.trip.get("wage", 0.0))
	if wage <= 0.0:
		wage = wage_for_trip(state)
	if state.money < wage:
		Bank.cover(state, people, wage - state.money)
	if state.money >= wage:
		state.pay("lohn", -wage)
		r.money = Economy.cents(r.money + wage)
		r.opinion = mini(r.opinion + 1, 100)
