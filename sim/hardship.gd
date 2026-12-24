extends RefCounted
## was das wetter dem dorf antut (design 9.24): dürre, hagel, hochwasser, schneesturm im vieh, heizen, eingeschneite wege.
## wird einmal am tag gerechnet, mit dem tagebuch des wetters (`Weather.yesterday`).

const Farming = preload("res://sim/farming.gd")

## feuchte eines felds: je regenstunde dazu, je tag weg, je grad über 10 mehr
const RAIN_FILLS := 0.1
const DRIES := 0.045
const DRIES_PER_DEGREE := 0.006
## heizen: ab hier abwärts, ein haus braucht bei −3,8 °c (mittlerer wintertag) einen halben stamm
const HEAT_BELOW := 5.0
const WOOD_PER_DEGREE := 0.5 / 8.8
const MAX_WOOD := 1.6
const TENT := 1.4
## so viele kalte tage hintereinander machen krank, und so lange
const COLD_DAYS := 3
const ILL_DAYS := 2
## wer ohne haus am lagerfeuer schläft, friert erst ab dieser kälte
const CAMP_COLD := -8.0
const STORM_HOURS := 6
const STORM_LOSS := {"schaf": 0.05, "rind": 0.015}
const PEN_SHARE := 0.2
## wer bei der herde ist (hirte, eigener hof), treibt sie in den windschatten
const HERDER_SHARE := 0.4
const SNOW_SLOW := 15.0
const SNOWED_IN := 50.0


static func new_day(state: RefCounted) -> void:
	var before: Dictionary = state.weather.yesterday
	_fields(state, before)
	if float(before.flood) > 0.0:
		_flood(state, float(before.flood))
	if int(before.storm) >= STORM_HOURS:
		_storm(state)


# --- felder ---

static func _fields(state: RefCounted, before: Dictionary) -> void:
	if state.season() > Farming.SUMMER:
		return
	var parched := 0
	var hit := 0
	for site: RefCounted in state.sites.values():
		if site.field.is_empty() or site.field.stage != "gesaet":
			continue
		var field: Dictionary = site.field
		var water := float(field.get("water", Farming.FRESH_WATER))
		water += int(before.rain) * RAIN_FILLS - DRIES - maxf(float(before.mean) - 10.0, 0.0) * DRIES_PER_DEGREE
		field.water = clampf(water, 0.0, 1.0)
		if field.water < Farming.THIRSTY:
			field.dry = int(field.get("dry", 0)) + 1
			if field.dry == 1 and not state.is_private(site.id):
				parched += 1
		if before.hail and not field.get("hail", false):
			field.hail = true
			hit += int(not state.is_private(site.id))
		state.changed.emit("site", site.id)
	if parched > 0:
		state.weather_log.append({"kind": "drought", "count": parched})
	if hit > 0:
		state.weather_log.append({"kind": "hail", "count": hit})


# --- bach ---

## so weit vom bachbett steht das wasser (m).
static func flood_reach(flood: float) -> float:
	return 4.5 + 7.5 * flood


static func _flood(state: RefCounted, flood: float) -> void:
	var reach := flood_reach(flood)
	var washed := 0
	for id: int in state.items.keys():
		var item: Dictionary = state.items[id]
		if state.creek_gap.call(item.x, item.z) < reach:
			washed += int(item.count)
			state.take_item(id, int(item.count))
	var fields := 0
	for site: RefCounted in state.sites.values():
		if site.field.is_empty() or not site.field.stage in ["gepfluegt", "gesaet"]:
			continue
		var half: float = float(state.catalog.buildings[site.building].size[0]) / 2.0
		if state.creek_gap.call(site.position.x, site.position.y) - half < reach:
			Farming.reset(site)
			state.progress.erase("field:%d" % site.id)
			state.changed.emit("site", site.id)
			fields += int(not state.is_private(site.id))
	if washed > 0 or fields > 0:
		state.weather_log.append({"kind": "flood", "count": washed, "fields": fields})


