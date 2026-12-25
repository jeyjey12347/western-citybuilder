extends RefCounted
## alle bewohner: tagesablauf, wege, aufträge, lohn, zuzug und zufriedenheit.
## gerechnet wird in schritten von 1 spielminute, je bild nur ein teil der leute.

signal arrived(resident: RefCounted)
signal left(resident: RefCounted)
signal paid(resident: RefCounted, amount: float)
signal unpaid(resident: RefCounted)
signal founded(resident: RefCounted, building: String)
signal closed(resident: RefCounted, building: String)
## die jahreszeit ist um: so viel kam in die stadtkasse
signal taxes_collected(total: float)
signal bank_notice(kind: String, amount: float)
## eine schlägerei oder ein schuss im saloon: {"names": [..], "shot": bool, "dead": bool}
signal fight(event: Dictionary)

const Resident = preload("res://sim/resident.gd")
const WorldState = preload("res://sim/world_state.gd")
const Placement = preload("res://sim/placement.gd")
const Hauling = preload("res://sim/hauling.gd")
const Economy = preload("res://sim/economy.gd")
const Business = preload("res://sim/business.gd")
const Town = preload("res://sim/town.gd")
const Bank = preload("res://sim/bank.gd")
const Saloon = preload("res://sim/saloon.gd")
const Carter = preload("res://sim/carter.gd")
const Hardship = preload("res://sim/hardship.gd")
const Upkeep = preload("res://sim/upkeep.gd")
const Blaze = preload("res://sim/blaze.gd")
const Placer = preload("res://sim/placer.gd")
const DataLoader = preload("res://core/data_loader.gd")

const PATH := "res://data/people.json"
const SCHEMA := {"origins": TYPE_ARRAY, "traits": TYPE_ARRAY, "pasts": TYPE_ARRAY, "hopes": TYPE_ARRAY}
const WALK := 1.4
const HEAVY_WALK := 0.7
const WORK_END := 18.0
const ARRIVAL_HOUR := 8.0
const LEAVE_BELOW := 30.0
const LEAVE_DAYS := 8
const MAX_BUILDERS := 4
const MAX_FARMERS := 4
## aufträge, die an einem bestimmten betrieb hängen
const STATION_ORDERS := ["saegen", "mahlen", "backen", "brechen", "schmieden", "schreinern", "schneidern", "waschen", "hueten"]
const PATHS_PER_CALL := 4
## arbeit unter freiem himmel
const OUTDOOR := ["faellen", "holen", "bauen", "brechen", "feld", "waschen", "hueten", "tragen", "ausbessern"]
## so weit weg braucht niemand einen richtigen weg
const PATH_RANGE := 200.0

var state: WorldState
var data: Dictionary
var residents := {}
var total_minutes := 0.0
var next_id := 1
var rng := RandomNumberGenerator.new()
## der saloon, in den heute abend gegangen wird (-1 = keiner), einmal je stunde nachgesehen
var _bar_id := -1
## fn(von, nach) -> wegpunkte; ohne funktion geht es geradeaus
var find_path: Callable
## von wo aus zugeschaut wird (für die detailstufen)
var observer := Vector2.ZERO

## warum gerade niemand zuzieht (siehe growth_held), sonst ""
var growth_note := ""

var _queue: Array = []
var _cursor := 0
var _arrival_day := 0
var _arrival_pool := 0.0
var _reserved := {}
var _paths_left := PATHS_PER_CALL
## wie das wetter wege und arbeit im freien bremst, einmal je stunde nachgesehen
var _pace := 1.0
var _outdoors := 1.0
## das nächste feuer im dorf, zu dem alle laufen (-1 = keines)
var _fire_id := -1


static func load_data() -> Dictionary:
	var result := DataLoader.load_dict(PATH, SCHEMA)
	return result.data


func _init(world_state: WorldState, people_data: Dictionary, seed_value: int = 1865) -> void:
	state = world_state
	data = people_data
	rng.seed = seed_value
	state.eaters_count = eaters


## echte bewohner, ohne die leute aus dem lasttest.
func eaters() -> int:
	return residents.values().filter(func(r: Resident) -> bool: return not r.test).size()


# --- leute ---

func add_resident(at: Vector2) -> Resident:
	var r := Resident.new()
	r.id = next_id
	next_id += 1
	var origin: Dictionary = _pick(data.origins)
	r.origin = origin.id
	r.female = rng.randf() < 0.45
	r.first = _pick(origin.female if r.female else origin.male)
	r.last = _pick(origin.last)
	r.age = rng.randi_range(18, 55)
	var first_trait: Dictionary = _pick(data.traits)
	var second_trait: Dictionary = _pick(data.traits)
	while second_trait.id == first_trait.id:
		second_trait = _pick(data.traits)
	r.traits = [first_trait.id, second_trait.id]
	var pronoun := "sie" if r.female else "er"
	r.story = "%s kommt %s und hat zuletzt %s. %s" % [r.first, origin.from, _pick(data.pasts), String(_pick(data.hopes)).format({"pronoun": pronoun})]
	r.position = at
	r.previous = at
	r.clock = total_minutes
	residents[r.id] = r
	_queue.append(r.id)
	assign_homes()
	return r


func _pick(list: Array) -> Variant:
	return list[rng.randi_range(0, list.size() - 1)]


func remove_resident(id: int) -> void:
	if not residents.has(id):
		return
	var own := Business.site_of(state, id)
	if own >= 0:
		Business.close(state, self, own)
	_release(residents[id])
	_drop_load(residents[id])
	residents.erase(id)
	_queue.erase(id)


