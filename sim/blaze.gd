extends RefCounted
## feuer (design 9.26): ausbruch, wachsen, überspringen, löschen. gerechnet je spielminute, nur solange es brennt.

const Upkeep = preload("res://sim/upkeep.gd")
const Hardship = preload("res://sim/hardship.gd")

const HOUSE := 0.0002
const HEARTH := 0.0008
## betriebe mit offenem feuer oder viel betrieb am abend
const HOT := ["schmiede", "baeckerei", "saloon"]
const HEATED := 2.0
const DRY := 3.0
const DRY_DAYS := 4
const DRY_WARMTH := 18.0
const STONE_SAFE := 0.7
const START := 0.15
const OUT := 0.02
const GROWS := 0.035
## ab dieser stärke fällt der brand auf, nachts später
const NOTICED := 0.25
const NOTICED_NIGHT := 0.4
const DAMAGE := 1.1
const RAIN := 0.012
const SNOW := 0.003
const JUMP_PER_HOUR := 0.15
const JUMP_DISTANCE := 8.0
const HELPER := 0.0025
## mehr hände haben um ein haus keinen platz
const MOST_HELPERS := 20
const BUCKET := 0.12
## bis hier hilft ein helfer noch, darüber laufen die eimer leer
const WATER_FAR := 60.0
const REACH := 6.0
const HURT_SHARE := 0.3
const HURT_DAYS := 10


## gebäude mit dach können brennen, zäune und steinbrüche nicht.
static func burnable(state: RefCounted, site: RefCounted) -> bool:
	return site.complete() and state.catalog.buildings[site.building].get("roof", false)


## wahrscheinlichkeit für heute.
static func risk(state: RefCounted, site: RefCounted) -> float:
	if not burnable(state, site) or site.burning > 0.0:
		return 0.0
	var mean: float = state.weather.yesterday.mean
	var chance := HEARTH if site.building in HOT else HOUSE
	if mean < Hardship.HEAT_BELOW:
		chance *= HEATED
	elif state.dry_days >= DRY_DAYS and mean > DRY_WARMTH:
		chance *= DRY
	return chance * (1.0 - STONE_SAFE * Upkeep.stone_share(site))


## zu jeder vollen stunde: bricht irgendwo feuer aus?
static func hour(state: RefCounted) -> void:
	for id: int in state.sites.keys():
		if state.fire_rng.randf() < risk(state, state.sites[id]) / 24.0:
			ignite(state, id)


static func ignite(state: RefCounted, site_id: int, jumped: bool = false) -> void:
	var site: RefCounted = state.sites[site_id]
	if site.burning > 0.0:
		return
	site.burning = START
	if jumped:
		state.fire_log.append({"kind": "jumped", "building": site.building, "near": state.is_near(site.position)})
	state.changed.emit("fire", site_id)


## 1 = wasser direkt daneben, fast 0 = zu weit für eine eimerkette.
static func water_share(state: RefCounted, site: RefCounted) -> float:
	var gap: float = state.creek_gap.call(site.position.x, site.position.y)
	for other: RefCounted in state.sites.values():
		if other.complete() and state.catalog.buildings[other.building].get("water", false):
			gap = minf(gap, other.position.distance_to(site.position))
	return clampf(1.2 - gap / WATER_FAR, 0.04, 1.0)


## eine minute für alles, was brennt.
static func step(state: RefCounted, people: RefCounted) -> void:
	for site: RefCounted in state.burning():
		var stone := Upkeep.stone_share(site)
		var wind := float(state.weather.look().wind)
		_notice(state, site)
		var fuel := (1.0 - 0.6 * stone) * (1.0 + 0.6 * wind)
		var change: float = GROWS * fuel * site.burning
		change -= float(state.weather.look().rain) * RAIN + (SNOW if state.weather.snow > 5.0 else 0.0)
		change -= _helpers(people, site) * HELPER * water_share(state, site)
		site.burning = clampf(site.burning + change, 0.0, 1.0)
		if site.burning < OUT:
			put_out(state, site)
			continue
		Upkeep.wear(state, site, DAMAGE * site.burning * (1.0 - 0.6 * stone))
		if site.condition <= 0.0:
			_burn_down(state, people, site)
			continue
		_jump(state, site, wind)
	if state.burning().filter(func(s: RefCounted) -> bool: return state.is_near(s.position)).is_empty():
		state.fire_alarm = false


static func _notice(state: RefCounted, site: RefCounted) -> void:
	if state.fire_alarm or not state.is_near(site.position):
		return
	var hour := fmod(state.weather.minutes, 1440.0) / 60.0
	if site.burning >= (NOTICED if hour >= 6.0 and hour < 22.0 else NOTICED_NIGHT):
		state.fire_alarm = true
		state.fire_log.append({"kind": "start", "building": site.building, "near": true})


static func _helpers(people: RefCounted, site: RefCounted) -> int:
	if people == null:
		return 0
	var total := 0
	var reach := _half(people.state, site) + REACH
	for r: RefCounted in people.residents.values():
		if r.activity == "loeschen" and r.position.distance_to(site.position) <= reach:
			total += 1
	return mini(total, MOST_HELPERS)


static func _half(state: RefCounted, site: RefCounted) -> float:
	var size: Array = state.catalog.buildings[site.building].size
	return maxf(size[0], size[1]) / 2.0


static func _jump(state: RefCounted, site: RefCounted, wind: float) -> void:
	var chance: float = JUMP_PER_HOUR / 60.0 * site.burning * (1.0 + wind) * (0.3 if float(state.weather.look().rain) > 0.0 else 1.0)
	for id: int in state.sites.keys():
		var other: RefCounted = state.sites[id]
		if other == site or other.burning > 0.0 or not burnable(state, other):
			continue
		var gap: float = other.position.distance_to(site.position) - _half(state, other) - _half(state, site)
		if gap <= JUMP_DISTANCE and state.fire_rng.randf() < chance * (1.0 - STONE_SAFE * Upkeep.stone_share(other)):
			ignite(state, id, true)


static func put_out(state: RefCounted, site: RefCounted) -> void:
	site.burning = 0.0
	state.fire_log.append({"kind": "out", "building": site.building, "near": state.is_near(site.position)})
	state.changed.emit("fire", site.id)
	state.changed.emit("site", site.id)


static func _burn_down(state: RefCounted, people: RefCounted, site: RefCounted) -> void:
	state.fire_log.append({"kind": "lost", "building": site.building, "near": state.is_near(site.position)})
	if people != null:
		for r: RefCounted in people.residents.values():
			# wer drin geschlafen hat, kommt nicht immer heil heraus
			if r.home == site.id and state.fire_rng.randf() < HURT_SHARE:
				r.hurt_until = maxi(r.hurt_until, state.day + HURT_DAYS)
				state.fire_log.append({"kind": "hurt", "name": r.first, "near": true})
		people.lose_business(site.id)
	site.burning = 0.0
	state.remove_site(site.id)
	state.changed.emit("fire", site.id)


## wer mitgelöscht hat, dem dankt das dorf.
static func thank(state: RefCounted, people: RefCounted) -> void:
	var thanks := clampi(state.buckets_thrown * 2, 0, 20)
	state.buckets_thrown = 0
	if people == null:
		return
	for r: RefCounted in people.residents.values():
		if not r.test:
			r.opinion = mini(r.opinion + thanks, 100)
