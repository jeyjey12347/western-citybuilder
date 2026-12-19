extends RefCounted
## stadtkasse und steuern (design 9.5). die kasse gehört der stadt, nicht dir.
## die sätze gelten für ein jahr und werden zu einem viertel je jahreszeit eingezogen:
## "grund" = vermögensteuer in % (general property tax: häuser, betriebskassen, erspartes),
## "gewerbe" = lizenz in $ je betrieb, "kopf" = straßen-kopfsteuer in $ je bewohner.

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
	# ein punkt ist bei der vermögensteuer ein prozentpunkt, sonst eine stufe
	var points := rise if kind == "grund" else rise / unit
	var cost := roundi(float(state.catalog.town.opinion_per_point) * points)
	for r: RefCounted in people.residents.values():
		if not r.test:
			r.opinion = maxi(r.opinion - cost, -100)


## wie viel über den damaligen sätzen liegt, 0 (so wie damals) bis 1 (alles am anschlag).
static func pressure(state: RefCounted) -> float:
	var total := 0.0
	for kind: String in KINDS:
		var normal := float(state.catalog.town.default[kind])
		total += maxf(rate(state, kind) - normal, 0.0) / (maximum(state, kind) - normal)
	return total / float(KINDS.size())


## wie oft im jahr eingezogen wird.
static func seasons(state: RefCounted) -> float:
	return float(state.catalog.days_per_year) / float(state.catalog.days_per_season)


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
	var share := 1.0 / seasons(state)
	var property := rate(state, "grund") / 100.0 * share
	var license := rate(state, "gewerbe") * share
	for site: RefCounted in state.sites.values():
		if not state.is_private(site.id):
			continue
		var business: Dictionary = site.business
		# vermögensteuer auf alles: haus und betriebskasse
		var worth: float = float(business.cash) + (value(state, site) if site.complete() else 0.0)
		got.grund += _take_from_business(business, worth * property)
		got.gewerbe += _take_from_business(business, license)
		business.season_sales = 0.0
	var head := rate(state, "kopf") * share
	for r: RefCounted in people.residents.values():
		if r.test or r.money <= 0.0:
			continue
		# vermögensteuer auf das ersparte, danach die kopfsteuer
		var wealth := minf(Economy.cents(r.money * property), r.money)
		r.money = Economy.cents(r.money - wealth)
		got.grund += wealth
		var due := minf(Economy.cents(head), r.money)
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
