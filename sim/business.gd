extends RefCounted
## grundstücke und die eigenen betriebe der bewohner (design 9.4).
## ein betrieb steht an seinem gebäude: site.business = {"owner", "deal", "cash", "broke", "sales"}.

const Economy = preload("res://sim/economy.gd")
const Saloon = preload("res://sim/saloon.gd")

const PLOT := "grundstueck"
const DEALS := ["pacht", "verkauf"]
## produktive spielminuten eines werktags
const WORK_MINUTES := 390.0
## mehr esser je laden, und ein weiterer lohnt
const SHOP_CROWD := 20
## ab diesem vielfachen des grundpreises gilt eine ware als knapp
const SCARCE := 1.2


static func _data(state: RefCounted, key: String) -> float:
	return float(state.catalog.business[key])


static func rent(state: RefCounted) -> float:
	return state.indexed(_data(state, "lot_rent"))


static func lot_price(state: RefCounted) -> float:
	return state.indexed(_data(state, "lot_price"))


static func set_offer(state: RefCounted, site_id: int, offer: String) -> void:
	state.sites[site_id].business.offer = offer
	state.changed.emit("site", site_id)


## grundstücke, die noch keiner genommen hat.
static func plots(state: RefCounted) -> Array:
	return state.sites.keys().filter(func(id: int) -> bool: return state.sites[id].building == PLOT)


## der betrieb dieser person, sonst -1.
static func site_of(state: RefCounted, resident_id: int) -> int:
	for site: RefCounted in state.sites.values():
		if int(site.business.get("owner", 0)) == resident_id:
			return site.id
	return -1


static func _count(state: RefCounted, building: String) -> int:
	return state.sites.values().filter(func(s: RefCounted) -> bool: return s.building == building).size()


## was bis zum dorf noch fehlt: "people" und die namen der gebäude.
static func obstacles(state: RefCounted, people: RefCounted) -> Array:
	var result := []
	if people.eaters() < int(_data(state, "village")):
		result.append("people")
	for building: String in ["laden", "saegemuehle"]:
		if not state.sites.values().any(func(s: RefCounted) -> bool: return s.building == building and s.complete()):
			result.append(building)
	return result


## anteil, den der besitzer behält, wenn er für dich arbeitet (mühlenabgabe, handwerkerlohn); 0 = kauft und verkauft selbst.
static func toll(state: RefCounted, trade: String) -> float:
	return float(state.catalog.buildings[trade].get("toll", 0.0))


static func trades(state: RefCounted) -> Array:
	return state.catalog.buildings.keys().filter(func(id: String) -> bool: return state.catalog.buildings[id].get("business", false))


static func _is_herd(state: RefCounted, building: String) -> bool:
	return state.catalog.buildings[building].get("herd", false)


static func _is_shop(state: RefCounted, building: String) -> bool:
	return state.catalog.buildings[building].get("shop", false)


## gefragt ist, was es nicht gibt oder wovon es zu wenig gibt.
static func _wanted(state: RefCounted, people: RefCounted, trade: String) -> bool:
	if int(state.lockout.get(trade, -1)) > state.day:
		return false
	if people.eaters() < int(state.catalog.buildings[trade].get("min_eaters", 0)):
		return false
	var there := _count(state, trade)
	if there == 0:
		return true
	if _is_shop(state, trade):
		return people.eaters() > int(state.catalog.buildings[trade].get("crowd", SHOP_CROWD)) * there
	var job: Dictionary = state.catalog.jobs[state.catalog.buildings[trade].station.recipes[0].job]
	return job.outputs.keys().any(func(good: String) -> bool: return state.price(good) >= SCARCE * Economy.base(state, good))


## was eine einheit als einsatz wirklich kostet: eingeführtes zu bozeman-preisen mit aufschlag, sonst der talpreis.
static func input_cost(state: RefCounted, good: String) -> float:
	return state.buy_price(good) if state.catalog.goods[good].get("import", false) else state.price(good)


## durchgänge je werktag, begrenzt vom platz für fertiges.
static func _cycles(state: RefCounted, trade: String) -> float:
	var station: Dictionary = state.catalog.buildings[trade].station
	var recipe: Dictionary = station.recipes[0]
	var job: Dictionary = state.catalog.jobs[recipe.job]
	var cycles := WORK_MINUTES / float(recipe.minutes)
	for good: String in job.outputs:
		cycles = minf(cycles, float(station.output_max) / int(job.outputs[good]))
	return cycles


