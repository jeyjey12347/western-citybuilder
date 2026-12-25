extends RefCounted
## das wild des tals: bestand je art, herden in der nähe des spielers, scheues verhalten, schuss.
## der bestand gilt fürs ganze gebiet; sichtbar ist nur eine stichprobe (design 9.14).

const MAP_EDGE := 140.0
const VALLEY_HALF := 70.0
const SCARE_RADIUS := 250.0
const FLEE_SECONDS := 20.0
const KEEP_AWAY := 100.0
const WORLD_EDGE := 7400.0
## draußen im tal: in diesem abstand tauchen herden auf, jenseits von RANGE sind sie außer sicht
const SPOT_NEAR := 170.0
const SPOT_FAR := 420.0
const RANGE := 700.0
## so weit muss man ziehen, bis sich die gegend neu füllt
const MOVE_ON := 400.0

var species := {}
var stock := {}
## jungtiere, die noch nicht ganz geboren sind: der rest einer geburtenzahl
var carry := {}
var herds := {}
var animals := {}
var season := 0
var next_id := 1
var rng := RandomNumberGenerator.new()
## gelände an einem ort außerhalb der mitte: "tal" (offenes land), "hang" (wald und hänge) oder "" (nichts für wild)
var zone_at: Callable = func(at: Vector2) -> String: return zone_of(at.x)
var _filled_at := Vector2.INF
## streuung des schusses in grad (normal verteilt) und die reichweite in metern
var spread_degrees := 0.08
var max_range := 350.0
var height_at: Callable = func(_x: float, _z: float) -> float: return 0.0


func _init(data: Dictionary) -> void:
	species = data
	rng.seed = 1865
	reset_stock()


func reset_stock() -> void:
	stock = {}
	carry = {}
	for id: String in species:
		stock[id] = int(species[id].start)
		carry[id] = 0.0


const NOISE := {"ducken": 0.5, "stehen": 0.6, "arbeiten": 0.8, "gehen": 1.0, "joggen": 1.6, "sprinten": 2.4}


## wie weit man gehört wird, je gangart (1 = gehen).
static func noise_of(gait: String) -> float:
	return NOISE.get(gait, 1.0)


## "tal" (die wiese am bach) oder "hang" (waldrand und hänge).
static func zone_of(x: float) -> String:
	return "tal" if absf(x) < VALLEY_HALF else "hang"


## die ersten tiere: der bestand aus den daten, davon sichtbar eine stichprobe.
func populate(observer: Vector2) -> void:
	reset_stock()
	herds = {}
	animals = {}
	refill(observer)


func visible(id: String) -> int:
	var count := 0
	for animal: Dictionary in animals.values():
		if animal.species == id:
			count += 1
	return count


func position_of(animal_id: int) -> Vector2:
	var animal: Dictionary = animals[animal_id]
	var herd: Dictionary = herds[animal.herd]
	return Vector2(herd.x + animal.ox, herd.z + animal.oz)


static func is_home(at: Vector2) -> bool:
	return absf(at.x) <= 150.0 and absf(at.y) <= 150.0


## die sichtbaren herden folgen der figur durchs tal. der bestand bleibt derselbe: was außer sicht gerät,
## geht darin auf, und in einer neuen gegend stehen andere tiere.
func follow(observer: Vector2) -> void:
	var gone := false
	for herd_id: int in herds.keys():
		if Vector2(herds[herd_id].x, herds[herd_id].z).distance_to(observer) > RANGE:
			for animal_id: int in herds[herd_id].members:
				animals.erase(animal_id)
			herds.erase(herd_id)
			gone = true
	if _filled_at == Vector2.INF:
		_filled_at = observer
	if gone or observer.distance_to(_filled_at) > MOVE_ON:
		_filled_at = observer
		refill(observer)