func spawn_test(count: int) -> void:
	for i in count:
		var angle := rng.randf() * TAU
		var r := add_resident(camp() + Vector2(cos(angle), sin(angle)) * rng.randf_range(5.0, 110.0))
		r.test = true
		r.home = -1
		r.clock = total_minutes - rng.randf()


func clear_test() -> void:
	for id: int in residents.keys():
		if residents[id].test:
			remove_resident(id)


func count() -> int:
	return residents.size()


## testhilfe: so viele echte bewohner herbeirufen, dass es 45 sind (ein dorf), alle mit ersparnissen für eine gründung.
func fill_village(size: int) -> void:
	var angle := 0.0
	while count() < size:
		angle += TAU / 7.0
		add_resident(camp() + Vector2(cos(angle), sin(angle)) * 8.0)
	for r: Resident in residents.values():
		if not r.test:
			r.money = maxf(r.money, 30.0)


func trait_data(id: String) -> Dictionary:
	for entry: Dictionary in data.traits:
		if entry.id == id:
			return entry
	return {}


func origin_data(id: String) -> Dictionary:
	for entry: Dictionary in data.origins:
		if entry.id == id:
			return entry
	return {}


# --- eigene betriebe ---

func owns_business(r: Resident) -> bool:
	return Business.site_of(state, r.id) >= 0


## wer als nächstes einen betrieb aufmachen würde: am liebsten jemand ohne
## arbeit, und von denen der mit dem meisten ersparten. wer weniger als `min_money`
## hat, kommt nicht in frage (er kann seinen anteil nicht bezahlen).
## die wege der bewohner enden am rand der mitte: was weiter draußen liegt, holen sie nicht.
func reachable(at: Vector2) -> bool:
	return state.is_near(at)


func _near_ids() -> Array:
	return state.near_sites().map(func(s: RefCounted) -> int: return s.id)


func founder(min_money: float = 0.0) -> Resident:
	var best: Resident = null
	var best_score := -INF
	for r: Resident in residents.values():
		if r.test or owns_business(r) or r.money < min_money:
			continue
		var score := r.money + (0.0 if r.order != "" or r.standing != "" else 100000.0)
		if score > best_score:
			best_score = score
			best = r
	return best


func take_over(r: Resident, building: String) -> void:
	_release(r)
	_drop_load(r)
	r.order = ""
	r.standing = ""
	founded.emit(r, building)


func give_up(r: Resident, building: String) -> void:
	_release(r)
	_drop_load(r)
	r.order = ""
	closed.emit(r, building)


# --- orte ---

## treffpunkt: das erste lagerfeuer, sonst der wagen.
func camp() -> Vector2:
	for site: RefCounted in state.near_sites():
		if site.complete() and state.catalog.buildings[site.building].get("fire", false):
			return site.position
	return state.wagon_camp()


## vor der tür des zuhauses.
func door(r: Resident) -> Vector2:
	if not state.sites.has(r.home):
		return camp() + _seat(r, 3.5)
	var site: RefCounted = state.sites[r.home]
	var size: Array = state.catalog.buildings[site.building].size
	var side := float(r.id % 3 - 1) * 0.7
	return Placement.to_world(Vector2(side, float(size[1]) / 2.0 + 0.9), site.position, site.yaw)


## fester platz im kreis, damit nicht alle aufeinander stehen.
func _seat(r: Resident, radius: float) -> Vector2:
	var angle := r.id * 2.39996
	return Vector2(cos(angle), sin(angle)) * (radius + (r.id % 4) * 0.5)


func free_beds() -> int:
	var beds := -1
	for site: RefCounted in state.near_sites():
		if state.usable(site):
			beds += int(state.catalog.buildings[site.building].get("beds", 0))
	for r: Resident in residents.values():
		if not r.test:
			beds -= 1
	return maxi(beds, 0)


## wer kein dach hat, bekommt das beste freie bett. eines bleibt immer für dich.
func assign_homes() -> void:
	var places: Array = []
	var sites := state.near_sites().filter(func(s: RefCounted) -> bool: return state.usable(s) and state.catalog.buildings[s.building].has("beds"))
	sites.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return state.catalog.buildings[a.building].beds > state.catalog.buildings[b.building].beds)
	for site: RefCounted in sites:
		for i in int(state.catalog.buildings[site.building].beds):
			places.append(site.id)
	if not places.is_empty():
		places.pop_back()
	for r: Resident in residents.values():
		if r.test:
			continue
		var at := places.find(r.home)
		if at >= 0:
			places.remove_at(at)
		else:
			r.home = -1
	for r: Resident in residents.values():
		if not r.test and r.home < 0 and not places.is_empty():
			r.home = places.pop_front()


# --- zeit ---

static func is_sunday(minutes: float) -> bool:
	return int(minutes / 1440.0) % 7 == 6


