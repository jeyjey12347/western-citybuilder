extends SceneTree
## balancing-schnelllauf: ein bürgermeister-bot spielt die stadt ohne grafik durch.
## der bot kauft häuser und betriebe (sofort fertig, bezahlt mit material zu talpreisen),
## verteilt dauer-aufträge und fährt nach bozeman. alles andere läuft mit den echten regeln.
## aufruf: godot --headless --path . -s res://tools/schnelllauf.gd -- tage=2460 csv=/tmp/lauf.csv [steuern=aus] [bank=an] [wachstum=ehrgeizig] [fortschritt] [zeiten] [betriebe]
## ohne `wachstum=ehrgeizig` baut der bot nur neue wohnungen, wenn die kasse zehn tage löhne trägt und alle satt sind.

const Town = preload("res://sim/town.gd")
const Bank = preload("res://sim/bank.gd")
const Economy = preload("res://sim/economy.gd")
const Hardship = preload("res://sim/hardship.gd")
const Upkeep = preload("res://sim/upkeep.gd")
const Business = preload("res://sim/business.gd")

const TRIP_MINUTES := 2880
const EXPORTS := ["brett", "moebel", "brot", "gemuese", "mehl", "stein", "stamm"]
## wie viel davon im lager bleibt, der rest wird exportiert
const KEEP := {"brett": 30, "moebel": 0, "brot": 30, "gemuese": 20, "mehl": 10, "stein": 40, "stamm": 30}

var main: Node
var state: RefCounted
var people: RefCounted
var days := 2460
var csv_path := "/tmp/schnelllauf.csv"
var taxes_on := true
var bank_on := false
var ambitious := false
## zum vergleichen mit 5.5: die zuzugsbremse (design 9.9) ausschalten
var free_growth := false
## der fuhrmann fährt statt des bots (design 9.10); aufruf mit `fuhrmann=an`
## `betriebe=privat`: der bot baut mühle, bäckerei, schmiede und schreinerei nicht selbst, das überlässt er den bewohnern
var leave_trades := false
var use_carter := false
## `wetter=aus` zum vergleichen; gezählt wird, was es anrichtet
var with_weather := true
var weather_seed := 1865
var hardship := {}
## feuer und einstürze; mit `feuer` einzeln aufgelistet
var fires := {}
var carter_id := -1
var seen_trip := -1
var back_day := -1
var last_trip := -100
var year_sum := {}
var counters := {"arrived": 0, "left": 0, "closed": 0, "founded": 0, "trips": 0, "taxes": 0.0, "hungry": 0, "unpaid": 0, "sold": 0.0}
var started := 0
var by_building := {}
var sample := {"sat": 0.0, "mood": 0.0, "n": 0}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"tage": days = int(parts[1])
			"csv": csv_path = parts[1]
			"steuern": taxes_on = parts[1] != "aus"
			"bank": bank_on = parts[1] == "an"
			"wachstum": ambitious = parts[1] == "ehrgeizig"
			"zuzug": free_growth = parts[1] == "frei"
			"wetter": with_weather = parts[1] != "aus"
			"zufall": weather_seed = int(parts[1])
			"fuhrmann": use_carter = parts[1] == "an"
			"betriebe": leave_trades = parts.size() > 1 and parts[1] == "privat"
	_run.call_deferred()


func _spot(building: String) -> Vector2:
	var centre: Vector2 = state.wagon_position
	for ring in range(2, 80):
		var radius := ring * 4.0
		for step in ring * 8:
			var at := centre + Vector2.from_angle(TAU * step / (ring * 8.0)) * radius
			if state.placement_problem(building, at.x, at.y, 0.0) == "":
				return at
	return Vector2.INF


func _cost(building: String) -> float:
	var total := 0.0
	var needed: Dictionary = state.catalog.materials(building)
	for good: String in needed:
		var each: float = state.buy_price(good) if state.catalog.goods[good].get("import", false) else state.price(good)
		total += each * needed[good]
	if building == "feld":
		total += state.buy_price("saatgut")
	return Economy.cents(total)


func _count(building: String) -> int:
	var total := 0
	for site: RefCounted in state.sites.values():
		if site.building == building:
			total += 1
	return total


func _buy(building: String, reserve: float) -> bool:
	var cost := _cost(building)
	if state.money - cost < reserve:
		return false
	var at := _spot(building)
	if at == Vector2.INF:
		return false
	state.pay("bau", -cost)
	var id: int = state.start_site(building, at.x, at.y, 0.0)
	state.finish_site(id)
	return true