## draußen: ein ort im ring um die figur, der zur zone passt.
func _far_spot(zone: String, observer: Vector2) -> Vector2:
	var spot := observer
	for i in 30:
		spot = observer + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(SPOT_NEAR, SPOT_FAR)
		spot = spot.clamp(Vector2(-WORLD_EDGE, -WORLD_EDGE), Vector2(WORLD_EDGE, WORLD_EDGE))
		if not is_home(spot) and zone_at.call(spot) == zone:
			break
	return spot


## ein ort in der zone, möglichst weit vom beobachter.
func _spot(zone: String, observer: Vector2) -> Vector2:
	if observer != Vector2.INF and not is_home(observer):
		return _far_spot(zone, observer)
	var best := Vector2.ZERO
	var best_far := -1.0
	for i in 8:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var x := rng.randf_range(-50.0, 50.0) if zone == "tal" else side * rng.randf_range(90.0, 130.0)
		var spot := Vector2(x, rng.randf_range(-120.0, 120.0))
		var far := INF if observer == Vector2.INF else spot.distance_to(observer)
		if far > best_far:
			best_far = far
			best = spot
	return best


func _zone_now(id: String) -> String:
	return species[id].winter if season == 3 else species[id].summer


func add_herd(id: String, at: Vector2, count: int) -> int:
	var herd_id := next_id
	next_id += 1
	herds[herd_id] = {"id": herd_id, "species": id, "x": at.x, "z": at.y, "hx": at.x, "hz": at.y, "tx": at.x, "tz": at.y,
		"mode": "graze", "timer": 0.0, "away_x": 0.0, "away_z": 0.0, "members": []}
	for i in count:
		_add_animal(herd_id)
	return herd_id


func _add_animal(herd_id: int) -> int:
	var herd: Dictionary = herds[herd_id]
	var animal_id := next_id
	next_id += 1
	var first: bool = herd.members.is_empty()
	var offset := Vector2.ZERO if first else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.5, 6.0)
	animals[animal_id] = {"id": animal_id, "species": herd.species, "herd": herd_id, "ox": offset.x, "oz": offset.y}
	herd.members.append(animal_id)
	return animal_id


## fehlende sichtbare tiere kommen aus dem bestand nach, weit weg vom beobachter.
func refill(observer: Vector2) -> void:
	for id: String in species:
		var data: Dictionary = species[id]
		var wanted := mini(stock[id], int(data.show))
		var missing := wanted - visible(id)
		for herd: Dictionary in herds.values():
			if missing > 0 and herd.species == id and herd.members.size() < int(data.herd):
				var room: int = int(data.herd) - herd.members.size()
				for i in mini(room, missing):
					_add_animal(herd.id)
					missing -= 1
		while missing > 0:
			var size := mini(int(data.herd), missing)
			add_herd(id, _spot(_zone_now(id), observer), size)
			missing -= size


## ein neuer tag: zum jahreszeitenwechsel ziehen die herden um, was niemand sieht, geschieht sofort.
func new_day(observer: Vector2) -> void:
	for herd: Dictionary in herds.values():
		var wanted := _zone_now(herd.species)
		var home_at := Vector2(herd.hx, herd.hz)
		if (zone_of(herd.hx) if is_home(home_at) else String(zone_at.call(home_at))) != wanted:
			var spot := _spot(wanted, observer)
			herd.hx = spot.x
			herd.hz = spot.y
		var home := Vector2(herd.hx, herd.hz)
		if Vector2(herd.x, herd.z).distance_to(home) > 30.0 and (observer == Vector2.INF or Vector2(herd.x, herd.z).distance_to(observer) > KEEP_AWAY):
			herd.x = home.x
			herd.z = home.y
			herd.tx = home.x
			herd.tz = home.y
	refill(observer)


## die jahreszeit beginnt; im sommer kommen die jungen.
func on_season(value: int) -> void:
	season = value
	if value != 1:
		return
	for id: String in species:
		var count: int = stock[id]
		if count < 2:
			carry[id] = 0.0
			continue
		var cap := float(species[id].cap)
		var births: float = maxf(count * float(species[id].rate) * (1.0 - count / cap), 0.0) + carry[id]
		var whole := int(floor(births))
		whole = mini(whole, int(cap) - count)
		stock[id] = count + maxi(whole, 0)
		carry[id] = births - floor(births)