## was nach plan dran ist (design 10.4).
func plan(_r: Resident, minutes: float) -> String:
	var hour := fmod(minutes, 1440.0) / 60.0
	# feuer geht allem vor, auch dem schlaf
	if _fire_id >= 0 and not _r.test and _r.hurt_until <= int(minutes / 1440.0):
		return "loeschen"
	# wer im saloon sitzt, bleibt bis elf
	if hour >= 22.0 and hour < Saloon.CLOSING_HOUR and _bar_id >= 0 and _r.hurt_until <= int(minutes / 1440.0) and Saloon.visits(self, _r, int(minutes / 1440.0)):
		return "feuer"
	if hour >= 22.0 or hour < 6.0:
		return "schlafen"
	if hour < 7.0:
		return "aufstehen"
	if state.weather.kind == "schneesturm":
		return "unterstand"
	if hour >= 19.0:
		return "feuer"
	# nach einer schlägerei oder einem schuss sitzt man am lager
	if _r.hurt_until > int(minutes / 1440.0):
		return "feuer"
	if is_sunday(minutes):
		return "frei"
	if hour >= 12.0 and hour < 13.0:
		return "essen"
	if hour < WORK_END:
		return "arbeiten"
	return "frei"


## lässt `minutes` spielminuten vergehen. jeder ist höchstens eine minute hinterher.
func advance(minutes: float) -> void:
	_look_for_fire()
	if minutes > 1.0 and state.has_fire():
		# solange es brennt, zählt jede minute
		for i in ceili(minutes):
			_advance(minf(1.0, minutes - i))
		return
	_advance(minutes)


func _look_for_fire() -> void:
	_fire_id = -1
	if not state.fire_alarm:
		return
	for site: RefCounted in state.burning():
		if state.is_near(site.position):
			_fire_id = site.id
			return


func _advance(minutes: float) -> void:
	var before := total_minutes
	total_minutes += minutes
	state.weather.advance_to(total_minutes)
	_paths_left = PATHS_PER_CALL
	if int(before) != int(total_minutes):
		if state.has_fire():
			Blaze.step(state, self)
			_look_for_fire()
		else:
			state.fire_alarm = false
			if state.buckets_thrown > 0:
				Blaze.thank(state, self)
	if int(before / 60.0) != int(total_minutes / 60.0):
		_hourly()
	if _queue.is_empty():
		return
	# so viele, dass in einer spielminute alle einmal dran waren
	var share := mini(ceili(_queue.size() * minf(minutes, 1.0)) + 1, _queue.size())
	for i in share:
		_cursor = (_cursor + 1) % _queue.size()
		var r: Resident = residents[_queue[_cursor]]
		while total_minutes - r.clock >= 1.0:
			r.clock += 1.0
			_step(r)


func _hourly() -> void:
	_pace = state.weather.walk_factor()
	_outdoors = state.weather.work_factor()
	Blaze.hour(state)
	_look_for_fire()
	var bar := Saloon.site(state)
	_bar_id = bar.id if bar != null else -1
	var day := int(total_minutes / 1440.0)
	var hour := fmod(total_minutes, 1440.0) / 60.0
	if hour >= ARRIVAL_HOUR and _arrival_day != day:
		_arrival_day = day
		_new_day(day)


func _step(r: Resident) -> void:
	if r.away >= 0:
		return
	var now := plan(r, r.clock)
	if r.order != "" and fmod(r.clock, 1440.0) >= WORK_END * 60.0:
		_pay(r)
	if now != r.activity:
		r.activity = now
		if now != "arbeiten":
			_release(r)
			_drop_load(r)
	if now == "arbeiten" and r.order == "":
		if owns_business(r):
			r.order = "betrieb"
		elif r.standing != "":
			_start_standing(r)
	r.previous = r.position
	match now:
		"loeschen":
			if state.sites.has(_fire_id):
				_walk_to(r, _around(state.sites[_fire_id], r))
		"schlafen", "aufstehen", "unterstand":
			_walk_to(r, door(r))
		"essen":
			_walk_to(r, camp() + _seat(r, 2.2))
		"feuer":
			if _bar_id >= 0 and state.sites.has(_bar_id) and r.hurt_until <= int(r.clock / 1440.0) and Saloon.visits(self, r, int(r.clock / 1440.0)):
				_walk_to(r, _beside(state.sites[_bar_id]) + _seat(r, 1.4))
			else:
				_walk_to(r, camp() + _seat(r, 2.2))
		"arbeiten":
			if r.order == "":
				_stroll(r, 14.0)
			else:
				_work(r)
		"frei":
			_stroll(r, 30.0 if not r.test else 100.0)


## bummeln: alle halbe stunde ein neues ziel rund ums lager.
func _stroll(r: Resident, radius: float) -> void:
	var slot := int(r.clock / 30.0) + r.id * 7
	var angle := slot * 2.39996
	var distance := 4.0 + fposmod(slot * 3.7, radius)
	_walk_to(r, camp() + Vector2(cos(angle), sin(angle)) * distance)


## ein schritt richtung ziel. wahr, sobald die person nah genug ist.
func _walk_to(r: Resident, goal: Vector2, near: float = 0.3) -> bool:
	if r.position.distance_to(goal) <= near:
		return true
	if find_path.is_valid() and not r.test and r.position.distance_to(observer) < PATH_RANGE:
		if r.path_goal.distance_to(goal) > 1.0 and _paths_left > 0:
			_paths_left -= 1
			r.path = find_path.call(r.position, goal)
			r.path_goal = goal
	else:
		r.path = PackedVector2Array()
		r.path_goal = Vector2.INF
	var left := (HEAVY_WALK if r.carrying == "stamm" else WALK) * _pace
	while left > 0.0:
		var next := goal if r.path.is_empty() or r.path_goal.distance_to(goal) > 1.0 else r.path[0]
		var gap := r.position.distance_to(next)
		if gap <= left:
			r.position = next
			left -= gap
			if r.path.is_empty() or next == goal:
				break
			r.path.remove_at(0)
		else:
			r.position = r.position.move_toward(next, left)
			left = 0.0
	return r.position.distance_to(goal) <= near


