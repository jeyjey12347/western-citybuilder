extends RefCounted
## schnellreise über die karte (design 4.1 und 9.25): ziele, dauer, hindernisse und der ablauf stück für stück.
## die zeit läuft wie auf einem ritt im trab mit pausen; nachts wird gelagert, gegessen wird aus den eigenen vorräten.

const Placement = preload("res://sim/placement.gd")

## meter je spielminute (bei 24 minuten je tag), pausen eingerechnet: 15 km in 68 und in 93 minuten echter zeit
const RIDE := 15000.0 / 4080.0
const WALK := 15000.0 / 5580.0
## kein weg führt schnurgerade
const DETOUR := 1.2
const STEP := 30.0
const CAMP_FROM := 22.0
const CAMP_TO := 6.0
## das letzte stück geht man auch im dunkeln
const LAST_LEG := 120.0
const HORSE_DISTANCE := 150.0
const DANGER := 80.0
const CLOSE := 60.0
const WEAK := 30.0
const HUNGRY := 35.0
const THIRSTY := 40.0
const FOOD := ["brot", "gemuese", "verpflegung"]

var arrived := false
## warum es unterwegs nicht weiterging (textschlüssel), sonst ""
var trouble := ""
## stunden unterwegs und im lager
var spent := 0.0
var camped := 0.0

var _state: RefCounted
var _total := 0.0
var _left := 0.0


func _init(state: RefCounted, metres: float, mounted: bool, pace: float = 1.0) -> void:
	_state = state
	_total = maxf(minutes(state, metres, mounted, pace), 1.0)
	_left = _total


func over() -> bool:
	return arrived or trouble != ""


## anteil des wegs, 0 bis 1.
func share() -> float:
	return 1.0 - _left / _total


## ein stück der reise. gibt zurück, wie viele spielminuten es dauert und ob dabei geschlafen wird.
func step(now: float) -> Dictionary:
	if _state.weather.kind == "schneesturm":
		trouble = "TRAVEL_CAUGHT_BLIZZARD"
	elif _state.needs.values.health < WEAK:
		trouble = "TRAVEL_CAUGHT_WEAK"
	if over():
		return {"minutes": 0.0, "asleep": false}
	_eat_and_drink()
	var hour := fmod(now, 1440.0) / 60.0
	var length := STEP
	var camp := (hour >= CAMP_FROM or hour < CAMP_TO) and _left > LAST_LEG
	if camp:
		camped += length
	else:
		length = minf(STEP, _left)
		_left -= length
		arrived = _left <= 0.001
	spent += length
	return {"minutes": length, "asleep": camp}


## unterwegs gibt es überall bäche; gegessen wird erst aus den händen, dann aus den satteltaschen.
func _eat_and_drink() -> void:
	if _state.needs.values.water < THIRSTY:
		_state.needs.drink()
	if _state.needs.values.food >= HUNGRY:
		return
	for place: RefCounted in [_state.inventory, _state.horse.bags]:
		for good: String in FOOD:
			if place.count(good) > 0:
				place.remove(good, 1)
				_state.needs.eat(float(_state.catalog.goods[good].food))
				return


# --- regeln ---

## spielminuten ohne lager. `pace`: 1 bei 24 minuten je tag, 0,5 bei 48.
static func minutes(state: RefCounted, metres: float, mounted: bool, pace: float = 1.0) -> float:
	var speed: float = RIDE * state.weather.horse_factor() if mounted else WALK * state.weather.walk_factor()
	return metres * DETOUR / speed * pace


## ungefähre dauer mit den nächten im lager.
static func estimate(state: RefCounted, metres: float, mounted: bool, now: float, pace: float = 1.0) -> float:
	var left := minutes(state, metres, mounted, pace)
	var total := 0.0
	while left > 0.0:
		var hour := fmod(now + total, 1440.0) / 60.0
		if not (hour >= CAMP_FROM or hour < CAMP_TO) or left <= LAST_LEG:
			left -= STEP
		total += STEP
	return total


## wohin es gehen kann: [{"id", "at", "stand", "building"}]. `stand` = wo du ankommst.
static func goals(state: RefCounted) -> Array:
	var home: Vector2 = state.wagon_camp()
	var result := [{"id": "home", "at": home, "stand": home + Vector2(4.0, 4.0), "building": ""}]
	if not state.wagon_here() and not state.wagon_away:
		result.append({"id": "wagon", "at": state.wagon_position, "stand": state.wagon_position + Vector2(4.0, 4.0), "building": ""})
	for place: Dictionary in state.landmarks:
		if state.known_places.has(place.id):
			result.append({"id": place.id, "at": place.at, "stand": place.at, "building": ""})
	for site: RefCounted in state.sites.values():
		var building: Dictionary = state.catalog.buildings[site.building]
		if site.complete() and building.has("beds") and not state.is_near(site.position):
			var door := Placement.to_world(Vector2(0.0, float(building.size[1]) / 2.0 + 2.0), site.position, site.yaw)
			result.append({"id": "site:%d" % site.id, "at": site.position, "stand": door, "building": site.building})
	return result


static func goal(state: RefCounted, id: String) -> Dictionary:
	for entry: Dictionary in goals(state):
		if entry.id == id:
			return entry
	return {}


static func with_horse(state: RefCounted, here: Vector2) -> bool:
	return state.horse.obeys() and state.horse.position.distance_to(here) <= HORSE_DISTANCE


## warum es gerade nicht geht (textschlüssel), oder "".
static func problem(state: RefCounted, here: Vector2, to: Vector2) -> String:
	if here.distance_to(to) < CLOSE:
		return "TRAVEL_CLOSE"
	if state.weather.kind == "schneesturm":
		return "TRAVEL_BLIZZARD"
	for pack: Dictionary in state.predators.packs.values():
		if Vector2(pack.x, pack.z).distance_to(here) < DANGER:
			return "TRAVEL_DANGER"
	if state.inventory.has_heavy_load():
		return "TRAVEL_LOAD"
	if state.needs.values.health < WEAK:
		return "TRAVEL_WEAK"
	return ""