## was ein werktag ungefähr abwirft: der erlös eines ganzen tages (die preise fallen beim verkaufen) minus den echten einkauf.
static func day_profit(state: RefCounted, people: RefCounted, trade: String) -> float:
	if _is_shop(state, trade):
		return _shop_profit(state, people, trade)
	if _is_herd(state, trade):
		return state.livestock.day_profit(state)
	var cycles := _cycles(state, trade)
	var job: Dictionary = state.catalog.jobs[state.catalog.buildings[trade].station.recipes[0].job]
	var sales := {}
	for good: String in job.outputs:
		sales[good] = int(cycles * int(job.outputs[good]))
	if toll(state, trade) > 0.0:
		# auf anteil: material und fertiges gehören den kunden, ihm bleibt sein anteil
		return Economy.revenue(state, sales) * toll(state, trade)
	var costs := 0.0
	for good: String in job.get("inputs", {}):
		costs += cycles * int(job.inputs[good]) * input_cost(state, good)
	return Economy.revenue(state, sales) - costs


## was ein laden an einem tag ungefähr abwirft: aufschlag auf das, was die dörfler dort kaufen.
static func _shop_profit(state: RefCounted, people: RefCounted, trade: String) -> float:
	var data: Dictionary = state.catalog.buildings[trade]
	if data.has("pour"):
		return Saloon.day_profit(state, people)
	var markup := _data(state, "shop_markup") - 1.0
	if "verpflegung" in data.sells:
		return people.eaters() * state.price("verpflegung") * markup
	var profit := float(data.get("service", 0.0))
	for good: String in data.sells:
		var habit: Dictionary = state.catalog.goods[good].get("habit", {})
		if not habit.is_empty():
			profit += people.eaters() * float(habit.get("share", 1.0)) / float(habit.every) * state.price(good) * markup
	return profit


## ist der markt für die waren noch nicht zugeschüttet?
static func _market_open(state: RefCounted, trade: String) -> bool:
	if _is_shop(state, trade):
		return true
	var job: Dictionary = state.catalog.jobs[state.catalog.buildings[trade].station.recipes[0].job]
	for good: String in job.outputs:
		if state.sell_price(good) < _data(state, "min_demand") * Economy.base(state, good) * Economy.SELL:
			return false
	return true


## liegt vor ort, was nicht aus bozeman kommt (stämme, bretter), für ein paar arbeitstage?
static func supplied(state: RefCounted, trade: String) -> bool:
	if _is_shop(state, trade):
		return true
	var job: Dictionary = state.catalog.jobs[state.catalog.buildings[trade].station.recipes[0].job]
	var on_share := toll(state, trade) > 0.0
	for good: String in job.get("inputs", {}):
		# auf anteil liegt auch das eingeführte schon bei dir, sonst gibt es nichts zu tun
		if state.catalog.goods[good].get("import", false) and not on_share:
			continue
		# auf anteil kommt das material von den kunden, nach bedarf: zwei durchgänge genügen als anfang
		var rounds: float = float(_data(state, "supply_days")) if on_share else _data(state, "supply_days") * _cycles(state, trade)
		if state.stock(good) < ceili(rounds * int(job.inputs[good])):
			return false
	return true


## das gewerbe, das sich jemand aussuchen würde, oder "".
## `forced` (testhilfe) nimmt auch eines, das sich nicht lohnt.
static func best_trade(state: RefCounted, people: RefCounted, forced: bool = false) -> String:
	var choices := trades(state).filter(func(t: String) -> bool: return _wanted(state, people, t) and (forced or (_market_open(state, t) and supplied(state, t))))
	if choices.is_empty() and forced:
		choices = trades(state)
	var best := ""
	var most := -INF
	for trade: String in choices:
		var profit := day_profit(state, people, trade)
		if profit > most:
			most = profit
			best = trade
	if not forced and most < _data(state, "margin") * (state.wage() + rent(state)):
		return ""
	return best


## tage, die ein besitzer allein für sein haus braucht.
static func build_days(state: RefCounted, trade: String) -> float:
	return state.catalog.buildings[trade].parts.size() / _data(state, "build_parts_per_day")