# --- arbeit ---

## was man gerade in auftrag geben kann.
func orders() -> Array:
	var result := ["faellen", "holen", "bauen"]
	for order: String in STATION_ORDERS:
		if not _stations(order).is_empty():
			result.append(order)
	if not _fields().is_empty():
		result.append("feld")
	if _has_stores():
		result.append("tragen")
		result.append("fuhrmann")
	if _anything_to_mend():
		result.append("ausbessern")
	return result


func _anything_to_mend() -> bool:
	return state.near_sites().any(func(s: RefCounted) -> bool: return Upkeep.wants_mending(s) and not state.is_private(s.id))


func _has_stores() -> bool:
	return state.near_sites().any(func(s: RefCounted) -> bool: return (s.storage != null or s.input != null) and not state.is_private(s.id))


func _fields() -> Array:
	return _near_ids().filter(func(id: int) -> bool: return not state.sites[id].field.is_empty())


## warum ein auftrag nicht geht, oder "".
func _missing_for(order: String) -> String:
	if order == "tragen":
		return "" if _has_stores() else "HIRE_NO_STORE"
	if order == "fuhrmann":
		if not state.wagon_here():
			return "HIRE_WAGON_AWAY"
		return "" if not Carter.plan(state, self).is_empty() else "HIRE_NO_TRIP"
	if order == "saegen" and _stations(order).is_empty():
		return "HIRE_NO_SAWMILL"
	if order in STATION_ORDERS and _stations(order).is_empty():
		return "HIRE_NO_WORKPLACE"
	# am goldfund ruht die arbeit bei frost und ohne gold: dafür zahlt man keinen lohn
	if order == "waschen" and _stations(order).all(func(id: int) -> bool: return Placer.halted(state, id)):
		return "HIRE_FROZEN"
	if order == "ausbessern" and not _anything_to_mend():
		return "HIRE_NOTHING_BROKEN"
	if order == "feld" and _fields().is_empty():
		return "HIRE_NO_FIELD"
	return ""


func hire(id: int, order: String) -> String:
	var r: Resident = residents[id]
	if owns_business(r):
		return "HIRE_OWNER"
	if is_sunday(total_minutes):
		return "HIRE_SUNDAY"
	if fmod(total_minutes, 1440.0) >= (WORK_END - 1.0) * 60.0:
		return "HIRE_TOO_LATE"
	var problem := _missing_for(order)
	if problem != "":
		return problem
	_release(r)
	_drop_load(r)
	r.order = order
	r.hired_day = int(total_minutes / 1440.0)
	return ""


## ein dauerauftrag gilt für den laufenden auftrag, sonst für den zuletzt gegebenen.
func set_standing(id: int, on: bool, order: String = "") -> void:
	var r: Resident = residents[id]
	r.standing = (order if order != "" else r.order) if on else ""


## jeden werktag neu anfangen: gegen lohn, oder weil man von deinen vorräten lebt.
func _start_standing(r: Resident) -> void:
	var day := int(r.clock / 1440.0)
	if r.hired_day == day or is_sunday(r.clock) or fmod(r.clock, 1440.0) >= (WORK_END - 1.0) * 60.0:
		return
	var wage: float = state.wage_for(r.standing)
	if (Town.can_pay_wage(state, wage) or Bank.can_cover(state, wage) or r.fed_day >= day - 1) and _missing_for(r.standing) == "":
		r.order = r.standing
		r.hired_day = day


func _pay(r: Resident) -> void:
	var own := r.order == "betrieb"
	var wage: float = state.wage_for(r.order)
	r.order = ""
	_release(r)
	_drop_load(r)
	if own:
		return
	var from_town := Town.from_treasury(state, wage)
	if not from_town and state.money < wage:
		Bank.cover(state, self, wage - state.money)
	if from_town or state.money >= wage:
		r.money = Economy.cents(r.money + wage)
		if from_town:
			state.town.cash = Economy.cents(state.town.cash - wage)
		else:
			state.pay("lohn", -wage)
		# pünktlicher lohn hebt die meinung einmal je woche
		var week := int(r.clock / 1440.0) / 7 + 1
		if r.paid_week != week:
			r.paid_week = week
			r.opinion = mini(r.opinion + 1, 100)
		paid.emit(r, wage)
	elif not (r.standing != "" and r.fed_day >= int(r.clock / 1440.0) - 1):
		r.opinion = maxi(r.opinion - 15, -100)
		unpaid.emit(r)


func _work_speed(r: Resident) -> float:
	var speed := 1.0
	for id: String in r.traits:
		speed *= float(trait_data(id).get("work", 1.0))
	if r.hangover == int(r.clock / 1440.0):
		speed *= Saloon.HANGOVER_SPEED
	if r.order in OUTDOOR:
		speed *= _outdoors
	return speed


func _reserve(r: Resident, key: String) -> void:
	_release(r)
	r.job_key = key
	_reserved[key] = r.id


func _release(r: Resident) -> void:
	if _reserved.get(r.job_key, 0) == r.id:
		_reserved.erase(r.job_key)
	r.job_key = ""


func _taken(key: String, r: Resident) -> bool:
	return _reserved.has(key) and _reserved[key] != r.id and residents.has(_reserved[key]) and residents[_reserved[key]].job_key == key


