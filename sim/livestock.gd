extends RefCounted
## viehzucht auf der koppel (design 9.17): schafe und rinder je herde, wolle, futter, verluste, schlachten.
## die herde liegt am gebäude (`site.herd`): {"rind", "schaf", "wool", "fed", "pantry", "carry"}.

const Economy = preload("res://sim/economy.gd")
const Disease = preload("res://sim/disease.gd")

const SPRING := 0
const SUMMER := 1
const AUTUMN := 2
const WINTER := 3
## ein bauer legt sich ein halbes mal mehr heu hin, als der winter braucht
const HAY_RESERVE := 1.5
## so viel fleisch darf noch auf dem markt liegen, wenn ein bauer das nächste tier schlachtet
const MARKET_REST := 4.0

var species := {}
var winter_loss := {}
var hard_chance := 0.1
var sell_share := 0.85
var start := {}
## werte der seuchen, siehe disease.gd
var disease := {}
## belegte harte winter (jahr, in dem der winter beginnt)
var historic_hard: Array = []
## nur für tests: diese jahre haben einen harten winter, null = nach dem jahr gewürfelt
var hard_years: Variant = null
## ereignisse für die anzeige: {"site", "kind", "species", "count"}
var log: Array = []


func _init(data: Dictionary) -> void:
	species = data.get("species", {})
	winter_loss = data.get("winter_loss", {})
	hard_chance = float(data.get("hard_winter", 0.1))
	historic_hard = data.get("hard_winter_years", [])
	sell_share = float(data.get("sell_share", 0.85))
	start = data.get("start", {})
	disease = data.get("disease", {})


static func fresh() -> Dictionary:
	var herd := {"rind": 0, "schaf": 0, "wool": 0.0, "fed": 0.0, "pantry": 0.0, "carry": {"rind": 0.0, "schaf": 0.0, "born_rind": 0.0, "born_schaf": 0.0, "scab": 0.0}}
	herd.merge(Disease.FRESH)
	return herd


func _record(event: Dictionary) -> void:
	log.append(event)
	if log.size() > 60:
		log.pop_front()


func note(site: RefCounted, kind: String, id: String, amount: int) -> void:
	_record({"site": site.id, "kind": kind, "species": id, "count": amount})


func ids() -> Array:
	return species.keys()


func count(herd: Dictionary, id: String) -> int:
	return int(herd.get(id, 0))


## belegte weideplätze.
func load_of(herd: Dictionary) -> float:
	var total := 0.0
	for id: String in species:
		total += count(herd, id) * float(species[id].unit)
	return total


func capacity(state: RefCounted, site_id: int) -> float:
	return float(state.catalog.buildings[state.sites[site_id].building].get("pasture", 0))


## was ein tier beim händler kostet (folgt dem preisstand).
func price(state: RefCounted, id: String) -> float:
	return Economy.cents(float(species[id].price) * state.price_index())


func _herd(state: RefCounted, site_id: int) -> Dictionary:
	return state.sites[site_id].herd if state.sites.has(site_id) else {}


## kauft bis zu `amount` tiere, so viele wie platz und kasse hergeben. gibt zurück, wie viele es wurden.
func buy(state: RefCounted, site_id: int, id: String, amount: int) -> int:
	var herd := _herd(state, site_id)
	if herd.is_empty() or not species.has(id):
		return 0
	var unit := float(species[id].unit)
	var room := floori((capacity(state, site_id) - load_of(herd)) / unit + 0.0001)
	var cost := price(state, id)
	var affordable := floori(state.money / cost + 0.0001)
	var bought := clampi(amount, 0, maxi(mini(room, affordable), 0))
	if bought > 0:
		state.pay("vieh", -cost * bought)
		herd[id] = count(herd, id) + bought
		Disease.bought(state, state.sites[site_id], id, bought)
		state.changed.emit("herd", site_id)
	return bought


func sell(state: RefCounted, site_id: int, id: String, amount: int) -> int:
	var herd := _herd(state, site_id)
	if herd.is_empty() or not species.has(id):
		return 0
	var worth := Disease.sale_share(state, herd, id)
	var sold := clampi(amount, 0, count(herd, id)) if worth > 0.0 else 0
	if sold > 0:
		state.pay("vieh", Economy.cents(price(state, id) * sell_share * worth * sold))
		herd[id] = count(herd, id) - sold
		_clamp_wool(herd)
		state.changed.emit("herd", site_id)
	return sold


## ob der winter dieses jahres hart ist (10 %, nach dem jahr bestimmt, damit es sich nicht mit dem laden ändert).
func is_hard(year: int) -> bool:
	if hard_years != null:
		return (hard_years as Array).has(year)
	if historic_hard.has(float(year)) or historic_hard.has(year):
		return true
	var rng := RandomNumberGenerator.new()
	rng.seed = year * 7919 + 17
	return rng.randf() < hard_chance


func wool_cap(herd: Dictionary) -> float:
	return count(herd, "schaf") * float(species.get("schaf", {}).get("wool", 0.0))


func _clamp_wool(herd: Dictionary) -> void:
	herd.wool = minf(float(herd.wool), wool_cap(herd))


