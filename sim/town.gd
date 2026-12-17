extends RefCounted
## stadtkasse und steuern (design 9.5). die kasse gehört der stadt, nicht dir.

const Economy = preload("res://sim/economy.gd")

const KINDS := ["grund", "gewerbe", "kopf"]


static func rate(state: RefCounted, kind: String) -> float:
	return float(state.town.rates[kind])


static func maximum(state: RefCounted, kind: String) -> float:
	return float(state.catalog.town.max[kind])


static func step(state: RefCounted, kind: String) -> float:
	return float(state.catalog.town.step[kind])


## setzt einen satz auf die nächste stufe. wer erhöht, kostet jeden bewohner meinung.
static func set_rate(state: RefCounted, people: RefCounted, kind: String, value: float) -> void:
	var unit := step(state, kind)
	var wanted := clampf(snappedf(value, unit), 0.0, maximum(state, kind))
	wanted = roundf(wanted * 100.0) / 100.0
	var rise := wanted - rate(state, kind)
	state.town.rates[kind] = wanted
	if rise <= 0.0 or people == null:
		return
	# ein punkt ist ein prozentpunkt, bei der kopfsteuer eine stufe (0,10 $)
	var points := rise / unit if kind == "kopf" else rise
	var cost := roundi(float(state.catalog.town.opinion_per_point) * points)
	for r: RefCounted in people.residents.values():
		if not r.test:
			r.opinion = maxi(r.opinion - cost, -100)


## wie hoch die steuern insgesamt drücken, 0 bis 1.
static func pressure(state: RefCounted) -> float:
	var total := 0.0
	for kind: String in KINDS:
		total += rate(state, kind) / maximum(state, kind)
	return total / float(KINDS.size())


## was ein haus wert ist: sein material zu den preisen von heute.
static func value(state: RefCounted, site: RefCounted) -> float:
	var total := 0.0
	var needed: Dictionary = state.catalog.materials(site.building)
	for good: String in needed:
		total += Economy.base(state, good) * needed[good]
	return Economy.cents(total)


## zieht die steuern der jahreszeit ein. gibt zurück, was je art hereinkam.
static func collect(state: RefCounted, people: RefCounted) -> Dictionary:
	var got := {"grund": 0.0, "gewerbe": 0.0, "kopf": 0.0}
	for site: RefCounted in state.sites.values():
		if not state.is_private(site.id):
			continue
		var business: Dictionary = site.business
		if site.complete():
			got.grund += _take_from_business(business, value(state, site) * rate(state, "grund") / 100.0)
		got.gewerbe += _take_from_business(business, float(business.get("season_sales", 0.0)) * rate(state, "gewerbe") / 100.0)
		business.season_sales = 0.0
	var head := rate(state, "kopf")
	if head > 0.0:
		for r: RefCounted in people.residents.values():
			if r.test or r.money <= 0.0:
				continue
			var due := minf(head, r.money)
			r.money = Economy.cents(r.money - due)
			got.kopf += due
	var sum := 0.0
	for kind: String in KINDS:
		got[kind] = Economy.cents(got[kind])
		sum += got[kind]
	state.town.cash = Economy.cents(state.town.cash + sum)
	state.town.last = got.duplicate()
	return got


static func _take_from_business(business: Dictionary, due: float) -> float:
	var paid := minf(Economy.cents(due), business.cash)
	business.cash = Economy.cents(business.cash - paid)
	return paid


## kann dieser lohn bezahlt werden, aus der stadtkasse oder aus deiner?
static func can_pay_wage(state: RefCounted, wage: float) -> bool:
	return from_treasury(state, wage) or state.money >= wage


## zahlt die stadtkasse diesen lohn? (schalter an und genug darin)
static func from_treasury(state: RefCounted, wage: float) -> bool:
	return state.town.wages and state.town.cash + 0.0001 >= wage and wage > 0.0