func _drop_load(r: Resident) -> void:
	if r.carrying != "" and r.carried > 0:
		state.drop(r.carrying, r.carried, r.position.x, r.position.y)
	r.carrying = ""
	r.carried = 0
	r.haul = {}
	Hauling.release_cart(self, r)


func _work(r: Resident) -> void:
	var busy := false
	match r.order:
		"faellen":
			busy = _work_fell(r)
		"holen":
			busy = _work_fetch(r)
		"bauen":
			# was man in den händen hat, bringt man erst hin
			busy = _work_fetch(r) if r.carrying != "" else _work_build(r) or _work_fetch(r)
		"feld":
			busy = _work_field(r)
		var order when order in STATION_ORDERS:
			busy = _work_station(r, order)
		"tragen":
			busy = _work_carry(r)
		"fuhrmann":
			busy = _work_wagon(r)
		"ausbessern":
			busy = _work_mend(r)
		"betrieb":
			busy = _work_business(r)
	if busy:
		r.last_worked = int(r.clock / 1440.0)
	else:
		_stroll(r, 10.0)


## zum wagen gehen und losfahren, wenn sich die fahrt noch lohnt.
func _work_wagon(r: Resident) -> bool:
	if not state.wagon_here():
		return false
	if not _walk_to(r, state.wagon_position + Vector2(3.0, 0.0), 1.5):
		return true
	if Carter.depart(state, self, r) != "":
		return false
	r.order = ""
	r.activity = ""
	_release(r)
	_drop_load(r)
	return true


func _work_fell(r: Resident) -> bool:
	var tree := int(r.job_key.get_slice(":", 1)) if r.job_key.begins_with("tree:") else -1
	if tree < 0 or state.is_felled(tree):
		tree = -1
		if state.target_reached("stamm"):
			_release(r)
			return false
		var best := INF
		for i in state.trees.size():
			var gap: float = r.position.distance_squared_to(state.trees[i])
			if gap < best and not state.is_felled(i) and not _taken("tree:%d" % i, r):
				best = gap
				tree = i
		if tree < 0:
			return false
		_reserve(r, "tree:%d" % tree)
	if _walk_to(r, state.trees[tree] + Vector2(-1.0, 0.0), 1.6):
		if state.fell(tree, _work_speed(r), false):
			_release(r)
	return true


func _work_fetch(r: Resident) -> bool:
	if r.carrying != "" and r.haul.is_empty():
		_drop_load(r)
	if r.haul.is_empty() and not Hauling.find_fetch(self, r):
		Hauling.release_cart(self, r)
		return false
	return Hauling.step(self, r)


func _work_carry(r: Resident) -> bool:
	if r.carrying != "" and r.haul.is_empty():
		_drop_load(r)
	if r.haul.is_empty() and not Hauling.find_carry(self, r):
		Hauling.release_cart(self, r)
		return false
	return Hauling.step(self, r)


func _is_station(site_id: int, order: String) -> bool:
	return state.station(site_id).get("order", "") == order and not state.is_private(site_id)


## betriebe für diesen auftrag.
func _stations(order: String) -> Array:
	return _near_ids().filter(func(id: int) -> bool: return _is_station(id, order))


## ein freier arbeitsplatz am betrieb: die meisten haben einen, ein großes werk hat mehrere (crew).
func _free_slot(site_id: int, r: Resident) -> String:
	var crew: int = int(state.catalog.buildings[state.sites[site_id].building].get("crew", 1))
	for slot in crew:
		var key := "station:%d" % site_id if slot == 0 else "station:%d:%d" % [site_id, slot]
		if not _taken(key, r):
			return key
	return ""


func _work_station(r: Resident, order: String) -> bool:
	var site_id := int(r.job_key.get_slice(":", 1)) if r.job_key.begins_with("station:") else -1
	# was man trägt, bringt man erst hin
	if r.carrying != "" and Hauling.step(self, r):
		return true
	if not _is_station(site_id, order) or state.paused(site_id):
		site_id = -1
		var best := INF
		var slot_key := ""
		for id: int in _stations(order):
			var gap := r.position.distance_squared_to(state.sites[id].position)
			if gap >= best or state.paused(id):
				continue
			var key := _free_slot(id, r)
			if key != "":
				best = gap
				site_id = id
				slot_key = key
		if site_id < 0:
			_release(r)
			return order == "hueten" and _watch_herd(r)
		_drop_load(r)
		_reserve(r, slot_key)
	if order == "hueten" and not state.sites[site_id].herd.is_empty():
		state.tended[site_id] = state.day
	if Hauling.step(self, r):
		return true
	if state.station_ready(site_id):
		if _walk_to(r, _beside(state.sites[site_id]), 1.2):
			state.produce(site_id, _work_speed(r))
		return true
	# ohne rohstoff holt man ihn selbst, falls ihn keiner bringt
	if Hauling.find_input(self, r, site_id, true):
		return Hauling.step(self, r)
	_walk_to(r, _beside(state.sites[site_id]), 1.2)
	return true


## ist sonst nichts zu tun, bleibt der hirte bei der nächsten herde und passt auf.
func _watch_herd(r: Resident) -> bool:
	var best := -1
	var gap := INF
	for id: int in _stations("hueten"):
		var far := r.position.distance_squared_to(state.sites[id].position)
		if not state.sites[id].herd.is_empty() and state.livestock.load_of(state.sites[id].herd) > 0.0 and far < gap:
			gap = far
			best = id
	if best < 0:
		return false
	if _walk_to(r, _beside(state.sites[best]), 1.5):
		state.tended[best] = state.day
	return true


