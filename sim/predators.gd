extends RefCounted
## wolf, puma und bär: bestand im gebiet, nächtliche angriffe auf koppeln, rudel im gelände, angriff auf die figur (design 9.18).

const MAP_EDGE := 140.0
const WORLD_EDGE := 7400.0
const WINTER := 3
const FLEE_SECONDS := 20.0
const CHARGE_SECONDS := 12.0
const REACH := 1.8
## wie weit ein rudel nach einem angriff von der mitte der koppel streift
const LURK_NEAR := 55.0
const LURK_FAR := 75.0

var data := {}
var species := {}
var stock := {}
var carry := {}
## rudel im gelände: id -> {id, species, members, x, z, hx, hz, tx, tz, mode, timer, away_x, away_z, wounds, until}
var packs := {}
## koppel -> tag, bis zu dem dort ruhe ist
var quiet := {}
## was nachts geschah, bis es jemand abholt: {site, species, victim, count, guard}
var log: Array = []
var next_id := 1
var rng := RandomNumberGenerator.new()


func _init(from: Dictionary) -> void:
	data = from.duplicate(true)
	species = data.get("species", {})
	rng.seed = 1883
	reset_stock()


func reset_stock() -> void:
	for id: String in species:
		stock[id] = int(species[id].start)
		carry[id] = 0.0


## keine raubtiere (für tests und läufe, die sie nicht wollen).
func clear() -> void:
	for id: String in species:
		stock[id] = 0
	packs.clear()


# --- schutz ---

## was die herde schützt: hund, pferch, hirte.
func guards(state: RefCounted, site: RefCounted) -> Array:
	var result := []
	if site.herd.get("dog", false):
		result.append("hund")
	if pen_of(state, site) != null:
		result.append("pferch")
	if state.is_private(site.id) or int(state.tended.get(site.id, -99)) >= state.day - 1:
		result.append("hirte")
	return result


## der fertige pferch neben dieser koppel, sonst null.
func pen_of(state: RefCounted, site: RefCounted) -> RefCounted:
	for other: RefCounted in state.sites.values():
		if state.catalog.buildings[other.building].get("pen", false) and other.complete() and other.position.distance_to(site.position) <= float(data.pen_distance):
			return other
	return null


## faktor auf die gefahr: 1 = ohne schutz.
func protection(state: RefCounted, site: RefCounted) -> float:
	var factor := 1.0
	for guard: String in guards(state, site):
		factor *= float(data.guard[guard])
	return factor


func is_quiet(state: RefCounted, site_id: int) -> bool:
	return int(quiet.get(site_id, -1)) >= state.day


## gefahr je nacht und raubtier ohne schutz.
func danger(state: RefCounted, id: String) -> float:
	return float(species[id].raid[state.season()]) * float(stock[id]) / float(species[id].start)


# --- nacht ---

func new_day(state: RefCounted) -> void:
	for id: int in packs.keys():
		if state.day > int(packs[id].until):
			packs.erase(id)
	for site: RefCounted in state.livestock.herd_sites(state):
		if site.complete():
			raid(state, site)
	if packs.is_empty() and rng.randf() < float(data.roam_chance):
		_roam(state)


## ein rudel streift am waldrand, auch ohne vieh in der nähe.
func _roam(state: RefCounted) -> void:
	var there := species.keys().filter(func(id: String) -> bool: return stock[id] > 0 and danger(state, id) > 0.0)
	if there.is_empty():
		return
	var id: String = there[rng.randi() % there.size()]
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var at := Vector2(side * rng.randf_range(90.0, 130.0), rng.randf_range(-120.0, 120.0))
	# bist du draußen im tal, streifen sie dort
	if state.observer != Vector2.INF and not state.wildlife.is_home(state.observer):
		at = state.observer + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(160.0, 300.0)
	add_pack(id, at, mini(int(species[id].pack), stock[id]), state.day + int(data.stay_days))


