extends RefCounted
## viehseuchen (design 9.27): räude bei schafen, rauschbrand bei rindern. werte in data/livestock.json.
## zustand in `site.herd`: scab (anteil befallener schafe 0–1), seen (die räude ist aufgefallen), bath (schafe,
## die im laufenden bad schon dran waren), dips/dip_day (fertige bäder), safe (geschützt bis tag), dead/dead_day
## (kadaver auf der weide), soil (weide verseucht bis tag), shots (geimpft bis tag).

const FRESH := {"scab": 0.0, "seen": false, "bath": 0, "dips": 0, "dip_day": 0, "safe": 0, "dead": 0, "dead_day": 0, "soil": 0, "shots": 0}
const JOBS := ["baden", "kadaver", "impfen"]
const SPRING := 0
const SUMMER := 1
const AUTUMN := 2
const WINTER := 3


static func from_saved(data: Dictionary) -> Dictionary:
	var result := {}
	for key: String in FRESH:
		match typeof(FRESH[key]):
			TYPE_FLOAT:
				result[key] = float(data.get(key, 0.0))
			TYPE_BOOL:
				result[key] = bool(data.get(key, false))
			_:
				result[key] = int(data.get(key, 0))
	return result


static func _data(state: RefCounted) -> Dictionary:
	return state.livestock.disease


static func visible(herd: Dictionary) -> bool:
	return herd.seen and herd.scab > 0.0


static func new_day(state: RefCounted) -> void:
	contact(state)
	for site: RefCounted in state.livestock.herd_sites(state):
		_scab_day(state, site)
		herd_day(state, site)
		if state.disease_rng.randf() < _day_risk(state, site.herd):
			outbreak(state, site)
		if state.is_private(site.id):
			_farmer(state, site)


# --- räude ---

## ein schaf der herde hat die milben.
static func infect(herd: Dictionary) -> void:
	if int(herd.schaf) > 0:
		herd.scab = maxf(herd.scab, 1.0 / int(herd.schaf))


static func bought(state: RefCounted, site: RefCounted, species: String, amount: int) -> void:
	if species != "schaf" or not state.disease_on:
		return
	var clean: float = pow(1.0 - float(_data(state).scab_per_sheep) * _law(state), amount)
	if state.disease_rng.randf() > clean:
		infect(site.herd)


## seit es kontrollen gibt, kommt weniger räude ins tal.
static func _law(state: RefCounted) -> float:
	return float(_data(state).law_share) if state.year() >= int(_data(state).law_year) else 1.0


## durchziehende herden und die nachbarkoppel.
static func contact(state: RefCounted) -> void:
	if not state.disease_on:
		return
	var data := _data(state)
	var trail: float = float(data.trail_early if state.year() < int(data.trail_year) else data.trail_chance) * _law(state)
	var herds: Array = state.livestock.herd_sites(state).filter(func(s: RefCounted) -> bool: return int(s.herd.schaf) > 0)
	var sources: Array = herds.filter(func(s: RefCounted) -> bool: return s.herd.scab > 0.0)
	for site: RefCounted in herds:
		if site.herd.scab > 0.0 or state.day < int(site.herd.safe):
			continue
		var clean := 1.0
		if state.season() in [SPRING, SUMMER]:
			clean -= trail / (2.0 * state.catalog.days_per_season)
		for other: RefCounted in sources:
			if other.position.distance_to(site.position) <= float(data.near):
				clean *= 1.0 - float(data.near_chance) * other.herd.scab
		if state.disease_rng.randf() > clean:
			infect(site.herd)


static func _scab_day(state: RefCounted, site: RefCounted) -> void:
	var herd: Dictionary = site.herd
	var data := _data(state)
	if int(herd.dips) > 0 and state.day > int(herd.dip_day) + int(data.dip_last):
		herd.dips = 0
		herd.bath = 0
	if int(herd.schaf) == 0:
		herd.scab = 0.0
		herd.seen = false
	if herd.scab <= 0.0:
		return
	herd.scab = minf(herd.scab + float(data.scab_growth) * herd.scab * (1.0 - herd.scab), 1.0)
	if herd.scab >= float(data.scab_seen) and not herd.seen:
		herd.seen = true
		state.livestock.note(site, "scab", "schaf", ceili(herd.scab * int(herd.schaf)))
		state.changed.emit("herd", site.id)
	herd.wool = float(herd.wool) * (1.0 - float(data.wool_falls) * herd.scab)
	var rate: float = float(data.scab_deaths) * herd.scab * (2.0 if state.season() == WINTER else 1.0)
	var total: float = int(herd.schaf) * rate + float(herd.carry.get("scab", 0.0))
	herd.carry["scab"] = total - floorf(total)
	if total >= 1.0:
		state.livestock.lose(state, site, "schaf", mini(floori(total), int(herd.schaf)), "scab_dead")


## so viel wolle wächst einem befallenen bestand noch.
static func wool_share(state: RefCounted, herd: Dictionary) -> float:
	return 1.0 - float(_data(state).wool_loss) * float(herd.scab)


static func birth_share(state: RefCounted, herd: Dictionary, species: String) -> float:
	return 1.0 - float(_data(state).birth_loss) * float(herd.scab) if species == "schaf" else 1.0


## was kranke tiere beim verkauf noch bringen; 0 = gesperrt.
static func sale_share(state: RefCounted, herd: Dictionary, species: String) -> float:
	if species != "schaf" or not visible(herd):
		return 1.0
	return 0.0 if state.year() >= int(_data(state).law_year) else 0.5