## heu auf dem hof: im lager für fertiges und im eingang.
func hay_on_hand(site: RefCounted) -> int:
	return site.output.count("heu") + site.input.count("heu")


func _take_hay(site: RefCounted, amount: int) -> int:
	var taken: int = site.output.remove("heu", amount)
	if taken < amount:
		taken += site.input.remove("heu", amount - taken)
	return taken


## was die herde je wintertag an heu braucht.
func daily_hay(state: RefCounted, herd: Dictionary) -> float:
	var total := 0.0
	for id: String in species:
		total += count(herd, id) * float(species[id].hay) / float(state.catalog.days_per_season)
	return total


func herd_sites(state: RefCounted) -> Array:
	return state.sites.values().filter(func(s: RefCounted) -> bool: return not s.herd.is_empty())


## jeden tag: wolle wächst nach, im winter wird gefüttert, mitte des frühlings kommen die jungen.
func new_day(state: RefCounted) -> void:
	var season: int = state.season()
	var in_season: int = state.day % state.catalog.days_per_year % state.catalog.days_per_season
	for site: RefCounted in herd_sites(state):
		var herd: Dictionary = site.herd
		herd.wool = minf(float(herd.wool) + wool_cap(herd) * Disease.wool_share(state, herd) / float(state.catalog.days_per_year), wool_cap(herd))
		if season == WINTER:
			_feed(state, site)
		elif season == SPRING and in_season == state.catalog.days_per_season / 2:
			_births(state, site)
	Disease.new_day(state)


func _feed(state: RefCounted, site: RefCounted) -> void:
	var herd: Dictionary = site.herd
	var need := daily_hay(state, herd)
	if need <= 0.0:
		return
	if float(herd.pantry) < need:
		herd.pantry = float(herd.pantry) + _take_hay(site, ceili(need - float(herd.pantry)))
	var eaten := minf(float(herd.pantry), need)
	herd.pantry = float(herd.pantry) - eaten
	herd.fed = float(herd.fed) + eaten / need


## tiere, die ein ereignis der herde nimmt.
func lose(state: RefCounted, site: RefCounted, id: String, lost: int, why: String) -> void:
	site.herd[id] = count(site.herd, id) - lost
	_clamp_wool(site.herd)
	_record({"site": site.id, "kind": why, "species": id, "count": lost})
	state.changed.emit("herd", site.id)


func _births(state: RefCounted, site: RefCounted) -> void:
	var herd: Dictionary = site.herd
	for id: String in species:
		var key := "born_" + id
		var total := count(herd, id) * float(species[id].births) * Disease.birth_share(state, herd, id) + float(herd.carry.get(key, 0.0))
		var whole := floori(total)
		herd.carry[key] = total - whole
		if whole > 0:
			herd[id] = count(herd, id) + whole
			_record({"site": site.id, "kind": "born", "species": id, "count": whole})
	state.changed.emit("herd", site.id)


## am ersten tag einer jahreszeit.
func on_season(state: RefCounted, season: int) -> void:
	for site: RefCounted in herd_sites(state):
		var herd: Dictionary = site.herd
		match season:
			WINTER:
				herd.fed = 0.0
			SPRING:
				_winter_losses(state, site)
			AUTUMN:
				_overgrazing(state, site)
		state.changed.emit("herd", site.id)


func _winter_losses(state: RefCounted, site: RefCounted) -> void:
	var herd: Dictionary = site.herd
	var year: int = state.catalog.start_year + (state.day - 1) / state.catalog.days_per_year
	var hard := is_hard(year)
	var fed := clampf(float(herd.fed) / float(state.catalog.days_per_season), 0.0, 1.0)
	var open: float = winter_loss.hard_open if hard else winter_loss.open
	var covered: float = winter_loss.hard_hay if hard else winter_loss.hay
	var rate: float = lerpf(open, covered, fed)
	for id: String in species:
		var total := count(herd, id) * rate + float(herd.carry.get(id, 0.0))
		var lost := mini(floori(total), count(herd, id))
		herd.carry[id] = total - floori(total)
		if lost > 0:
			herd[id] = count(herd, id) - lost
			_record({"site": site.id, "kind": "hard_winter" if hard else "winter", "species": id, "count": lost})
	herd.fed = 0.0
	_clamp_wool(herd)


## mehr tiere als weide: die überzähligen verhungern anteilig.
func _overgrazing(state: RefCounted, site: RefCounted) -> void:
	var herd: Dictionary = site.herd
	var cap := capacity(state, site.id)
	var total := load_of(herd)
	if total <= cap or total <= 0.0:
		return
	var factor := cap / total
	for id: String in species:
		var left := floori(count(herd, id) * factor + 0.0001)
		var lost := count(herd, id) - left
		herd[id] = left
		if lost > 0:
			_record({"site": site.id, "kind": "starved", "species": id, "count": lost})
	_clamp_wool(herd)


# --- aufträge am betrieb ---

## so viele tiere bleiben im stall: dein koppel hält mindestens den zuchtbestand, ein bauer hält seine ganze startherde und verkauft nur den zuwachs.
func _keep(state: RefCounted, site_id: int, id: String) -> int:
	if state.is_private(site_id):
		return maxi(int(species[id].keep), int(start.get(id, 0)))
	return int(species[id].keep)