## was der bürgermeister heute kauft: wohnraum zuerst, dann was die leute brauchen.
func _expand() -> void:
	var n: int = people.eaters()
	# mindestens das lohnpolster, das der zuzug verlangt, plus einen tag
	var reserve: float = (float(state.catalog.growth.wage_days) + 1.0) * (n + 1) * state.wage()
	# etwas kasse bleibt für waren, die die bewohner im laden kaufen
	if _count("laden") > 0:
		reserve += 25.0
	# neue wohnungen nur, wenn die kasse mehrere tage löhne trägt und alle satt sind
	var healthy: bool = ambitious or (state.money > 10.0 * n * state.wage() and _fed(state.day) > 0.8)
	if people.free_beds() < 2 and (healthy or n < 6) and _buy("blockhuette", 0.0):
		return
	# der laden zuerst und ohne lohnpolster: ohne ihn gibt es keine ausgaben der bewohner und keine betriebe
	if n >= 4 and _count("laden") < 1 + n / 30 and _buy("laden", 0.0):
		return
	var wanted := [
		["vorratsschuppen", 1 + n / 14],
		["brunnen", 1 if n >= 2 else 0],
		["saegemuehle", 1 + n / 30],
		["feld", 2 + int(n * 0.6)],
		["muehle", 1 if n >= 5 else 0],
		["baeckerei", 1 if n >= 5 else 0],
		["laden", 1 + n / 30 if n >= 4 else 0],
		["steinbruch", 1 if n >= 8 else 0],
		["schreinerei", 1 + n / 50 if n >= 6 else 0],
		["schmiede", 1 if n >= 20 else 0],
	]
	for entry: Array in wanted:
		if leave_trades and entry[0] in ["muehle", "baeckerei", "schmiede", "schreinerei"]:
			continue
		if _count(entry[0]) < int(entry[1]):
			if _buy(entry[0], reserve):
				return
	if bank_on and n >= 30 and _count("bank") == 0:
		_buy("bank", reserve)
	# grundstücke für bewohner, sobald das dorf steht
	if n >= 41 and Business.plots(state).size() < 1 + n / 60 and _count("grundstueck") < 1 + n / 60:
		var at := _spot("grundstueck")
		if at != Vector2.INF:
			state.start_site("grundstueck", at.x, at.y, 0.0)


func _targets(n: int) -> Array:
	var list: Array = []
	var add := func(order: String, count: int) -> void:
		for i in count:
			list.append(order)
	var mills: int = people._stations("mahlen").size()
	var bakeries: int = people._stations("backen").size()
	var sawmills: int = people._stations("saegen").size()
	# nicht auf vorrat fällen: liegen schon genug stämme herum, ruht das fällen
	var logs: int = state.stock("stamm")
	for item: Dictionary in state.items.values():
		if item.good == "stamm":
			logs += int(item.count)
	var felling := logs < 30 + 6 * n
	if felling:
		add.call("faellen", 1)
	add.call("tragen", 1)
	if people._anything_to_mend():
		add.call("ausbessern", 1)
	add.call("feld", mini(people._fields().size(), maxi(1, n / 2)))
	add.call("saegen", mini(sawmills, 1 + n / 25))
	add.call("mahlen", mini(mills, 1 + n / 40))
	add.call("backen", mini(bakeries, 1 + n / 40))
	add.call("brechen", mini(people._stations("brechen").size(), 1))
	add.call("schreinern", mini(people._stations("schreinern").size(), 1 if n >= 12 else 0))
	add.call("schmieden", mini(people._stations("schmieden").size(), 1 if n >= 25 else 0))
	add.call("tragen", n / 8)
	if felling:
		add.call("faellen", n / 4)
	return list


func _assign() -> void:
	if use_carter and not people.residents.has(carter_id):
		carter_id = -1
	var workers: Array = people.residents.values().filter(func(r: RefCounted) -> bool: return not r.test and not people.owns_business(r) and r.id != carter_id)
	if use_carter and carter_id < 0 and workers.size() >= 12:
		var driver: RefCounted = workers.pop_back()
		carter_id = driver.id
		people.set_standing(driver.id, true, "fuhrmann")
	var targets := _targets(workers.size())
	var have := {}
	for r: RefCounted in workers:
		have[r.standing] = have.get(r.standing, 0) + 1
	var missing: Array = []
	for order: String in targets:
		if have.get(order, 0) > 0:
			have[order] -= 1
		else:
			missing.append(order)
	var idle: Array = workers.filter(func(r: RefCounted) -> bool: return r.standing == "" or have.get(r.standing, 0) > 0 and r.standing != "")
	for r: RefCounted in idle:
		if missing.is_empty():
			if r.standing != "":
				people.set_standing(r.id, false)
			continue
		if r.standing != "" and have.get(r.standing, 0) <= 0:
			continue
		if r.standing != "":
			have[r.standing] -= 1
		people.set_standing(r.id, true, missing.pop_front())


