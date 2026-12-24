extends RefCounted
## das reitpferd: gangarten, ausdauer, vertrauen, futter, satteltaschen, rufen und scheuen (design 5.6, 5.7, 9.19).
## vorne ist +x, wie beim planwagen. die gangarten heißen wie beim menschen: gehen = schritt, joggen = trab, sprinten = galopp.

const Stamina = preload("res://sim/stamina.gd")
const Storage = preload("res://sim/storage.gd")

const WINTER := 3
## rand des tals
const WORLD_EDGE := 7400.0
## so nah kommt es heran, wenn man es ruft
const ARRIVED := 2.5

var data := {}
var position := Vector2.ZERO
var yaw := 0.0
var speed := 0.0
var gait := "stehen"
var stamina: Stamina
var trust := 50.0
## futterreserve 0–100
var food := 100.0
var bags: Storage
## tag, an dem es zuletzt gestriegelt und aus der hand gefüttert wurde
var groomed_day := -1
var fed_day := -1
## kommt gerade auf den ruf
var coming := false
var path := PackedVector2Array()
## sekunden, die es noch durchgeht
var bolting := 0.0

var _bolt_yaw := 0.0


func _init(from: Dictionary, goods: Dictionary) -> void:
	data = from
	stamina = Stamina.new(data)
	trust = float(data.trust_start)
	bags = Storage.new(goods, float(data.bags_kg), int(data.bags_slots))


func forward() -> Vector2:
	return Vector2(cos(yaw), -sin(yaw))


## wie viel mehr oder weniger ausdauer trab und galopp kosten: vertrauen, last, steigung.
func cost_factor(ground: Dictionary) -> float:
	var factor := 1.3 - 0.005 * trust
	factor += 0.25 * bags.weight() / bags.capacity_kg
	return factor * (1.0 + 3.0 * maxf(float(ground.grade), 0.0))


## hungrig hat es nur die halbe kraft.
func max_stamina() -> float:
	return stamina.full * (0.5 if food <= 0.0 else 1.0)


## ein schritt im sattel. `ground`: water (im bach), grade (steigung in laufrichtung), going (tempo auf schnee und schlamm, 1 = trocken). gibt das tempo in m/s zurück.
func ride(delta: float, throttle: float, steer: float, wanted: String, ground: Dictionary) -> float:
	stamina.maximum = max_stamina()
	stamina.value = minf(stamina.value, stamina.maximum)
	if throttle <= 0.0 or ground.water:
		wanted = "gehen"
	var fresh := not stamina.exhausted
	gait = stamina.tick(delta, wanted, absf(throttle) > 0.1, cost_factor(ground))
	if fresh and stamina.exhausted:
		change_trust(float(data.exhaust_trust))
	var target := 0.0
	if throttle > 0.1:
		target = float(data.gaits[gait].speed) * float(ground.get("going", 1.0))
	elif throttle < -0.1:
		target = -float(data.back_speed)
	if float(ground.grade) > float(data.max_climb):
		target = 0.0
	var slowing := absf(target) < absf(speed)
	speed = move_toward(speed, target, float(data.braking if slowing else data.acceleration) * delta)
	var top: float = data.gaits.sprinten.speed
	var turn := lerpf(float(data.turn_slow), float(data.turn_fast), clampf(absf(speed) / top, 0.0, 1.0))
	yaw = wrapf(yaw + steer * turn * delta, -PI, PI)
	return speed


## ohne reiter: es kommt, geht durch oder ruht.
func wander(delta: float) -> void:
	stamina.maximum = max_stamina()
	var before := position
	if bolting > 0.0:
		bolting = maxf(bolting - delta, 0.0)
		yaw = _bolt_yaw
		position += forward() * float(data.gaits.sprinten.speed) * delta
		gait = "sprinten"
	elif coming and not path.is_empty():
		gait = "joggen"
		var left := float(data.gaits.joggen.speed) * delta
		while left > 0.0 and not path.is_empty():
			var gap := position.distance_to(path[0])
			if path.size() == 1 and gap <= ARRIVED:
				path.clear()
				break
			if gap <= left:
				position = path[0]
				path.remove_at(0)
				left -= gap
			else:
				var way := (path[0] - position).normalized()
				yaw = lerp_angle(yaw, atan2(-way.y, way.x), minf(6.0 * delta, 1.0))
				position += way * left
				left = 0.0
		if path.is_empty():
			coming = false
	else:
		coming = false
		gait = "stehen"
	position = position.clamp(Vector2(-WORLD_EDGE, -WORLD_EDGE), Vector2(WORLD_EDGE, WORLD_EDGE))
	stamina.tick(delta, "gehen", gait != "stehen")
	speed = before.distance_to(position) / delta if delta > 0.0 else 0.0


# --- vertrauen ---

func change_trust(amount: float) -> void:
	trust = clampf(trust + amount, 0.0, 100.0)


func obeys() -> bool:
	return trust >= float(data.trust_obeys)


## ruft es herbei. gibt "" oder den textschlüssel zurück, warum es nicht kommt.
func call_to(target: Vector2) -> String:
	if position.distance_to(target) > float(data.call_distance):
		return "MSG_HORSE_TOO_FAR"
	if not obeys() or bolting > 0.0:
		return "MSG_HORSE_IGNORES"
	coming = true
	path = PackedVector2Array([target])
	return ""


## wenig vertrautes geht bei einem schuss in der nähe durch.
func hear_shot(from: Vector2) -> void:
	if obeys() or position.distance_to(from) > float(data.shot_distance):
		return
	var away := (position - from).normalized() if position.distance_to(from) > 0.01 else Vector2.RIGHT
	_bolt_yaw = atan2(-away.y, away.x)
	bolting = float(data.bolt_seconds)
	coming = false
	path.clear()


# --- tage ---

## jeden tag: im winter braucht es heu, sonst findet es gras. `hay` holt eine einheit und sagt, ob es welche gab.
func new_day(season: int, hay: Callable) -> void:
	if season != WINTER:
		food = minf(food + float(data.graze_per_day), 100.0)
		return
	for i in int(data.hay_per_winter_day):
		if not hay.call():
			food = maxf(food - float(data.hunger_per_day), 0.0)
			change_trust(float(data.hunger_trust))


# --- speichern ---

func to_dict() -> Dictionary:
	return {"x": position.x, "z": position.y, "yaw": yaw, "stamina": stamina.value, "trust": trust, "food": food,
		"bags": bags.to_dict(), "groomed_day": groomed_day, "fed_day": fed_day}


func from_dict(saved: Dictionary, beside: Vector2) -> void:
	position = Vector2(float(saved.get("x", beside.x)), float(saved.get("z", beside.y)))
	yaw = float(saved.get("yaw", 0.0))
	speed = 0.0
	gait = "stehen"
	coming = false
	bolting = 0.0
	path.clear()
	food = float(saved.get("food", 100.0))
	trust = float(saved.get("trust", data.trust_start))
	stamina.exhausted = false
	stamina.maximum = max_stamina()
	stamina.value = minf(float(saved.get("stamina", stamina.full)), stamina.maximum)
	groomed_day = int(saved.get("groomed_day", -1))
	fed_day = int(saved.get("fed_day", -1))
	bags.from_dict(saved.get("bags", {}))