## material fürs haus, lohn und pacht bis es steht, und ein paar tage danach.
static func capital(state: RefCounted, trade: String) -> float:
	var total: float = (build_days(state, trade) + _data(state, "reserve_days")) * (state.wage() + rent(state))
	var needed: Dictionary = state.catalog.materials(trade)
	for good: String in needed:
		total += needed[good] * state.price(good)
	if _is_herd(state, trade):
		total += state.livestock.start_cost(state)
	return Economy.cents(total)


## jemand nimmt das erste freie grundstück, wenn alles passt.
static func found(state: RefCounted, people: RefCounted, forced: bool = false) -> bool:
	var free := plots(state)
	if free.is_empty() or (not forced and not obstacles(state, people).is_empty()):
		return false
	var trade := best_trade(state, people, forced)
	if trade == "":
		return false
	var cash := capital(state, trade)
	# ein teil des geldes muss er selbst mitbringen, sonst ist es kein betrieb, sondern ein geschenk
	var founder: RefCounted = people.founder(0.0 if forced else _data(state, "own_share") * cash)
	if founder == null:
		return false
	var site: RefCounted = state.sites[free[0]]
	var deal: String = site.business.offer
	if deal == "verkauf":
		cash += lot_price(state)
	# erst das ersparte, den rest bringt man von zu hause mit
	founder.money = Economy.cents(founder.money - minf(founder.money, cash))
	if deal == "verkauf":
		cash -= lot_price(state)
		state.pay("grundstueck", lot_price(state))
	state.convert_site(site.id, trade, {"owner": founder.id, "deal": deal, "cash": Economy.cents(cash), "broke": 0, "sales": 0.0, "season_sales": 0.0})
	if _is_herd(state, trade):
		# das vieh kauft er gleich mit: es steht auf der weide, sobald das haus fertig ist
		site.business.cash = Economy.cents(maxf(site.business.cash - state.livestock.start_cost(state), 0.0))
	people.take_over(founder, trade)
	return true


## was eine ware in diesem betrieb kostet.
static func price(state: RefCounted, site_id: int, good: String) -> float:
	var markup := _data(state, "shop_markup") if _is_shop(state, state.sites[site_id].building) else 1.0
	return Economy.cents(state.price(good) * markup)


## wo er fertige waren liegen hat.
static func shelf(state: RefCounted, site_id: int) -> RefCounted:
	var site: RefCounted = state.sites[site_id]
	return site.storage if _is_shop(state, site.building) else site.output


## du kaufst bei ihm, so viel da ist, in deine hände passt und du bezahlen kannst.
static func buy(state: RefCounted, site_id: int, good: String) -> int:
	if not state.is_private(site_id) or shelf(state, site_id) == null:
		return 0
	var stored: RefCounted = shelf(state, site_id)
	var each := price(state, site_id, good)
	var amount: int = stored.count(good)
	if each > 0.0:
		amount = mini(amount, int(state.money / each + 0.0001))
	var moved: int = state.inventory.add(good, amount)
	if moved <= 0:
		return 0
	stored.remove(good, moved)
	var cost := Economy.cents(state.price(good) * moved if not _is_shop(state, state.sites[site_id].building) else each * moved)
	state.pay("einkauf", -cost)
	state.sites[site_id].business.cash = Economy.cents(state.sites[site_id].business.cash + cost)
	state.changed.emit("station", site_id)
	state.changed.emit("inventory", 0)
	return moved


## jeden morgen: verkaufen, nachbestellen, pacht und lebensunterhalt.
static func daily(state: RefCounted, people: RefCounted) -> void:
	for id: int in state.sites.keys():
		if not state.is_private(id):
			continue
		var site: RefCounted = state.sites[id]
		var business: Dictionary = site.business
		var owner: RefCounted = people.residents.get(int(business.owner))
		if owner == null:
			close(state, people, id)
			continue
		_sell(state, site)
		_order(state, people, site)
		var short := false
		if business.deal == "pacht":
			var due := rent(state)
			if business.cash >= due:
				business.cash = Economy.cents(business.cash - due)
				state.pay("pacht", due)
			else:
				short = true
		var living: float = state.wage()
		if business.cash >= living:
			business.cash = Economy.cents(business.cash - living)
			owner.money = Economy.cents(owner.money + living)
		else:
			short = true
		business.broke = int(business.broke) + 1 if short else 0
		if business.broke >= int(_data(state, "broke_days")):
			close(state, people, id)