func _wagon_marks() -> void:
	state.wagon_unload = true
	for good: String in EXPORTS:
		state.set_wagon_load(good, state.stock(good) > int(KEEP.get(good, 0)))


## was die betriebe von draussen brauchen.
func _imports() -> Dictionary:
	var want := {}
	var fields: int = people._fields().size()
	var seed_stock: int = state.stock("saatgut")
	for site: RefCounted in state.sites.values():
		if site.input == null:
			continue
		var data: Dictionary = state.catalog.buildings[site.building].get("station", {})
		for recipe: Dictionary in data.get("recipes", []):
			for good: String in state.catalog.jobs[recipe.job].get("inputs", {}):
				if state.catalog.goods[good].get("import", false) and good != "saatgut":
					want[good] = 20
	if fields > 0 and seed_stock + state.wagon_storage.count("saatgut") < fields:
		want["saatgut"] = fields - seed_stock
	var eaters: int = people.eaters()
	# was die dörfler im laden kaufen (kleidung, whiskey, im winter kohle), für gut zwanzig tage
	var shop := false
	for site: RefCounted in state.sites.values():
		shop = shop or state.is_shop(site)
	if shop:
		for good: String in state.catalog.goods:
			var habit: Dictionary = state.catalog.goods[good].get("habit", {})
			if habit.is_empty() or (habit.has("season") and state.season() != int(habit.season)):
				continue
			want[good] = maxi(int(want.get(good, 0)), ceili(eaters * 20.0 / float(habit.every)))
	var food: int = state.stock("verpflegung") + state.stock("brot") * 1 + state.stock("gemuese") * 4
	if food < eaters * 3:
		want["verpflegung"] = eaters * 4
	return want


func _trip(day: int) -> void:
	var sell := {}
	for good: String in EXPORTS:
		var have: int = state.wagon_storage.count(good)
		if have > 0 and Economy.base(state, good) > 0.0:
			sell[good] = have
	var buy := {}
	var want := _imports()
	var cash: float = state.money + Economy.revenue(state, sell)
	var budget: float = cash - 6.0 * people.eaters() * state.wage()
	if want.has("verpflegung"):
		# essen zuerst, auch wenn danach der lohn knapp wird
		var meals := mini(int(want.verpflegung), int(cash * 0.6 / maxf(float(state.buy_price("verpflegung")), 0.01)))
		if meals > 0:
			buy.verpflegung = meals
			budget -= meals * state.buy_price("verpflegung")
		want.erase("verpflegung")
	# waren für den laden: ein dritel der kasse ist dafür da, auch wenn danach der lohnpuffer fehlt
	var shop_budget: float = cash * 0.34
	for good: String in want.keys():
		if not state.catalog.goods[good].has("habit"):
			continue
		var amount: int = mini(int(want[good]) - int(state.stock(good)), int(shop_budget / maxf(float(state.buy_price(good)), 0.01)))
		if amount > 0:
			buy[good] = amount
			shop_budget -= amount * state.buy_price(good)
			budget -= amount * state.buy_price(good)
		want.erase(good)
	for good: String in want:
		var amount: int = int(want[good]) - int(state.stock(good))
		if good == "saatgut" or good == "verpflegung":
			amount = int(want[good])
		amount = mini(amount, int(budget / maxf(float(state.buy_price(good)), 0.01)))
		if amount > 0:
			buy[good] = amount
			budget -= amount * state.buy_price(good)
	if sell.is_empty() and buy.is_empty():
		return
	while Economy.problem(state, sell, buy, false) in ["TRADE_TOO_HEAVY", "TRADE_NO_MONEY"] and not buy.is_empty():
		var biggest: String = buy.keys()[0]
		for good: String in buy:
			if buy[good] > buy[biggest]:
				biggest = good
		buy[biggest] = buy[biggest] / 2
		if buy[biggest] <= 0:
			buy.erase(biggest)
	if state.trade(sell, buy, false) != "":
		return
	state.wagon_away = true
	back_day = day + Hardship.trip_days(state)
	last_trip = day
	counters.trips += 1
	counters.sold += Economy.revenue(state, sell)
	if OS.get_cmdline_user_args().has("fortschritt"):
		print("  fahrt tag %d: verkauft %s gekauft %s kasse %.1f" % [day, sell, buy, state.money])