## ein bauer schlachtet nach und nach: erst wenn das letzte fleisch verkauft ist und der preis sich erholt hat.
func _waits_for_market(state: RefCounted, site_id: int) -> bool:
	if not state.is_private(site_id):
		return false
	# vor dem herbst muss die weide reichen, sonst verhungern tiere: dann lieber billig verkaufen
	if state.season() == SUMMER and load_of(_herd(state, site_id)) > capacity(state, site_id):
		return false
	return state.sites[site_id].output.count("frischfleisch") > 0 or float(state.market.get("frischfleisch", 0.0)) > MARKET_REST


## was die startherde eines bauern beim händler kostet.
func start_cost(state: RefCounted) -> float:
	var total := 0.0
	for id: String in start:
		total += int(start[id]) * price(state, id)
	total += state.dog_price()
	return Economy.cents(total)


## was die startherde im jahr einbringt: wolle und der zuwachs als fleisch und haut, zu dem preis, den man dafür bekommt.
func year_sales(state: RefCounted) -> float:
	var total := 0.0
	for id: String in start:
		var data: Dictionary = species[id]
		var n: int = int(start[id])
		total += n * float(data.get("wool", 0.0)) * state.sell_price("wolle")
		total += n * float(data.births) * (int(data.meat) * state.sell_price("frischfleisch") + int(data.hide) * state.sell_price("haut"))
	return Economy.cents(total)


## ein durchschnittlicher werktag eines bauern, der von seiner herde lebt.
func day_profit(state: RefCounted) -> float:
	return year_sales(state) / float(state.catalog.days_per_year)


## tiere, die der herde genommen werden (gerissen). gibt zurück, wie viele es wirklich waren.
func take(herd: Dictionary, id: String, amount: int) -> int:
	var taken := mini(amount, count(herd, id))
	herd[id] = count(herd, id) - taken
	_clamp_wool(herd)
	return taken


## die startherde auf die weide stellen (ein bauer gründet seinen hof).
func stock_start(state: RefCounted, site_id: int) -> void:
	var herd := _herd(state, site_id)
	if herd.is_empty():
		return
	for id: String in start:
		herd[id] = int(start[id])
	Disease.bought(state, state.sites[site_id], "schaf", count(herd, "schaf"))
	herd.dog = true
	herd.wool = wool_cap(herd) / 2.0
	state.changed.emit("herd", site_id)


## warum ein auftrag an der koppel gerade nicht geht.
func blocked(state: RefCounted, site_id: int, job: String) -> bool:
	var herd := _herd(state, site_id)
	if herd.is_empty():
		return false
	if job in Disease.JOBS:
		# ein bauer pflegt sein vieh nebenbei (disease.gd), sonst badet er aus langeweile gesunde schafe
		return state.is_private(site_id) or Disease.blocked(state, herd, job)
	match job:
		"scheren":
			return float(herd.wool) < 1.0
		"rind_schlachten":
			return count(herd, "rind") <= _keep(state, site_id, "rind") or _waits_for_market(state, site_id)
		"schaf_schlachten":
			return count(herd, "schaf") <= _keep(state, site_id, "schaf") or _waits_for_market(state, site_id)
		"heu_machen":
			var season: int = state.season()
			if season != SUMMER and season != AUTUMN:
				return true
			# ein bauer macht nicht mehr heu, als er über den winter braucht
			if state.is_private(site_id):
				var need := daily_hay(state, herd) * float(state.catalog.days_per_season)
				return hay_on_hand(state.sites[site_id]) >= ceili(need * HAY_RESERVE)
			return false
	return false


## was der auftrag der herde nimmt, wenn er fertig ist.
func apply(state: RefCounted, site_id: int, job: String) -> void:
	var herd := _herd(state, site_id)
	if herd.is_empty():
		return
	if job in Disease.JOBS:
		Disease.apply(state, state.sites[site_id], job)
	match job:
		"scheren":
			herd.wool = maxf(float(herd.wool) - 1.0, 0.0)
		"rind_schlachten":
			herd.rind = count(herd, "rind") - 1
		"schaf_schlachten":
			herd.schaf = count(herd, "schaf") - 1
			_clamp_wool(herd)
	state.changed.emit("herd", site_id)


## ohne dass es eine herde gibt, zählt der betrieb wie jeder andere.
func to_dict(site: RefCounted) -> Dictionary:
	return site.herd.duplicate(true)


static func from_saved(data: Dictionary) -> Dictionary:
	var herd := fresh()
	herd.rind = int(data.get("rind", 0))
	herd.schaf = int(data.get("schaf", 0))
	herd.wool = float(data.get("wool", 0.0))
	herd.dog = bool(data.get("dog", false))
	herd.fed = float(data.get("fed", 0.0))
	herd.pantry = float(data.get("pantry", 0.0))
	for key: String in herd.carry:
		herd.carry[key] = float(data.get("carry", {}).get(key, 0.0))
	herd.merge(Disease.from_saved(data), true)
	return herd