## eine nacht an einer koppel: höchstens ein angriff.
func raid(state: RefCounted, site: RefCounted) -> void:
	var herd: Dictionary = site.herd
	if is_quiet(state, site.id) or state.livestock.load_of(herd) <= 0.0:
		return
	var watching := guards(state, site)
	var factor := protection(state, site)
	for id: String in species:
		var risk := danger(state, id)
		if risk <= 0.0:
			continue
		var roll := rng.randf()
		if roll >= risk:
			continue
		var event := {"site": site.id, "species": id, "victim": "", "count": 0, "guard": ""}
		if roll < risk * factor:
			var victim := "schaf"
			if state.livestock.count(herd, "schaf") == 0 or (state.livestock.count(herd, "rind") > 0 and rng.randf() < float(species[id].cattle)):
				victim = "rind"
			var most := 1 if victim == "rind" else int(species[id].prey)
			event.victim = victim
			event.count = state.livestock.take(herd, victim, rng.randi_range(1, most))
		else:
			event.guard = watching[rng.randi() % watching.size()]
		_record(event)
		var angle := rng.randf() * TAU
		add_pack(id, site.position + Vector2.from_angle(angle) * rng.randf_range(LURK_NEAR, LURK_FAR), mini(int(species[id].pack), stock[id]), state.day + int(data.stay_days))
		state.changed.emit("raid", site.id)
		state.changed.emit("herd", site.id)
		return


func _record(event: Dictionary) -> void:
	log.append(event)
	if log.size() > 1000:
		log.pop_front()


## einmal im jahr, im sommer, kommen junge dazu.
func on_season(season: int) -> void:
	if season != 1:
		return
	for id: String in species:
		var count: int = stock[id]
		if count < 2:
			carry[id] = 0.0
			continue
		var births := maxf(count * float(species[id].rate) * (1.0 - count / float(species[id].cap)), 0.0) + float(carry[id])
		stock[id] = mini(count + floori(births + 0.0001), int(species[id].cap))
		carry[id] = maxf(births - floori(births + 0.0001), 0.0)


# --- im gelände ---

## rudel der mitte bleiben dort, die anderen haben das ganze tal.
static func _edge(at: Vector2) -> float:
	return MAP_EDGE if absf(at.x) <= 150.0 and absf(at.y) <= 150.0 else WORLD_EDGE


func add_pack(id: String, at: Vector2, members: int, until: int) -> int:
	var pack_id := next_id
	next_id += 1
	var edge := _edge(at)
	var spot := at.clamp(Vector2(-edge, -edge), Vector2(edge, edge))
	packs[pack_id] = {"id": pack_id, "species": id, "members": maxi(members, 1), "x": spot.x, "z": spot.y, "hx": spot.x, "hz": spot.y,
		"tx": spot.x, "tz": spot.y, "mode": "lurk", "timer": 0.0, "away_x": 1.0, "away_z": 0.0, "wounds": 0, "until": until}
	return pack_id


## wo das tier `index` eines rudels steht: das erste in der mitte, die anderen drumherum.
func member_at(pack: Dictionary, index: int) -> Vector2:
	var middle := Vector2(pack.x, pack.z)
	return middle if index == 0 else middle + Vector2.from_angle(index * 2.4 + float(pack.id)) * (2.0 + index * 0.8)


## alle rudel einen schritt. gibt zurück, wie viel gesundheit die figur dabei verliert.
func update(delta: float, person: Vector2, noise: float) -> float:
	var harm := 0.0
	for pack: Dictionary in packs.values():
		var kind: Dictionary = species[pack.species]
		var here := Vector2(pack.x, pack.z)
		var distance := here.distance_to(person)
		if pack.mode == "lurk":
			if float(kind.damage) > 0.0 and distance < float(kind.surprise):
				_charge(pack)
			elif distance < float(kind.flee) * noise:
				_flee(pack, person)
		match pack.mode:
			"charge":
				pack.timer -= delta
				here = here.move_toward(person, float(kind.run) * delta)
				if here.distance_to(person) <= REACH:
					harm += float(kind.damage)
					_flee(pack, person)
				elif pack.timer <= 0.0:
					_flee(pack, person)
			"flee":
				pack.timer -= delta
				here += Vector2(pack.away_x, pack.away_z) * float(kind.run) * delta
				if pack.timer <= 0.0:
					pack.mode = "lurk"
					pack.hx = here.x
					pack.hz = here.y
					pack.tx = here.x
					pack.tz = here.y
			_:
				var target := Vector2(pack.tx, pack.tz)
				if here.distance_to(target) < 1.0:
					target = Vector2(pack.hx, pack.hz) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.0, 14.0)
					pack.tx = target.x
					pack.tz = target.y
				here = here.move_toward(target, float(kind.walk) * delta)
		var edge := _edge(Vector2(pack.hx, pack.hz))
		pack.x = clampf(here.x, -edge, edge)
		pack.z = clampf(here.y, -edge, edge)
	return harm