func _no_taxes() -> void:
	for kind: String in Town.KINDS:
		Town.set_rate(state, null, kind, 0.0)


func _daily(day: int) -> void:
	if back_day >= 0 and day >= back_day:
		state.wagon_away = false
		back_day = -1
	if use_carter:
		state.wagon_unload = true
	if OS.get_cmdline_user_args().has("betriebe") and day >= 100:
		for id: int in state.sites.keys():
			if state.is_private(id):
				var b: Dictionary = state.sites[id].business
				var owner: RefCounted = people.residents.get(int(b.owner))
				var missing := 0
				for good: String in state.sites[id].missing():
					missing += int(state.sites[id].missing()[good])
				print("  tag %d %s #%d kasse %.2f schuld %d fertig %s fehlt %d besitzer %s/%s/%s haul=%s vorrat=%s ausgang=%s verkauft=%.2f" % [day, state.sites[id].building, id, b.cash, b.broke, state.sites[id].complete(), missing, owner.order if owner else "?", owner.activity if owner else "?", owner.job_key if owner else "?", owner.haul if owner else "?", state.sites[id].input.counts if state.sites[id].input != null else "-", state.sites[id].output.counts if state.sites[id].output != null else "-", b.sales])
	_assign()
	_expand()
	_wagon_marks()
	if use_carter and carter_id >= 0:
		# erst ab zwölf arbeitern lohnt sich ein eigener fuhrmann, vorher fährt der bot selbst
		if int(state.trip.last) != seen_trip:
			seen_trip = int(state.trip.last)
			counters.trips += 1
	elif back_day < 0 and day - last_trip >= 2:
		var load := 0.0
		for good: String in EXPORTS:
			load += state.wagon_storage.count(good) * Economy.sell_price(state, good)
		if load >= 25.0 or day - last_trip >= 20:
			_trip(day)
	if bank_on and Bank.available(state):
		state.bank.auto = true
		_bank()
	for kind: String in state.ledger.yesterday:
		year_sum[kind] = year_sum.get(kind, 0.0) + state.ledger.yesterday[kind]


func _bank() -> void:
	var spare: float = state.money - 8.0 * people.eaters() * state.wage() - 50.0
	if spare > 20.0:
		Bank.deposit(state, spare)
	elif state.money < 2.0 * people.eaters() * state.wage() and state.bank.deposit > 0.0:
		Bank.withdraw(state, minf(state.bank.deposit, 5.0 * people.eaters() * state.wage()))


## warum gründet keiner? (nur bei `gruendung`)
func _why_no_founding() -> String:
	var parts: Array = []
	parts.append("hindernisse %s" % [Business.obstacles(state, people)])
	parts.append("plätze %d" % Business.plots(state).size())
	var founder: RefCounted = people.founder()
	parts.append("gründer %.1f $" % (founder.money if founder != null else -1.0))
	for trade: String in Business.trades(state):
		parts.append("%s[gew=%s offen=%s vers=%s gew.=%.2f kap=%.1f]" % [trade, Business._wanted(state, people, trade), Business._market_open(state, trade), Business.supplied(state, trade), Business.day_profit(state, people, trade), Business.capital(state, trade)])
	return "; ".join(parts)


func _savings() -> float:
	var total := 0.0
	for r: RefCounted in people.residents.values():
		if not r.test:
			total += r.money
	return total


func _fed(day: int) -> float:
	var n := 0
	var fed := 0
	for r: RefCounted in people.residents.values():
		if r.test:
			continue
		n += 1
		if r.fed_day >= day - 1:
			fed += 1
	return float(fed) / n if n > 0 else 1.0


func _mood() -> float:
	var total := 0.0
	var n := 0
	for r: RefCounted in people.residents.values():
		if not r.test:
			total += people.satisfaction(r)
			n += 1
	return total / n if n > 0 else 0.0