static func packs(state: RefCounted, herd: Dictionary) -> int:
	return ceili(int(herd.schaf) / float(_data(state).batch))


## ein paket reicht für einen schub schafe; sind alle durch, ist ein bad fertig.
static func _bathe(state: RefCounted, site: RefCounted) -> void:
	var herd: Dictionary = site.herd
	var data := _data(state)
	herd.bath = int(herd.bath) + int(data.batch)
	if int(herd.bath) < int(herd.schaf):
		return
	herd.bath = 0
	if int(herd.dips) == 0:
		herd.scab = float(herd.scab) * float(data.dip_left)
		herd.dips = 1
		herd.dip_day = state.day
		return
	if visible(herd):
		state.livestock.note(site, "scab_cured", "schaf", int(herd.schaf))
	herd.scab = 0.0
	herd.seen = false
	herd.dips = 0
	herd.safe = state.day + int(data.dip_safe)


# --- rauschbrand ---

## wahrscheinlichkeit für einen ausbruch in diesem jahr.
static func blackleg_risk(state: RefCounted, herd: Dictionary, year: int) -> float:
	if int(herd.rind) == 0 or state.day < int(herd.shots):
		return 0.0
	var data := _data(state)
	var bad: Array = data.blackleg_years
	var risk := float(data.blackleg_bad if year >= int(bad[0]) and year <= int(bad[1]) else data.blackleg)
	return minf(risk * (float(data.soil_factor) if state.day < int(herd.soil) else 1.0), 1.0)


static func _day_risk(state: RefCounted, herd: Dictionary) -> float:
	if not state.disease_on or not state.season() in [SPRING, AUTUMN] or int(herd.dead) > 0:
		return 0.0
	return blackleg_risk(state, herd, state.year()) / (2.0 * state.catalog.days_per_season)


static func outbreak(state: RefCounted, site: RefCounted) -> void:
	var data := _data(state)
	var young: float = int(site.herd.rind) * float(data.young_share)
	_die(state, site, maxi(roundi(young * state.disease_rng.randf_range(float(data.young_dead[0]), float(data.young_dead[1]))), 1))


static func _die(state: RefCounted, site: RefCounted, amount: int) -> void:
	var lost := mini(amount, int(site.herd.rind))
	if lost <= 0:
		return
	if int(site.herd.dead) == 0:
		site.herd.dead_day = state.day
	site.herd.dead = int(site.herd.dead) + lost
	state.livestock.lose(state, site, "rind", lost, "blackleg")


## liegt ein kadaver auf der weide, steckt er andere an, und der boden bleibt lange verseucht.
static func herd_day(state: RefCounted, site: RefCounted) -> void:
	var herd: Dictionary = site.herd
	if int(herd.dead) == 0:
		return
	var data := _data(state)
	# wer spätestens am nächsten tag verbrennt, rettet den boden
	if state.day > int(herd.dead_day) + 1:
		herd.soil = state.day + int(data.soil_days)
	if state.day >= int(herd.shots) and state.disease_rng.randf() < float(data.carcass_chance):
		_die(state, site, 1)
	if state.day - int(herd.dead_day) >= int(data.carcass_days):
		herd.dead = 0
		state.changed.emit("herd", site.id)


# --- arbeiten an der koppel ---

## gehört der knopf ins fenster?
static func offered(state: RefCounted, site_id: int, job: String) -> bool:
	var herd: Dictionary = state.sites[site_id].herd
	match job:
		"baden":
			return int(herd.schaf) > 0
		"kadaver":
			return int(herd.dead) > 0
		"impfen":
			return state.year() >= int(_data(state).vaccine_year)
	return true


static func blocked(state: RefCounted, herd: Dictionary, job: String) -> bool:
	match job:
		"baden":
			return int(herd.schaf) == 0 or state.day < int(herd.safe) or (int(herd.dips) > 0 and state.day < int(herd.dip_day) + int(_data(state).dip_first))
		"kadaver":
			return int(herd.dead) == 0
		"impfen":
			return int(herd.rind) == 0 or state.year() < int(_data(state).vaccine_year) or state.day < int(herd.shots)
	return false


static func apply(state: RefCounted, site: RefCounted, job: String) -> void:
	match job:
		"baden":
			_bathe(state, site)
		"kadaver":
			site.herd.dead = 0
		"impfen":
			site.herd.shots = state.day + state.catalog.days_per_year


## ein bauer kümmert sich selbst: verbrennen, impfen, baden. bezahlt wird aus seiner kasse.
static func _farmer(state: RefCounted, site: RefCounted) -> void:
	var herd: Dictionary = site.herd
	if not blocked(state, herd, "kadaver") and _pays(state, site, state.price("stamm")):
		apply(state, site, "kadaver")
	if not blocked(state, herd, "impfen"):
		apply(state, site, "impfen")
	if (visible(herd) or int(herd.dips) > 0) and not blocked(state, herd, "baden") and _pays(state, site, packs(state, herd) * state.buy_price("raeudebad")):
		for i in packs(state, herd):
			apply(state, site, "baden")
	state.changed.emit("herd", site.id)


static func _pays(state: RefCounted, site: RefCounted, cost: float) -> bool:
	if site.business.cash < cost:
		return false
	site.business.cash = maxf(roundf((site.business.cash - cost) * 100.0) / 100.0, 0.0)
	return true