# --- vieh ---

static func _storm(state: RefCounted) -> void:
	for site: RefCounted in state.livestock.herd_sites(state):
		var herd: Dictionary = site.herd
		var guards: Array = state.predators.guards(state, site)
		var share := PEN_SHARE if "pferch" in guards else HERDER_SHARE if "hirte" in guards else 1.0
		for id: String in STORM_LOSS:
			var total: float = state.livestock.count(herd, id) * float(STORM_LOSS[id]) * share + float(herd.carry.get("storm_" + id, 0.0))
			var lost := mini(floori(total + 0.0001), state.livestock.count(herd, id))
			herd.carry["storm_" + id] = total - floori(total + 0.0001)
			if lost > 0:
				state.livestock.lose(state, site, id, lost, "blizzard")


# --- heizen ---

## stämme für einen tag mit dieser mitteltemperatur.
static func wood_need(state: RefCounted, building: String, mean: float) -> float:
	var need := clampf((HEAT_BELOW - mean) * WOOD_PER_DEGREE, 0.0, MAX_WOOD)
	return need if int(state.catalog.buildings[building].get("beds", 0)) >= 4 else need * TENT


## haus -> die leute darin.
static func _households(people: RefCounted) -> Dictionary:
	var result := {}
	for r: RefCounted in people.residents.values():
		if r.test or r.away >= 0:
			continue
		if not result.has(r.home):
			result[r.home] = []
		result[r.home].append(r)
	return result


static func _need_of(state: RefCounted, home: int, who: Array, mean: float, day: int) -> float:
	var need := wood_need(state, state.sites[home].building, mean)
	# wer heizkohle gekauft hat, kommt drei tage mit der hälfte aus
	return need * 0.5 if who.any(func(r: RefCounted) -> bool: return day - int(r.bought.get("kohle", -100)) < 3) else need


## was alle bewohnten häuser heute brauchen (für die übersicht).
static func wood_today(state: RefCounted, people: RefCounted) -> float:
	var total := 0.0
	var homes := _households(people)
	for home: int in homes:
		if state.sites.has(home):
			total += _need_of(state, home, homes[home], state.weather.yesterday.mean, state.day)
	return total


## jeden morgen: jedes bewohnte haus verheizt holz aus den vorräten; ohne holz wird es kalt.
static func heat(state: RefCounted, people: RefCounted, day: int) -> void:
	var mean: float = state.weather.yesterday.mean
	state.cold_homes = 0
	var homes := _households(people)
	var ill := 0
	for home: int in homes:
		var cold := false
		if state.sites.has(home):
			var left := float(state.hearth.get(home, 0.0)) - _need_of(state, home, homes[home], mean, day)
			while left < -0.0001 and state.burn_log():
				left += 1.0
			cold = left < -0.0001
			state.hearth[home] = maxf(left, 0.0)
			state.cold_homes += int(cold)
		else:
			cold = mean < (CAMP_COLD if people.camp() != state.wagon_camp() else 0.0)
		for r: RefCounted in homes[home]:
			if not cold:
				r.cold_days = 0
				continue
			r.cold_days += 1
			r.cold_day = day
			if r.cold_days >= COLD_DAYS:
				r.cold_days = 0
				r.hurt_until = maxi(r.hurt_until, day + ILL_DAYS)
				ill += 1
	if state.cold_homes > 0:
		state.weather_log.append({"kind": "cold", "count": state.cold_homes})
	if ill > 0:
		state.weather_log.append({"kind": "ill", "count": ill})


# --- wege nach draußen ---

static func snowed_in(state: RefCounted) -> bool:
	return state.weather.kind == "schneesturm" or state.weather.snow > SNOWED_IN


## tage nach bozeman und zurück.
static func trip_days(state: RefCounted) -> int:
	return int(state.catalog.carter.trip_days) + int(state.weather.snow > SNOW_SLOW or state.weather.flood() > 0.0)