## alle herden einen schritt: weiden, aufmerken, fliehen. `threats` sind {at: Vector2, noise: float}.
func update(delta: float, threats: Array) -> void:
	for herd: Dictionary in herds.values():
		var data: Dictionary = species[herd.species]
		var here := Vector2(herd.x, herd.z)
		var scare := false
		var alert := false
		var away := Vector2.ZERO
		for threat: Dictionary in threats:
			var distance := here.distance_to(threat.at)
			if distance < float(data.flee) * float(threat.noise):
				scare = true
				away = (here - threat.at).normalized() if distance > 0.01 else Vector2.RIGHT
			elif distance < float(data.alert) * float(threat.noise):
				alert = true
		if scare:
			_scare(herd, away)
		elif herd.mode == "flee":
			herd.timer -= delta
			if herd.timer <= 0.0:
				herd.mode = "graze"
		elif alert:
			herd.mode = "alert"
		else:
			herd.mode = "graze"
		_move(herd, data, delta)


func _scare(herd: Dictionary, away: Vector2) -> void:
	herd.mode = "flee"
	herd.timer = FLEE_SECONDS
	herd.away_x = away.x
	herd.away_z = away.y


func _move(herd: Dictionary, data: Dictionary, delta: float) -> void:
	var here := Vector2(herd.x, herd.z)
	if herd.mode == "flee":
		here += Vector2(herd.away_x, herd.away_z) * float(data.run) * delta
	elif herd.mode == "graze":
		var target := Vector2(herd.tx, herd.tz)
		if here.distance_to(target) < 1.0:
			var home := Vector2(herd.hx, herd.hz)
			target = home + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 15.0)
			herd.tx = target.x
			herd.tz = target.y
		var far := here.distance_to(Vector2(herd.hx, herd.hz)) > 30.0
		here = here.move_toward(target, float(data.walk) * (3.0 if far else 1.0) * delta)
	var edge := MAP_EDGE if is_home(Vector2(herd.hx, herd.hz)) else WORLD_EDGE
	herd.x = clampf(here.x, -edge, edge)
	herd.z = clampf(here.y, -edge, edge)


## ein treffer. reicht der schaden noch nicht, flieht das tier angeschossen.
func strike(animal_id: int, damage: float) -> Dictionary:
	var animal: Dictionary = animals[animal_id]
	animal.hurt = float(animal.get("hurt", 0.0)) + damage
	if animal.hurt < float(species[animal.species].health):
		return {"species": animal.species, "at": position_of(animal_id), "id": animal_id, "dead": false}
	return kill(animal_id)


## nimmt ein tier aus dem spiel: der bestand sinkt.
func kill(animal_id: int) -> Dictionary:
	if not animals.has(animal_id):
		return {}
	var animal: Dictionary = animals[animal_id]
	var at := position_of(animal_id)
	var herd: Dictionary = herds[animal.herd]
	herd.members.erase(animal_id)
	if herd.members.is_empty():
		herds.erase(animal.herd)
	animals.erase(animal_id)
	stock[animal.species] = maxi(stock[animal.species] - 1, 0)
	return {"species": animal.species, "at": at, "id": animal_id}


## ein schuss: trifft das erste tier in der linie, und der knall scheucht alle herden im umkreis.
## `spread_scale` vergrößert die streuung: 1 = ruhig über kimme und korn gezielt, viel mehr = aus der hüfte oder in bewegung.
func shoot(origin: Vector3, direction: Vector3, spread_scale: float = 1.0) -> Dictionary:
	var target := nearest(origin, scatter(direction, spread_scale))
	var result := {"hit": false}
	if not target.is_empty():
		result = kill(target.id)
		result.hit = true
		result.distance = target.along
	scare(Vector2(origin.x, origin.z))
	return result


