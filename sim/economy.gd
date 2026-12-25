extends RefCounted
## geld, talpreise und handel mit aussen (design 9). der stand liegt in world_state.

const Hardship = preload("res://sim/hardship.gd")

const DAYS := 5
const MIN_DEMAND := 10.0
const STEP := 0.2
const SELL := 0.8
const BUY := 1.25
## nach `depth` verkauften einheiten ist der preis um ein viertel gefallen
const DEPTH_KEPT := 0.75
const RECOVERY := 0.3
## der händler kommt jeden vierten tag, von `opens` bis `closes` uhr
const MERCHANT_DAYS := 4
const MERCHANT_OPENS := 8.0
const MERCHANT_CLOSES := 18.0
const MERCHANT_STOCK := {"nagelpaket": 40, "kohle": 10, "roheisen": 6, "saatgut": 4, "werkzeug": 2, "verpflegung": 30, "mehl": 6, "kleidung": 12, "whiskey": 24, "wolle": 12, "baumwolle": 6, "revolver": 2, "gewehr": 2, "patronen": 20, "raeudebad": 6}


## flaschen je einwohner und tag, die ein saloon ausschenkt (gemessen im saloon-lauf: etwa 6 flaschen am tag bei 45 bewohnern).
const PUB_BOTTLES := 0.14


## wie viel von einer ware ein laden für `days` tage vorrätig haben soll.
## gewohnheitswaren: einwohner × anteil ÷ abstand; im saloon zählt der ausschank.
static func shelf_goal(state: RefCounted, building: String, good: String, eaters: int, days: float) -> int:
	if state.catalog.buildings[building].has("pour") and good == "whiskey":
		return ceili(eaters * PUB_BOTTLES * days)
	var habit: Dictionary = state.catalog.goods[good].get("habit", {})
	if habit.is_empty():
		return 0
	return ceili(eaters * float(habit.get("share", 1.0)) * days / float(habit.every))


static func cents(amount: float) -> float:
	return roundf(amount * 100.0) / 100.0


## deutsche schreibweise: 1,50
static func text(amount: float) -> String:
	return ("%.2f" % amount).replace(".", ",")


static func base(state: RefCounted, good: String) -> float:
	var data: Dictionary = state.catalog.goods[good]
	# gold hatte einen festen preis, es folgt dem index nicht
	return float(data.get("price", 0.0)) * (1.0 if data.get("fixed", false) else state.price_index())


## was eine einheit gerade bringt: bei viel angebot weniger.
static func sell_price(state: RefCounted, good: String, extra: float = 0.0) -> float:
	var depth := float(state.catalog.goods[good].get("depth", 20))
	return base(state, good) * float(state.catalog.goods[good].get("sell", SELL)) * pow(DEPTH_KEPT, (state.market.get(good, 0.0) + extra) / depth)


static func buy_price(state: RefCounted, good: String) -> float:
	return base(state, good) * BUY


static func revenue(state: RefCounted, sell: Dictionary) -> float:
	var total := 0.0
	for good: String in sell:
		for i: int in sell[good]:
			total += sell_price(state, good, i)
	return cents(total)


static func cost(state: RefCounted, buy: Dictionary) -> float:
	var total := 0.0
	for good: String in buy:
		total += buy_price(state, good) * buy[good]
	return cents(total)


## prüft ein geschäft: verkauft wird aus dem wagen, gekauftes kommt hinein.
static func problem(state: RefCounted, sell: Dictionary, buy: Dictionary, merchant: bool) -> String:
	if state.wagon_away and not merchant:
		return "TRADE_WAGON_AWAY"
	if merchant and not state.is_near(state.wagon_position):
		return "TRADE_WAGON_FAR"
	if not merchant and Hardship.snowed_in(state):
		return "TRADE_SNOWED_IN"
	var weight: float = state.wagon_storage.weight()
	var any := false
	for good: String in sell:
		if sell[good] > state.wagon_storage.count(good):
			return "TRADE_NOT_IN_WAGON"
		if base(state, good) <= 0.0:
			return "TRADE_NOT_WANTED"
		weight -= sell[good] * float(state.catalog.goods[good].kg)
		any = any or sell[good] > 0
	for good: String in buy:
		if buy[good] <= 0:
			continue
		if not state.catalog.goods[good].get("import", false) or not state.available(good):
			return "TRADE_NOT_SOLD"
		if merchant and buy[good] > state.merchant.get("stock", {}).get(good, 0):
			return "TRADE_MERCHANT_STOCK"
		weight += buy[good] * float(state.catalog.goods[good].kg)
		any = true
	if not any:
		return "TRADE_NOTHING"
	if weight > state.wagon_storage.capacity_kg + 0.001:
		return "TRADE_TOO_HEAVY"
	if cost(state, buy) > state.money + revenue(state, sell) + 0.001:
		return "TRADE_NO_MONEY"
	return ""


static func trade(state: RefCounted, sell: Dictionary, buy: Dictionary, merchant: bool) -> String:
	var trouble := problem(state, sell, buy, merchant)
	if trouble != "":
		return trouble
	var balance := cents(revenue(state, sell) - cost(state, buy))
	for good: String in sell:
		state.wagon_storage.remove(good, sell[good])
		state.market[good] = state.market.get(good, 0.0) + sell[good]
	for good: String in buy:
		if buy[good] <= 0:
			continue
		state.wagon_storage.add(good, buy[good])
		if merchant:
			state.merchant.stock[good] -= buy[good]
	state.pay("handel", balance)
	state.changed.emit("wagon", 0)
	return ""


## ein tag ist um: bilanz weiterschieben, preise bewegen, der markt erholt sich.
static func new_day(state: RefCounted) -> void:
	state.ledger = {"today": {}, "yesterday": state.ledger.today}
	for good: String in state.catalog.goods:
		var start := base(state, good)
		if start <= 0.0:
			continue
		var days: Array = state.used.get(good, [0.0])
		var demand := 0.0
		for amount: float in days:
			demand += amount
		var goal := start * clampf(sqrt(maxf(demand, MIN_DEMAND) / maxf(state.stock(good), 1.0)), 0.5, 2.5)
		var now: float = state.price(good)
		state.prices[good] = now + STEP * (goal - now)
		days.append(0.0)
		while days.size() > DAYS:
			days.pop_front()
		state.used[good] = days
	for good: String in state.market.keys():
		state.market[good] *= 1.0 - RECOVERY
		if state.market[good] < 0.01:
			state.market.erase(good)