## fertiges geht mit dem fuhrmann nach bozeman und drückt dort auch deinen preis.
static func _sell(state: RefCounted, site: RefCounted) -> void:
	site.business.sales = 0.0
	if site.output == null or not site.complete():
		return
	var goods := {}
	for good: String in site.output.counts:
		# das heu bleibt für den winter auf dem hof
		if Economy.base(state, good) > 0.0 and not (good == "heu" and not site.herd.is_empty()):
			goods[good] = site.output.count(good)
	if goods.is_empty():
		return
	var share := toll(state, site.building)
	if share > 0.0:
		goods = _return_to_customers(state, site, goods, share)
		if goods.is_empty():
			return
	site.business.sales = Economy.revenue(state, goods)
	site.business.cash = Economy.cents(site.business.cash + site.business.sales)
	site.business.season_sales = Economy.cents(site.business.get("season_sales", 0.0) + site.business.sales)
	for good: String in goods:
		state.market[good] = state.market.get(good, 0.0) + goods[good]
		site.output.remove(good, goods[good])
	state.changed.emit("station", site.id)


## auf anteil: der besitzer behält seinen anteil, der rest liegt vor der tür für dich.
## angebrochene säcke merkt er sich bis zum nächsten tag.
static func _return_to_customers(state: RefCounted, site: RefCounted, goods: Dictionary, share: float) -> Dictionary:
	var rest: Dictionary = site.business.get_or_add("rest", {})
	var kept := {}
	for good: String in goods:
		var owed: float = float(rest.get(good, 0.0)) + goods[good] * share
		var mine := mini(int(owed + 0.0001), goods[good])
		rest[good] = owed - mine
		if mine > 0:
			kept[good] = mine
		if goods[good] - mine > 0:
			state.drop(good, goods[good] - mine, site.position.x + 3.5, site.position.y)
		site.output.remove(good, goods[good] - mine)
	state.changed.emit("station", site.id)
	return kept


## was es bei dir nicht gibt, aber in bozeman, kommt von dort.
static func _order(state: RefCounted, people: RefCounted, site: RefCounted) -> void:
	var needed := {}
	var target: RefCounted = null
	if not site.complete():
		needed = site.missing()
	elif _is_shop(state, site.building):
		target = site.storage
		var portions: int = people.eaters()
		for food: String in target.counts:
			portions -= target.count(food) * int(state.catalog.goods[food].get("ne", 0))
		needed = {"verpflegung": portions}
		# was die dörfler sonst noch kaufen: für gut zehn tage, nur was dieser laden führt
		var sells: Array = state.catalog.buildings[site.building].sells
		if not "verpflegung" in sells:
			needed = {}
		for good: String in sells:
			var habit: Dictionary = state.catalog.goods[good].get("habit", {})
			if (habit.is_empty() and not state.catalog.buildings[site.building].has("pour")) or (habit.has("season") and state.season() != int(habit.season)):
				continue
			needed[good] = Economy.shelf_goal(state, site.building, good, people.eaters(), 10.0) - target.count(good)
	elif toll(state, site.building) > 0.0:
		# das material bringen die kunden
		return
	else:
		target = site.input
		var inputs: Dictionary = state.station_inputs(site.id)
		# so viel, wie für die durchgänge reicht, die der platz für das größte teil zulässt
		var biggest := 1
		for good: String in inputs:
			biggest = maxi(biggest, int(inputs[good]))
		var cycles: int = state.input_max(site.id) / biggest
		for good: String in inputs:
			needed[good] = cycles * int(inputs[good]) - target.count(good)
	for good: String in needed:
		if not state.catalog.goods[good].get("import", false) or state.stock(good) > 0:
			continue
		var each: float = state.buy_price(good)
		var amount := mini(int(needed[good]), int(site.business.cash / each + 0.0001))
		if amount <= 0:
			continue
		site.business.cash = Economy.cents(site.business.cash - each * amount)
		if target == null:
			state.add_to_pile(site.id, good, amount)
		else:
			target.add(good, amount)
			state.changed.emit("station", site.id)


## pleite oder weggezogen: haus und bestand gehören dir.
static func close(state: RefCounted, people: RefCounted, site_id: int) -> void:
	var owner: RefCounted = people.residents.get(int(state.sites[site_id].business.owner))
	var building: String = state.sites[site_id].building
	state.lockout[building] = state.day + int(_data(state, "lockout_days"))
	state.sites[site_id].business = {}
	state.changed.emit("site", site_id)
	if owner != null:
		people.give_up(owner, building)