func _charge(pack: Dictionary) -> void:
	pack.mode = "charge"
	pack.timer = CHARGE_SECONDS


func _flee(pack: Dictionary, from: Vector2) -> void:
	var here := Vector2(pack.x, pack.z)
	var away := (here - from).normalized() if here.distance_to(from) > 0.01 else Vector2.RIGHT
	pack.mode = "flee"
	pack.timer = FLEE_SECONDS
	pack.away_x = away.x
	pack.away_z = away.y


# --- schuss ---

## das erste raubtier in der schusslinie: {"pack", "index", "along"} oder leer.
func nearest(origin: Vector3, aim: Vector3, reach: float, height_at: Callable) -> Dictionary:
	var best := {}
	for pack: Dictionary in packs.values():
		var kind: Dictionary = species[pack.species]
		for index: int in pack.members:
			var at := member_at(pack, index)
			var center := Vector3(at.x, height_at.call(at.x, at.y) + float(kind.height) * 0.5, at.y)
			var along := (center - origin).dot(aim)
			if along < 0.0 or along > reach or (not best.is_empty() and along >= float(best.along)):
				continue
			if center.distance_to(origin + aim * along) <= float(kind.body):
				best = {"pack": pack.id, "index": index, "along": along}
	return best


## ein treffer. reicht der schaden nicht, greift das tier an (wölfe fliehen immer).
func strike(pack_id: int, index: int, state: RefCounted, damage: float = 60.0) -> Dictionary:
	var pack: Dictionary = packs[pack_id]
	var kind: Dictionary = species[pack.species]
	var at := member_at(pack, index)
	pack.wounds = float(pack.wounds) + damage
	if float(pack.wounds) < float(kind.health):
		if float(kind.damage) > 0.0:
			_charge(pack)
		return {"species": pack.species, "at": at, "dead": false}
	pack.wounds = 0
	pack.members = int(pack.members) - 1
	if pack.members <= 0:
		packs.erase(pack_id)
	stock[pack.species] = maxi(stock[pack.species] - 1, 0)
	for site: RefCounted in state.livestock.herd_sites(state):
		if site.position.distance_to(at) <= LURK_FAR * 2.0:
			quiet[site.id] = state.day + int(data.quiet_days)
	return {"species": pack.species, "at": at, "dead": true}


## der knall verscheucht alle, die nicht gerade angreifen.
func scare(from: Vector2, radius: float) -> void:
	for pack: Dictionary in packs.values():
		if pack.mode != "charge" and Vector2(pack.x, pack.z).distance_to(from) <= radius:
			_flee(pack, from)


## prämie für ein abgeliefertes tier in diesem jahr.
func bounty(id: String, year: int) -> float:
	for entry: Dictionary in data.get("bounty", []):
		if year >= int(entry.from) and year <= int(entry.to):
			return float(entry.get(id, 0.0))
	return 0.0


# --- speichern ---

func to_dict() -> Dictionary:
	var saved_quiet := {}
	for id: int in quiet:
		saved_quiet[str(id)] = quiet[id]
	return {"stock": stock.duplicate(), "carry": carry.duplicate(), "next_id": next_id, "quiet": saved_quiet, "packs": packs.values().duplicate(true)}


func from_dict(saved: Dictionary) -> void:
	reset_stock()
	packs = {}
	quiet = {}
	log = []
	for id: String in species:
		stock[id] = int(saved.get("stock", {}).get(id, stock[id]))
		carry[id] = float(saved.get("carry", {}).get(id, 0.0))
	next_id = int(saved.get("next_id", 1))
	for key: String in saved.get("quiet", {}):
		quiet[int(key)] = int(saved.quiet[key])
	for entry: Dictionary in saved.get("packs", []):
		if not species.has(entry.species):
			continue
		var pack := entry.duplicate()
		for key: String in ["id", "members", "wounds", "until"]:
			pack[key] = int(entry[key])
		for key: String in ["x", "z", "hx", "hz", "tx", "tz", "timer", "away_x", "away_z"]:
			pack[key] = float(entry[key])
		packs[pack.id] = pack