func _report(day: int, final: bool) -> void:
	if OS.get_cmdline_user_args().has("gruendung") and people.eaters() >= 41:
		print("  gründung tag %d: %s" % [day, _why_no_founding()])
	var line := "%d;%d;%d;%.2f;%.2f;%.2f;%.2f;%.0f;%.2f;%.2f;%d;%d;%d;%d;%d;%d;%d;%.0f;%.2f;%s" % [
		state.year(), day, people.eaters(), state.money, state.town.cash, state.bank.deposit - state.bank.loan, _savings(),
		sample.mood / maxi(sample.n, 1), state.wage(), state.price_index(), counters.arrived, counters.left, counters.closed, counters.founded,
		state.stock("brett"), state.stock("verpflegung") + state.stock("brot"), state.sites.size(), (Time.get_ticks_msec() - started) / 1000.0, sample.sat / maxi(sample.n, 1),
		JSON.stringify(year_sum) + " fahrten=%d" % counters.trips + " betriebe=" + JSON.stringify(by_building)]
	print(line)
	var file := FileAccess.open(csv_path, FileAccess.READ_WRITE if FileAccess.file_exists(csv_path) else FileAccess.WRITE)
	file.seek_end()
	file.store_line(line)
	file.close()
	year_sum = {}
	by_building = {}
	sample = {"sat": 0.0, "mood": 0.0, "n": 0}
	for key: String in ["arrived", "left", "closed", "founded", "trips"]:
		counters[key] = 0


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	main.settings_path = "user://schnelllauf.cfg"
	main.save_folder = "user://saves_schnelllauf"
	root.add_child(main)
	for i in 20:
		await physics_frame
	main.process_mode = Node.PROCESS_MODE_DISABLED
	state = main.state
	people = main.population
	if free_growth:
		state.catalog.growth.gate_from = 1000000
	people.observer = Vector2.INF
	state.weather.restart(weather_seed)
	state.weather.still = not with_weather
	people.arrived.connect(func(_r: RefCounted) -> void: counters.arrived += 1)
	people.left.connect(func(_r: RefCounted) -> void: counters.left += 1)
	people.closed.connect(func(_r: RefCounted, b: String) -> void:
		counters.closed += 1
		by_building["zu " + b] = by_building.get("zu " + b, 0) + 1)
	people.founded.connect(func(_r: RefCounted, b: String) -> void:
		counters.founded += 1
		by_building["neu " + b] = by_building.get("neu " + b, 0) + 1)
	if not taxes_on:
		_no_taxes()
	print("jahr;tag;leute;kasse;stadtkasse;bank;erspartes;laune;lohn;preisstand;zugezogen;weggezogen;pleiten;gruendungen;bretter;essen;bauwerke;sekunden;satt;bilanz")
	started = Time.get_ticks_msec()
	var start := 7.0 * 60.0
	people.skip_to(start)
	for day in days:
		if day > 0 and people.eaters() == 0 and day > 30:
			print("STADT LEER an tag ", day)
			break
		for minute in 1440:
			var now := day * 1440.0 + minute
			if now <= start:
				continue
			if int(now / 1440.0) != state.day:
				state.new_day(day)
			for event: Dictionary in state.weather_log:
				hardship[event.kind] = int(hardship.get(event.kind, 0)) + maxi(int(event.count), int(event.get("fields", 0)))
			state.weather_log.clear()
			for event: Dictionary in state.fire_log:
				var what := "%s %s" % [event.kind, event.get("building", "")]
				fires[what] = int(fires.get(what, 0)) + 1
				if OS.get_cmdline_user_args().has("feuer"):
					print("  tag %d %02d uhr: %s" % [day, minute / 60, what])
			state.fire_log.clear()
			if minute == 21 * 60:
				sample.sat += _fed(day)
				sample.mood += _mood()
				sample.n += 1
			if minute == 7 * 60:
				var t0 := Time.get_ticks_msec()
				_daily(day)
				if OS.get_cmdline_user_args().has("zeiten") and Time.get_ticks_msec() - t0 > 200:
					print("  _daily tag %d: %d ms" % [day, Time.get_ticks_msec() - t0])
			var t1 := Time.get_ticks_msec()
			people.advance(now - people.total_minutes)
			if OS.get_cmdline_user_args().has("zeiten") and Time.get_ticks_msec() - t1 > 150:
				print("  advance tag %d minute %d: %d ms" % [day, minute, Time.get_ticks_msec() - t1])
		if day % 5 == 0 and OS.get_cmdline_user_args().has("fortschritt"):
			print("tag %d leute %d kasse %.1f bauwerke %d sek %.0f" % [day, people.eaters(), state.money, state.sites.size(), (Time.get_ticks_msec() - started) / 1000.0])
		if day % state.catalog.days_per_year == state.catalog.days_per_year - 1:
			_report(day, false)
	_report(days, true)
	print("folgen des wetters: ", hardship)
	print("feuer und verfall: ", fires)
	var conditions: Array = state.sites.values().filter(func(site: RefCounted) -> bool: return Upkeep.ages(site)).map(func(site: RefCounted) -> float: return site.condition)
	conditions.sort()
	if not conditions.is_empty():
		print("zustand: schlechtestes %.0f, mitte %.0f, gebäude %d" % [conditions[0], conditions[conditions.size() / 2], conditions.size()])
	quit()