## ein platz im ring um ein brennendes haus.
func _around(site: RefCounted, r: Resident) -> Vector2:
	var size: Array = state.catalog.buildings[site.building].size
	return site.position + Vector2.from_angle(r.id * 2.39996) * (maxf(size[0], size[1]) / 2.0 + 3.0)


## der betrieb ist abgebrannt: der besitzer steht wieder ohne da.
func lose_business(site_id: int) -> void:
	if state.is_private(site_id):
		Business.close(state, self, site_id)


## baustoff holen und das nächste heruntergekommene haus ausbessern.
func _work_mend(r: Resident) -> bool:
	if Hauling.step(self, r):
		return true
	var site_id := int(r.job_key.get_slice(":", 1)) if r.job_key.begins_with("mend:") else -1
	if site_id < 0 or not state.sites.has(site_id) or state.sites[site_id].condition >= 100.0 or state.sites[site_id].burning > 0.0:
		site_id = -1
		var best := INF
		for site: RefCounted in state.near_sites():
			var gap := r.position.distance_squared_to(site.position)
			if gap < best and Upkeep.wants_mending(site) and not state.is_private(site.id) and not _taken("mend:%d" % site.id, r):
				best = gap
				site_id = site.id
		if site_id < 0:
			_release(r)
			return false
		_reserve(r, "mend:%d" % site_id)
	return _mend_here(r, site_id)


func _mend_here(r: Resident, site_id: int) -> bool:
	var site: RefCounted = state.sites[site_id]
	var good := Upkeep.good_for(site)
	if int(site.pile.get(good, 0)) > 0:
		if _walk_to(r, _beside(site), 1.2):
			state.mend_from_pile(site_id, _work_speed(r))
		return true
	return Hauling.find_for(self, r, "fix:%d" % site_id, [good]) and Hauling.step(self, r)


func _farmers(site_id: int, except: Resident) -> int:
	var total := 0
	for other: Resident in residents.values():
		if other != except and other.job_key == "field:%d" % site_id:
			total += 1
	return total


## ein fester platz im feld, damit nicht alle übereinander stehen.
func _furrow(site: RefCounted, r: Resident) -> Vector2:
	var size: Array = state.catalog.buildings[site.building].size
	var local := Vector2((r.id % 4 - 1.5) * float(size[0]) / 5.0, (r.id % 3 - 1) * float(size[1]) / 4.0)
	return Placement.to_world(local, site.position, site.yaw)


func _work_field(r: Resident) -> bool:
	if Hauling.step(self, r):
		return true
	var site_id := -1
	var best := INF
	for id: int in _fields():
		var gap := r.position.distance_squared_to(state.sites[id].position)
		if gap < best and state.field_task(id) != "" and _farmers(id, r) < MAX_FARMERS:
			best = gap
			site_id = id
	if site_id >= 0:
		r.job_key = "field:%d" % site_id
		if _walk_to(r, _furrow(state.sites[site_id], r), 1.0):
			state.work_field(site_id, _work_speed(r), false)
		return true
	r.job_key = ""
	# gepflügt, aber ohne saat: saatgut holen, falls es irgendwo liegt
	for id: int in _fields():
		if state.sites[id].field.stage == "gepfluegt" and Hauling.find_input(self, r, id, true):
			return Hauling.step(self, r)
	return false


func _work_build(r: Resident) -> bool:
	var parts := r.job_key.split(":")
	var site_id := int(parts[1]) if parts.size() == 3 else -1
	var part := int(parts[2]) if parts.size() == 3 else -1
	if not _buildable(site_id, part) or state.is_private(site_id):
		site_id = -1
		var best := INF
		for site: RefCounted in state.near_sites():
			var gap := r.position.distance_squared_to(site.position)
			if gap >= best or state.is_private(site.id) or _builders(site.id, r) >= MAX_BUILDERS:
				continue
			for candidate: int in site.available():
				if _buildable(site.id, candidate) and not _taken("part:%d:%d" % [site.id, candidate], r):
					best = gap
					site_id = site.id
					part = candidate
					break
		if site_id < 0:
			return false
		_drop_load(r)
		_reserve(r, "part:%d:%d" % [site_id, part])
	if _walk_to(r, _beside(state.sites[site_id]), 1.2):
		if state.build_from_pile(site_id, part, _work_speed(r)):
			_release(r)
	return true


## im eigenen betrieb: erst bauen, dann arbeiten, und holen was fehlt.
func _work_business(r: Resident) -> bool:
	var id := Business.site_of(state, r.id)
	if id < 0:
		r.order = ""
		return false
	if Hauling.step(self, r):
		return true
	var site: RefCounted = state.sites[id]
	if not site.complete():
		for part: int in site.available():
			if _buildable(id, part):
				_reserve(r, "part:%d:%d" % [id, part])
				if _walk_to(r, _beside(site), 1.2) and state.build_from_pile(id, part, _work_speed(r)):
					_release(r)
				return true
		if Hauling.find_for(self, r, "pile:%d" % id, site.missing().keys()):
			return Hauling.step(self, r)
	elif site.condition < Upkeep.SHABBY and Upkeep.wants_mending(site) and _mend_here(r, id):
		return true
	elif state.is_shop(site):
		if Hauling.find_for(self, r, "store:%d" % id, state.catalog.buildings[site.building].sells):
			return Hauling.step(self, r)
	elif state.station_ready(id):
		if _walk_to(r, _beside(site), 1.2):
			state.produce(id, _work_speed(r))
		return true
	elif Hauling.find_input(self, r, id, true):
		return Hauling.step(self, r)
	_walk_to(r, _beside(site), 1.2)
	return true