## wohin die kugel wirklich fliegt.
func scatter(direction: Vector3, spread_scale: float) -> Vector3:
	var aim := direction.normalized()
	if spread_degrees > 0.0:
		var side := aim.cross(Vector3.UP)
		if side.length() < 0.001:
			side = Vector3.RIGHT
		side = side.normalized()
		var wobble := deg_to_rad(absf(rng.randfn(0.0, spread_degrees * maxf(spread_scale, 0.0))))
		aim = aim.rotated(side, wobble * cos(rng.randf() * TAU)).rotated(Vector3.UP, wobble * sin(rng.randf() * TAU)).normalized()
	return aim


## das erste tier in der linie: {"id", "along"} oder leer.
func nearest(origin: Vector3, aim: Vector3, reach: float = max_range) -> Dictionary:
	var best := {}
	for animal_id: int in animals:
		var data: Dictionary = species[animals[animal_id].species]
		var at := position_of(animal_id)
		var center := Vector3(at.x, height_at.call(at.x, at.y) + float(data.height) * 0.5, at.y)
		var along := (center - origin).dot(aim)
		if along < 0.0 or along > reach or (not best.is_empty() and along >= float(best.along)):
			continue
		if center.distance_to(origin + aim * along) <= float(data.body):
			best = {"id": animal_id, "along": along}
	return best


func scare(here: Vector2) -> void:
	for herd: Dictionary in herds.values():
		var herd_at := Vector2(herd.x, herd.z)
		if herd_at.distance_to(here) <= SCARE_RADIUS:
			_scare(herd, (herd_at - here).normalized() if herd_at.distance_to(here) > 0.01 else Vector2.RIGHT)


## auf millimeter gerundet, damit ein json-umlauf denselben zustand ergibt.
static func _round(value: float) -> float:
	return snappedf(value, 0.001)


func to_dict() -> Dictionary:
	var herd_list := []
	for herd: Dictionary in herds.values():
		herd_list.append({"id": herd.id, "species": herd.species, "x": _round(herd.x), "z": _round(herd.z), "hx": _round(herd.hx), "hz": _round(herd.hz), "mode": herd.mode, "timer": _round(herd.timer)})
	var animal_list := []
	for animal: Dictionary in animals.values():
		animal_list.append({"id": animal.id, "species": animal.species, "herd": animal.herd, "ox": _round(animal.ox), "oz": _round(animal.oz)})
	var saved_carry := {}
	for id: String in carry:
		saved_carry[id] = snappedf(carry[id], 0.0001)
	return {"stock": stock.duplicate(), "carry": saved_carry, "season": season, "next_id": next_id, "herds": herd_list, "animals": animal_list}


## alte spielstände ohne wild: der bestand aus den daten und die ersten herden.
func from_dict(data: Dictionary) -> void:
	if not data.has("stock"):
		populate(Vector2.INF)
		return
	reset_stock()
	for id: String in species:
		stock[id] = int(data.stock.get(id, stock[id]))
		carry[id] = float(data.get("carry", {}).get(id, 0.0))
	season = int(data.get("season", 0))
	next_id = int(data.get("next_id", 1))
	herds = {}
	animals = {}
	for saved: Dictionary in data.get("herds", []):
		if not species.has(saved.species):
			continue
		var herd_id := int(saved.id)
		herds[herd_id] = {"id": herd_id, "species": saved.species, "x": float(saved.x), "z": float(saved.z), "hx": float(saved.hx), "hz": float(saved.hz),
			"tx": float(saved.x), "tz": float(saved.z), "mode": saved.mode, "timer": float(saved.timer), "away_x": 1.0, "away_z": 0.0, "members": []}
	for saved: Dictionary in data.get("animals", []):
		var herd_id := int(saved.herd)
		if not herds.has(herd_id):
			continue
		var animal_id := int(saved.id)
		animals[animal_id] = {"id": animal_id, "species": saved.species, "herd": herd_id, "ox": float(saved.ox), "oz": float(saved.oz)}
		herds[herd_id].members.append(animal_id)
	for herd_id: int in herds.keys():
		if herds[herd_id].members.is_empty():
			herds.erase(herd_id)