func _buildable(site_id: int, part: int) -> bool:
	if not state.sites.has(site_id):
		return false
	var site: RefCounted = state.sites[site_id]
	return part in site.available() and site.pile.get(site.parts[part].good, 0) > 0


func _builders(site_id: int, except: Resident) -> int:
	var total := 0
	for other: Resident in residents.values():
		if other != except and other.job_key.begins_with("part:%d:" % site_id):
			total += 1
	return total


## platz neben der baustelle, beim materialstapel.
func _beside(site: RefCounted) -> Vector2:
	var size: Array = state.catalog.buildings[site.building].size
	return Placement.to_world(Vector2(float(size[0]) / 2.0 + 1.3, 0.0), site.position, site.yaw)


# --- zuzug, zufriedenheit, anliegen ---

func satisfaction_parts(r: Resident) -> Dictionary:
	var home := 20.0
	if state.sites.has(r.home):
		home = 80.0 if state.catalog.buildings[state.sites[r.home].building].beds >= 4 else 55.0
	var neighbours := 0
	for other: Resident in residents.values():
		if other != r and other.position.distance_to(r.position) < 40.0:
			neighbours += 1
	if state.sites.has(r.home) and state.sites[r.home].condition < Upkeep.SHABBY:
		home -= 10.0
	var day := int(total_minutes / 1440.0)
	# in einem kalten haus wohnt keiner gern
	if r.cold_day >= day - 1:
		home = maxf(home - 30.0, 0.0)
	var food := 35.0 if state.season() == 3 else 50.0
	if r.fed_day >= day - 1:
		food = 90.0 if r.variety else 80.0
	var company := minf(30.0 + 10.0 * neighbours, 90.0) + (10.0 if day - r.last_talk <= 2 else 0.0)
	var has_fire := camp() != state.wagon_camp()
	return {
		# ohne vorräte schlägt man sich selbst durch, im winter schlecht
		"nahrung": food,
		"wohnen": home,
		"sicherheit": 80.0 if has_fire else 70.0,
		"einkommen": maxf((80.0 if day - r.last_worked <= 3 else 45.0) - float(state.catalog.town.income_penalty) * Town.pressure(state), 0.0),
		"gesellschaft": company,
		"sinn": 70.0 if day - r.last_worked <= 1 else 50.0,
	}


func satisfaction(r: Resident) -> float:
	var p := satisfaction_parts(r)
	return 0.25 * p.nahrung + 0.2 * p.wohnen + 0.15 * p.sicherheit + 0.15 * p.einkommen + 0.15 * p.gesellschaft + 0.1 * p.sinn


## ein tag urteil: wer zu lange unglücklich ist, zieht weg.
func judge(r: Resident, value: float) -> void:
	r.low_days = r.low_days + 1 if value < LEAVE_BELOW else 0
	if r.low_days >= LEAVE_DAYS:
		remove_resident(r.id)
		left.emit(r)


## miete für das bett in einem deiner häuser, wenn das geld reicht.
func _rent(r: Resident) -> void:
	if not state.sites.has(r.home):
		return
	var rent: float = state.indexed(state.catalog.buildings[state.sites[r.home].building].get("rent", 0.0))
	if rent > 0.0 and r.money >= rent:
		r.money = Economy.cents(r.money - rent)
		state.pay("miete", rent)


## eine nahrungseinheit je tag; was eine portion mehr hat, reicht für die nächsten tage.
func _eat(r: Resident, day: int) -> void:
	if r.food_ne < 1.0:
		var good := ""
		# wer geld hat, kauft im laden; sonst isst man von den vorräten
		if r.money > 0.0:
			var meal := state.buy_meal(r.money)
			if meal.good != "":
				good = meal.good
				r.money = Economy.cents(r.money - meal.price)
		if good == "":
			good = state.take_meal()
		if good != "":
			r.food_ne += float(state.catalog.goods[good].ne)
			r.variety = r.last_food != "" and r.last_food != good
			r.last_food = good
	if r.food_ne >= 1.0:
		r.food_ne -= 1.0
		r.fed_day = day


## was man sich im laden leistet: kleidung, whiskey, im winter heizkohle. es muss genug fürs essen bleiben.
func _spend(r: Resident, day: int) -> void:
	var cushion: float = state.wage() * float(state.catalog.business.get("spend_cushion_days", 5))
	for good: String in state.catalog.goods:
		var habit: Dictionary = state.catalog.goods[good].get("habit", {})
		if habit.is_empty():
			continue
		if habit.has("season") and state.season() != int(habit.season):
			continue
		if day - int(r.bought.get(good, -100000)) < int(habit.every):
			continue
		if not _wants(r, good, habit):
			continue
		var paid := state.buy_good(good, r.money - cushion)
		if paid < 0.0:
			continue
		r.money = Economy.cents(r.money - paid)
		r.bought[good] = day


## kauft diese person die ware überhaupt? nur ein teil der leute trägt eine waffe (anteil, je person fest),
## munition kauft nur, wer eine waffe hat.
func _wants(r: Resident, good: String, habit: Dictionary) -> bool:
	# bei munition ist der anteil nur die schätzung für das regal; wer eine waffe hat, kauft sie
	if habit.has("needs"):
		return habit.needs.any(func(need: String) -> bool: return r.bought.has(need))
	if habit.has("share"):
		return posmod(r.id * 37 + good.hash(), 100) < int(float(habit.share) * 100.0)
	return true


## zeitsprung (testhilfe): niemand arbeitet, isst oder geht in der zwischenzeit.
func skip_to(minutes: float) -> void:
	total_minutes = minutes
	_arrival_day = int(minutes / 1440.0) - 1
	for r: Resident in residents.values():
		_release(r)
		_drop_load(r)
		r.order = ""
		r.activity = ""
		r.clock = minutes


## warum gerade niemand zuzieht: "fed" (zu wenige satt), "wages" (kein lohnpolster) oder "food"
## (kein essensvorrat). "" heißt: es darf jemand kommen. in einem kleinen lager nie.
func growth_held(day: int) -> String:
	var rules: Dictionary = state.catalog.growth
	var real := 0
	var fed := 0
	for r: Resident in residents.values():
		if r.test:
			continue
		real += 1
		if r.fed_day >= day - 1:
			fed += 1
	if real < int(rules.gate_from):
		return ""
	if float(fed) < float(rules.min_fed) * real:
		return "fed"
	var cash: float = state.money + (state.town.cash if state.town.wages else 0.0)
	if state.bank.get("auto", false):
		cash += Bank.limit(state) if Bank.available(state) and not state.bank.seized else 0.0
	if cash + 0.0001 < float(rules.wage_days) * state.wage() * (real + 1):
		return "wages"
	var meals := 0
	for good: String in ["brot", "gemuese", "verpflegung"]:
		meals += state.stock(good) * int(state.catalog.goods[good].ne)
	if meals < int(rules.food_days) * (real + 1):
		return "food"
	return ""


func _new_day(day: int) -> void:
	assign_homes()
	Carter.daily(state, self, day)
	Business.daily(state, self)
	Business.found(state, self)
	if day > 0:
		for event: Dictionary in Saloon.evening(state, self, day - 1).fights:
			fight.emit(event)
	if day > 0 and day % state.catalog.days_per_season == 0:
		var taxes := Town.collect(state, self)
		taxes_collected.emit(taxes.grund + taxes.gewerbe + taxes.kopf)
	for event: Dictionary in Bank.daily(state, self, day):
		bank_notice.emit(event.kind, event.amount)
	for r: Resident in residents.values():
		if not r.test and r.away < 0:
			_rent(r)
			_eat(r, day)
			_spend(r, day)
	Hardship.heat(state, self, day)
	var total := 0.0
	var real := 0
	for r: Resident in residents.values():
		if r.test:
			continue
		var value := satisfaction(r)
		total += value
		real += 1
		if r.request.is_empty() and rng.randf() < 0.25:
			r.request = {"good": "verpflegung", "amount": 2} if rng.randf() < 0.6 else {"good": "brett", "amount": 3}
		judge(r, value)
	var free := free_beds()
	if free <= 0:
		_arrival_pool = 0.0
		growth_note = ""
		return
	growth_note = growth_held(day)
	if growth_note != "":
		return
	var average := total / real if real > 0 else 100.0
	_arrival_pool += clampf((average - 40.0) / 60.0, 0.0, 1.1) * minf(1.0, free / 5.0)
	# die ersten kommen sofort, sobald ein bett frei ist
	if real == 0:
		_arrival_pool = maxf(_arrival_pool, 1.0)
	while _arrival_pool >= 1.0 and free_beds() > 0:
		_arrival_pool -= 1.0
		var angle := rng.randf() * TAU
		var r := add_resident(camp() + Vector2(cos(angle), sin(angle)) * 35.0)
		arrived.emit(r)


func fulfil(id: int) -> String:
	var r: Resident = residents[id]
	if r.request.is_empty():
		return ""
	if state.inventory.count(r.request.good) < r.request.amount:
		return "REQUEST_MISSING"
	state.inventory.remove(r.request.good, r.request.amount)
	r.opinion = mini(r.opinion + 10, 100)
	r.request = {}
	return ""


func decline(id: int) -> void:
	var r: Resident = residents[id]
	r.opinion = maxi(r.opinion - 5, -100)
	r.request = {}


# --- speichern ---

func to_dict() -> Dictionary:
	var list := []
	for r: Resident in residents.values():
		if not r.test:
			list.append(r.to_dict())
	return {"residents": list, "next_id": next_id, "arrival_day": _arrival_day, "arrival_pool": _arrival_pool, "minutes": total_minutes}


func from_dict(saved: Dictionary) -> void:
	residents = {}
	_queue = []
	_reserved = {}
	_cursor = 0
	next_id = int(saved.get("next_id", 1))
	_arrival_day = int(saved.get("arrival_day", 0))
	_arrival_pool = float(saved.get("arrival_pool", 0.0))
	total_minutes = float(saved.get("minutes", total_minutes))
	for entry: Dictionary in saved.get("residents", []):
		var r := Resident.new()
		r.from_dict(entry)
		residents[r.id] = r
		_queue.append(r.id)
		if r.job_key.begins_with("pile:"):
			# spielstände aus phase 3 merkten sich so den weg zum stapel
			r.job_key = ""
		if r.job_key != "":
			_reserved[r.job_key] = r.id
		if r.cart >= 0 and not r.haul.get("to_cart", false):
			state.set_in_use(r.cart, true)
