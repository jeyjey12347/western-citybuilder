extends RefCounted
## der gesamte veränderliche spielstand und alle regeln dazu. kennt keine darstellung.

signal changed(kind: String, id: int)
## ein baum oder fels außerhalb der mitte hat sich geändert
signal wild_changed(key: String)

const Catalog = preload("res://sim/catalog.gd")
const Inventory = preload("res://sim/inventory.gd")
const Storage = preload("res://sim/storage.gd")
## plätze im planwagen
const WAGON_SLOTS := 63
const Site = preload("res://sim/site.gd")
const Placement = preload("res://sim/placement.gd")
const Needs = preload("res://sim/needs.gd")
const Farming = preload("res://sim/farming.gd")
const Economy = preload("res://sim/economy.gd")
const Placer = preload("res://sim/placer.gd")
const Wildlife = preload("res://sim/wildlife.gd")
const Horse = preload("res://sim/horse.gd")
const Predators = preload("res://sim/predators.gd")
const Hardship = preload("res://sim/hardship.gd")
const Livestock = preload("res://sim/livestock.gd")
const Survey = preload("res://sim/survey.gd")
const Upkeep = preload("res://sim/upkeep.gd")
const Gun = preload("res://sim/gun.gd")
const Blaze = preload("res://sim/blaze.gd")
const Weather = preload("res://sim/weather.gd")
const Loadout = preload("res://sim/loadout.gd")

const STONES_PER_ROCK := 10
const TOOL_WEAR := 0.2
const WAGON_KG := 1000.0
## eine packung patronen reicht für so viele schuss
## so viele tage bleibt ein erlegtes tier brauchbar, im winter länger
const CARCASS_DAYS := 1
const CARCASS_DAYS_WINTER := 3

var catalog: Catalog
var inventory: Inventory
var wagon_storage: Storage
var needs := Needs.new()
var wagon_position := Vector2.ZERO
var wagon_yaw := 0.0
var money := 0.0
## talpreise, verbrauch der letzten tage, was heute und gestern herein- und hinausging
var prices := {}
var used := {}
var ledger := {"today": {}, "yesterday": {}}
## stadtkasse: eigene kasse, steuersätze, ob sie die löhne zahlt, und was zuletzt hereinkam
var town := {"cash": 0.0, "rates": {}, "wages": true, "last": {"grund": 0.0, "gewerbe": 0.0, "kopf": 0.0}}
## deine bank: einlage, schuld mit zinssatz (% im jahr), letzte zahlung (tag), gesperrt nach pfändung,
## auto = die bank leiht von selbst für löhne, wenn die kasse leer ist
var bank := {"deposit": 0.0, "loan": 0.0, "rate": 0.0, "paid_day": 0, "seized": false, "warned": false, "auto": false}
## aussenmarkt: ware -> was du zuletzt verkauft hast
var market := {}
## was träger in den wagen laden, und ob sie den rest ausladen dürfen
var wagon_load := {}
var wagon_unload := false
## auf dem weg nach bozeman, träger kommen nicht heran
var wagon_away := false
## du sitzt gerade auf dem wagen: der fuhrmann lässt ihn stehen (nicht gespeichert)
var wagon_busy := false
## wer fährt, wann er zurück ist (tag) und wann die letzte fahrt begann
var trip := {"carter": -1, "back": -1, "last": -1, "wage": 0.0}
## {"day", "stock"}, solange ein händler da ist
var merchant := {}
var tools := {}
## wo das pferd am anfang steht, vom planwagen aus
const HORSE_SPOT := Vector2(-6.0, 3.0)

var day := 0
## feste lage von bäumen und felsen, kommt von der karte und wird nicht gespeichert
var trees: Array = []
var rocks: Array = []
## fundorte für seifengold: {"name", "at", "radius", "grade", "total", "left"}; die karte liefert sie
var gold_fields: Array = []
## das wild des tals, die erlegten tiere, die schuss in der angebrochenen packung und wo der spieler steht (die herden bleiben fern)
var wildlife: Wildlife
## viehzucht: regeln für die herden an den koppeln (die herden selbst hängen an den gebäuden)
var livestock: Livestock
## wolf, puma und bär
var predators: Predators
var weather := Weather.new()
## was das wetter angerichtet hat, bis es jemand abholt: {"kind", "count", ..}
var weather_log: Array = []
## feuer und einsturz, bis es jemand abholt: {"kind", "building", "near"}
var fire_log: Array = []
var fire_rng := RandomNumberGenerator.new()
## zufall der viehseuchen; aus nur für tests, die etwas anderes prüfen
var disease_rng := RandomNumberGenerator.new()
var disease_on := true
## das dorf weiß, dass es brennt: alle löschen, niemand schläft
var fire_alarm := false
## tage ohne regen
var dry_days := 0
## dein löscheimer ist voll; so oft hast du beim letzten feuer gelöscht
var bucket := false
var buckets_thrown := 0
## haus -> angebrochener stamm im herd, und wie viele häuser heute kalt sind
var hearth := {}
var cold_homes := 0
## abstand zur bachmitte in metern; kommt von der karte
var creek_gap := func(_x: float, _z: float) -> float: return INF
## koppel -> tag, an dem zuletzt jemand bei der herde war
var tended := {}
## bäume und felsen außerhalb der mitte. sie stehen nicht in listen, sondern kommen aus der geländeformel;
## hier steht nur, was gefällt ({"day", "x", "z"}) oder abgebaut (anzahl) ist. schlüssel: "zelle_x:zelle_z:nummer"
var wild_felled := {}
var wild_rock_taken := {}
## was in der nähe eines punkts steht: func(center, radius) -> [{"key", "at"}]
var wild_trees_near := func(_center: Vector2, _radius: float) -> Array: return []
var wild_rocks_near := func(_center: Vector2, _radius: float) -> Array: return []
## der lagerplatz der siedlung: wo der wagen zuletzt in der mitte stand
var home_camp := Vector2.ZERO
var _near_cache: Array = []
var _near_stamp := Vector2i(-1, -1)
## alle besonderen orte des tals ({"id", "at", "radius"}); kommen von der karte
var landmarks: Array = []
## was du vom tal gesehen hast
var survey := Survey.new()
## besondere orte, die du schon entdeckt hast: schlüssel -> tag
var known_places := {}
## dein reitpferd
var horse: Horse
## werkzeuge und waffen in leiste und rucksack, gewählter platz = in der hand
var loadout: Loadout
var carcasses := {}
## lose patronen aus der angebrochenen packung
var rounds := 0
## waffe -> schuss im lauf oder in der trommel
var loaded := {}
## zielscheibe -> löcher in metern von der mitte (nur bis zum nächsten laden)
var marks := {}
var observer := Vector2.INF
var felled := {}
## gewerbe, die nach einer pleite bis zu diesem tag nicht neu aufgemacht werden: {gebäude: tag}
var lockout := {}
var rock_taken := {}
var items := {}
var sites := {}
var progress := {}
## vorratsziele: ware -> menge, ab der arbeiter aufhören
var targets := {}
## angebrochene verdorbene stücke: "ort:ware" -> anteil
var rot := {}
## wie viele leute mitessen; setzt die bevölkerung
var eaters_count := Callable()
var next_id := 1
var height_at: Callable
var water_at: Callable
## fn(aktion) -> tastenname, für hinweise im spiel
var bindings_label: Callable


func _init(game_catalog: RefCounted) -> void:
	money = game_catalog.start_money
	catalog = game_catalog
	town.rates = catalog.town.default.duplicate()
	inventory = Inventory.new(catalog)
	wagon_storage = Storage.new(catalog.goods, WAGON_KG, WAGON_SLOTS)
	for good: String in catalog.start_wagon:
		wagon_storage.add(good, catalog.start_wagon[good])
	for tool: String in catalog.tools:
		tools[tool] = 100.0
	wildlife = Wildlife.new(catalog.wildlife)
	livestock = Livestock.new(catalog.livestock)
	weather.is_hard = livestock.is_hard
	predators = Predators.new(catalog.predators)
	horse = Horse.new(catalog.horse, catalog.goods)
	wildlife.populate(Vector2.INF)
	loadout = inventory.loadout
	sync_loadout()


# --- jagd ---

## eine patrone in die waffe. gibt "" oder den textschlüssel des problems zurück.
func load_round(weapon: String) -> String:
	if inventory.count(weapon) == 0:
		return "MSG_NO_RIFLE"
	if int(loaded.get(weapon, 0)) >= int(catalog.weapons[weapon].rounds):
		return "MSG_GUN_FULL"
	if rounds == 0:
		if inventory.remove("patronen", 1) == 0:
			return "MSG_NO_AMMO"
		rounds = Gun.PACK
		changed.emit("inventory", 0)
	rounds -= 1
	loaded[weapon] = int(loaded.get(weapon, 0)) + 1
	return ""


## patronen am körper, ohne die in den waffen.
func ammo() -> int:
	return rounds + inventory.count("patronen") * Gun.PACK


## ein schuss mit einer waffe, die man trägt. `blocked` ist fn(richtung) -> {} oder {"along", …}: was der kugel im weg steht.
## gibt zurück: ok, problem (text-schlüssel), hit, species, distance, wounded, carcass, stopped, aim.
func fire(origin: Vector3, direction: Vector3, spread_scale: float = 1.0, weapon: String = "gewehr", blocked := Callable()) -> Dictionary:
	if inventory.count(weapon) == 0:
		return {"ok": false, "problem": "MSG_NO_RIFLE"}
	if int(loaded.get(weapon, 0)) == 0:
		return {"ok": false, "problem": "MSG_NO_AMMO" if ammo() == 0 else "MSG_NOT_LOADED"}
	loaded[weapon] = int(loaded[weapon]) - 1
	if height_at.is_valid():
		wildlife.height_at = height_at
	var data: Dictionary = catalog.weapons[weapon]
	var aim := wildlife.scatter(direction, spread_scale * float(data.spread))
	var shot := _shoot(origin, aim, data, blocked.call(aim) if blocked.is_valid() else {})
	var result := {"ok": true, "problem": "", "hit": shot.hit, "aim": aim, "stopped": shot.get("stopped", {})}
	if not shot.hit:
		return result
	result.species = shot.species
	result.distance = shot.distance
	if not shot.get("dead", true):
		result.wounded = true
		return result
	var carcass_id := next_id
	next_id += 1
	carcasses[carcass_id] = {"species": shot.species, "x": shot.at.x, "z": shot.at.y, "day": day}
	result.carcass = carcass_id
	changed.emit("carcass", carcass_id)
	return result


## eine kugel: was zuerst in der linie steht, wird getroffen, auch eine wand.
func _shoot(origin: Vector3, aim: Vector3, weapon: Dictionary, stop: Dictionary) -> Dictionary:
	var reach := minf(float(weapon.range), float(stop.get("along", INF)))
	var game := wildlife.nearest(origin, aim, reach)
	var beast := predators.nearest(origin, aim, reach, wildlife.height_at)
	var result := {"hit": false}
	if not beast.is_empty() and (game.is_empty() or float(beast.along) < float(game.along)):
		result = predators.strike(beast.pack, beast.index, self, Gun.damage(weapon, beast.along))
		result.hit = true
		result.distance = beast.along
	elif not game.is_empty():
		result = wildlife.strike(game.id, Gun.damage(weapon, game.along))
		result.hit = true
		result.distance = game.along
	elif float(stop.get("along", INF)) <= float(weapon.range):
		result.stopped = stop
	var here := Vector2(origin.x, origin.z)
	wildlife.scare(here)
	predators.scare(here, Wildlife.SCARE_RADIUS)
	horse.hear_shot(here)
	return result


## ein loch in der zielscheibe. gibt den ring zurück.
func mark_target(site_id: int, at: Vector2) -> int:
	var ring := Gun.ring(at)
	if ring > 0:
		var list: Array = marks.get_or_add(site_id, [])
		list.append(at)
		if list.size() > Gun.MAX_MARKS:
			list.pop_front()
	return ring


## gibt es die ware in diesem jahr schon?
func available(good: String) -> bool:
	return year() >= int(catalog.goods[good].get("from_year", 0))


## daten zu einer art, ob wild oder raubtier; leer, wenn es sie nicht gibt.
func beast(species_id: String) -> Dictionary:
	return wildlife.species.get(species_id, predators.species.get(species_id, {}))


func dog_price() -> float:
	return Economy.cents(float(predators.data.get("dog_price", 0.0)) * price_index())


## ein hütehund für die koppel.
func buy_dog(site_id: int) -> bool:
	if not sites.has(site_id) or sites[site_id].herd.is_empty() or is_private(site_id):
		return false
	var herd: Dictionary = sites[site_id].herd
	if herd.get("dog", false) or money < dog_price():
		return false
	herd.dog = true
	pay("vieh", -dog_price())
	changed.emit("herd", site_id)
	return true


## ein erlegtes tier aufbrechen und abziehen: fleisch und haut bleiben am boden liegen.
func butcher(carcass_id: int, minutes: float) -> bool:
	if not carcasses.has(carcass_id):
		return false
	var carcass: Dictionary = carcasses[carcass_id]
	var data := beast(carcass.species)
	if not _advance("carcass:%d" % carcass_id, minutes, float(data.minutes)):
		return false
	if int(data.meat) > 0:
		drop("frischfleisch", int(data.meat), carcass.x + 1.0, carcass.z)
	if data.has("pelt"):
		drop(data.pelt, 1, carcass.x - 1.0, carcass.z)
		var reward := predators.bounty(carcass.species, year())
		if reward > 0.0:
			pay("praemie", reward)
			changed.emit("bounty", carcass_id)
	else:
		drop("haut", int(data.hide), carcass.x - 1.0, carcass.z)
	carcasses.erase(carcass_id)
	changed.emit("carcass", carcass_id)
	return true


func carcass_share(carcass_id: int) -> float:
	if not carcasses.has(carcass_id):
		return 0.0
	var data := beast(carcasses[carcass_id].species)
	return clampf(progress.get("carcass:%d" % carcass_id, 0.0) / float(data.minutes), 0.0, 1.0)


func _spoil_carcasses() -> void:
	var limit := CARCASS_DAYS_WINTER if season() == 3 else CARCASS_DAYS
	for carcass_id: int in carcasses.keys():
		if day - carcasses[carcass_id].day > limit:
			carcasses.erase(carcass_id)
			progress.erase("carcass:%d" % carcass_id)
			changed.emit("carcass", carcass_id)


# --- pferd ---

func can_groom() -> bool:
	return horse.groomed_day != day


## striegeln, einmal am tag. gibt zurück, ob es gerade fertig wurde.
func groom(minutes: float) -> bool:
	if not can_groom() or not _advance("horse", minutes, float(horse.data.groom_minutes)):
		return false
	horse.groomed_day = day
	horse.change_trust(float(horse.data.groom_trust))
	return true


func groom_share() -> float:
	return clampf(progress.get("horse", 0.0) / float(horse.data.groom_minutes), 0.0, 1.0)


## eine einheit heu aus der hand. satt und heute schon gefüttert: es nimmt nichts.
func feed_horse() -> bool:
	if inventory.count("heu") == 0 or (horse.food >= 100.0 and horse.fed_day == day):
		return false
	inventory.remove("heu", 1)
	horse.food = 100.0
	if horse.fed_day != day:
		horse.fed_day = day
		horse.change_trust(float(horse.data.feed_trust))
	changed.emit("inventory", 0)
	return true


## winterfutter: erst die satteltaschen, dann eine eigene koppel in der nähe.
func _hay_for_horse() -> bool:
	if horse.bags.remove("heu", 1) > 0:
		return true
	for site: Site in _own_sites():
		if not site.herd.is_empty() and site.position.distance_to(horse.position) <= float(horse.data.hay_distance):
			if site.output.remove("heu", 1) > 0 or site.input.remove("heu", 1) > 0:
				return true
	return false


# --- arbeit ---

func work_share(key: String, job_id: String) -> float:
	return clampf(progress.get(key, 0.0) / float(catalog.jobs[job_id].minutes), 0.0, 1.0)


func sync_loadout() -> void:
	inventory.sync_slots()


## hat die figur dieses werkzeug in der hand? ohne werkzeug ("") geht jede arbeit.
func holding(tool: String) -> bool:
	return tool == "" or loadout.held() == tool


func tool_ok(tool: String) -> bool:
	return tool == "" or tools.get(tool, 0.0) > 0.0


func _wear(tool: String) -> void:
	if tools.has(tool):
		tools[tool] = maxf(tools[tool] - TOOL_WEAR, 0.0)


func _advance(key: String, minutes: float, needed: float) -> bool:
	progress[key] = progress.get(key, 0.0) + minutes
	if progress[key] < needed - 0.001:
		return false
	progress.erase(key)
	return true


## `wear` ist falsch, wenn jemand sein eigenes werkzeug mitbringt.
func _job(key: String, job_id: String, minutes: float, wear: bool = true) -> bool:
	var job: Dictionary = catalog.jobs[job_id]
	if (wear and not tool_ok(job.tool)) or not _advance(key, minutes, float(job.minutes)):
		return false
	if wear:
		_wear(job.tool)
	return true


# --- bäume, felsen, liegende waren ---

func is_felled(tree_id: int) -> bool:
	return felled.has(tree_id)


## ein gefällter baum braucht vier jahreszeiten, bis er wieder ein baum ist.
func regrow_days() -> int:
	return 4 * catalog.days_per_season


## wie weit der baum ist: 1 = steht, 0 = stumpf. `day_fraction` ist der schon
## vergangene teil des heutigen tages. unter einem gebäude wächst nichts.
func regrowth(tree_id: int, day_fraction: float = 0.0) -> float:
	if not felled.has(tree_id):
		return 1.0
	if _covered(trees[tree_id]):
		return 0.0
	return clampf((day + day_fraction - felled[tree_id]) / float(regrow_days()), 0.0, 1.0)


func fell(tree_id: int, minutes: float, wear: bool = true) -> bool:
	if tree_id < 0 or tree_id >= trees.size() or is_felled(tree_id):
		return false
	if not _job("tree:%d" % tree_id, "faellen", minutes, wear):
		return false
	felled[tree_id] = day
	var at: Vector2 = trees[tree_id]
	var amount: int = catalog.jobs.faellen.outputs.stamm
	for i in amount:
		drop("stamm", 1, at.x + 1.1 + i * 0.9, at.y + 0.3)
	changed.emit("tree", tree_id)
	return true


func stones_left(rock_id: int) -> int:
	return STONES_PER_ROCK - rock_taken.get(rock_id, 0)


func gather(rock_id: int, minutes: float) -> bool:
	if rock_id < 0 or rock_id >= rocks.size() or stones_left(rock_id) <= 0:
		return false
	if not _job("rock:%d" % rock_id, "stein_sammeln", minutes):
		return false
	rock_taken[rock_id] = rock_taken.get(rock_id, 0) + 1
	if inventory.add("stein", 1) == 0:
		var at: Vector2 = rocks[rock_id]
		drop("stein", 1, at.x + 1.2, at.y)
	changed.emit("rock", rock_id)
	changed.emit("inventory", 0)
	return true


# --- draußen im tal ---

## kommen die bewohner dorthin?
static func is_near(at: Vector2) -> bool:
	return absf(at.x) <= Placement.EDGE and absf(at.y) <= Placement.EDGE


## gebäude in reichweite der bewohner. was weiter draußen steht, gehört nur dir.
func near_sites() -> Array:
	var stamp := Vector2i(sites.size(), next_id)
	if stamp != _near_stamp:
		_near_stamp = stamp
		_near_cache = sites.values().filter(func(s: Site) -> bool: return is_near(s.position))
	return _near_cache


func wagon_here() -> bool:
	return not wagon_away and is_near(wagon_position)


## wo sich die leute ohne lagerfeuer treffen und der händler hält.
func wagon_camp() -> Vector2:
	return wagon_position if is_near(wagon_position) else home_camp


## wie weit ein baum draußen ist: 1 = steht, 0 = stumpf (wie `regrowth`).
func wild_growth(key: String, day_fraction: float = 0.0) -> float:
	if not wild_felled.has(key):
		return 1.0
	var entry: Dictionary = wild_felled[key]
	if _covered(Vector2(entry.x, entry.z)):
		return 0.0
	return clampf((day + day_fraction - int(entry.day)) / float(regrow_days()), 0.0, 1.0)


func fell_wild(key: String, at: Vector2, minutes: float) -> bool:
	if wild_felled.has(key) or not _job("wildtree:" + key, "faellen", minutes):
		return false
	wild_felled[key] = {"day": day, "x": at.x, "z": at.y}
	for i in int(catalog.jobs.faellen.outputs.stamm):
		drop("stamm", 1, at.x + 1.1 + i * 0.9, at.y + 0.3)
	wild_changed.emit(key)
	return true


func wild_stones_left(key: String) -> int:
	return STONES_PER_ROCK - int(wild_rock_taken.get(key, 0))


func gather_wild(key: String, at: Vector2, minutes: float) -> bool:
	if wild_stones_left(key) <= 0 or not _job("wildrock:" + key, "stein_sammeln", minutes):
		return false
	wild_rock_taken[key] = int(wild_rock_taken.get(key, 0)) + 1
	if inventory.add("stein", 1) == 0:
		drop("stein", 1, at.x + 1.6, at.y)
	wild_changed.emit(key)
	changed.emit("inventory", 0)
	return true


func saw(item_id: int, minutes: float) -> bool:
	if not items.has(item_id) or items[item_id].good != "stamm":
		return false
	if not _job("item:%d" % item_id, "saegen", minutes):
		return false
	var at := Vector2(items[item_id].x, items[item_id].z)
	_take_item(item_id, 1)
	var outputs: Dictionary = catalog.jobs.saegen.outputs
	for good: String in outputs:
		drop(good, int(outputs[good]), at.x, at.y)
	return true


## legt waren auf den boden; gleiche waren an derselben stelle werden ein stapel.
func drop(good: String, amount: int, x: float, z: float) -> int:
	for id: int in items:
		var item: Dictionary = items[id]
		if item.good == good and Vector2(item.x, item.z).distance_to(Vector2(x, z)) < 0.6:
			item.count += amount
			changed.emit("item", id)
			return id
	var id := next_id
	next_id += 1
	items[id] = {"good": good, "count": amount, "x": x, "z": z}
	changed.emit("item", id)
	return id


func pick_up(item_id: int) -> int:
	if not items.has(item_id):
		return 0
	var taken := inventory.add(items[item_id].good, items[item_id].count)
	if taken > 0:
		_take_item(item_id, taken)
		changed.emit("inventory", 0)
	return taken


func put_down(good: String, x: float, z: float, limit: int = -1) -> int:
	var amount := inventory.remove(good, inventory.count(good) if limit < 0 else limit)
	if amount > 0:
		drop(good, amount, x, z)
		changed.emit("inventory", 0)
	return amount


## jemand anderes nimmt liegende waren an sich.
func take_item(item_id: int, amount: int) -> int:
	if not items.has(item_id):
		return 0
	var taken := mini(amount, items[item_id].count)
	if taken > 0:
		_take_item(item_id, taken)
	return taken


func _take_item(item_id: int, amount: int) -> void:
	items[item_id].count -= amount
	if items[item_id].count <= 0:
		items.erase(item_id)
		progress.erase("item:%d" % item_id)
	changed.emit("item", item_id)


# --- bauen ---

func placement_problem(building_id: String, x: float, z: float, yaw: float) -> String:
	var size := _size(building_id)
	var center := Vector2(x, z)
	var building: Dictionary = catalog.buildings[building_id]
	var problem := Placement.ground_problem(size, center, yaw, height_at, water_at, float(building.get("max_slope", Placement.MAX_HEIGHT_DIFFERENCE)))
	if problem != "":
		return problem
	for i in trees.size():
		if not is_felled(i) and Placement.contains(size, center, yaw, trees[i], Placement.CLEARANCE):
			return "PLACE_TREE"
	for i in rocks.size():
		if stones_left(i) > 0 and Placement.contains(size, center, yaw, rocks[i], Placement.CLEARANCE):
			return "PLACE_ROCK"
	if building.get("plot", false) and not is_near(center):
		return "PLACE_ONLY_HOME"
	var around := size.length() / 2.0 + 1.0
	for tree: Dictionary in wild_trees_near.call(center, around):
		if not wild_felled.has(tree.key) and Placement.contains(size, center, yaw, tree.at, Placement.CLEARANCE):
			return "PLACE_TREE"
	for rock: Dictionary in wild_rocks_near.call(center, around):
		if wild_stones_left(rock.key) > 0 and Placement.contains(size, center, yaw, rock.at, Placement.CLEARANCE + 0.6):
			return "PLACE_ROCK"
	var mine := Placement.corners(size, center, yaw)
	for site: Site in sites.values():
		if Placement.overlaps(mine, Placement.corners(_size(site.building), site.position, site.yaw)):
			return "PLACE_OCCUPIED"
	if Placement.contains(size, center, yaw, wagon_position, 1.8):
		return "PLACE_OCCUPIED"
	if building.get("near", "") == "rock" and not _rock_within(center, float(building.near_distance)):
		return "PLACE_NEEDS_ROCK"
	if building.get("near", "") == "gold" and Placer.field_at(self, center) < 0:
		return "PLACE_NEEDS_GOLD"
	if building.get("pen", false) and not livestock.herd_sites(self).any(func(s: Site) -> bool: return s.position.distance_to(center) <= float(predators.data.pen_distance)):
		return "PLACE_NEEDS_HERD"
	return ""


func _rock_within(center: Vector2, distance: float) -> bool:
	for i in rocks.size():
		if stones_left(i) > 0 and center.distance_to(rocks[i]) <= distance:
			return true
	for rock: Dictionary in wild_rocks_near.call(center, distance):
		if wild_stones_left(rock.key) > 0 and center.distance_to(rock.at) <= distance:
			return true
	return false


func _size(building_id: String) -> Vector2:
	var size: Array = catalog.buildings[building_id].size
	return Vector2(size[0], size[1])


func start_site(building_id: String, x: float, z: float, yaw: float) -> int:
	var id := next_id
	next_id += 1
	sites[id] = Site.new(id, building_id, Vector2(x, z), yaw, catalog.buildings[building_id].parts)
	if catalog.buildings[building_id].get("plot", false):
		sites[id].business = {"offer": "pacht"}
	# was keine teile hat (feld), ist sofort fertig
	if sites[id].complete():
		_equip(sites[id])
	changed.emit("site", id)
	return id


## aus einem grundstück wird die baustelle eines betriebs.
func convert_site(site_id: int, building_id: String, business: Dictionary) -> void:
	var site: Site = sites[site_id]
	site.building = building_id
	site.parts = catalog.buildings[building_id].parts
	site.placed = {}
	site.business = business
	changed.emit("site", site_id)


## gehört der betrieb jemand anderem? dann finger weg.
## gehört einem bewohner, der auf anteil für dich arbeitet (mühle, bäckerei, schmiede, schreinerei)?
func is_custom(site_id: int) -> bool:
	return is_private(site_id) and float(catalog.buildings[sites[site_id].building].get("toll", 0.0)) > 0.0


func is_private(site_id: int) -> bool:
	return sites.has(site_id) and sites[site_id].business.has("owner")


func _own_sites() -> Array:
	return near_sites().filter(func(s: Site) -> bool: return not s.business.has("owner"))


func part_good(site_id: int, part: int) -> String:
	return sites[site_id].parts[part].good


func part_share(site_id: int, part: int) -> float:
	return clampf(progress.get("part:%d:%d" % [site_id, part], 0.0) / catalog.minutes_per_part(sites[site_id].building), 0.0, 1.0)


## setzt ein teil fest. das material muss in den händen oder auf der schulter sein.
func build(site_id: int, part: int, minutes: float) -> bool:
	if not sites.has(site_id) or is_private(site_id):
		return false
	var site: Site = sites[site_id]
	if not part in site.available() or not tool_ok("hammer"):
		return false
	var good: String = site.parts[part].good
	if inventory.count(good) < 1:
		return false
	if not _advance("part:%d:%d" % [site_id, part], minutes, catalog.minutes_per_part(site.building)):
		return false
	inventory.remove(good, 1)
	note_use(good, 1)
	_wear("hammer")
	_set_part(site, part)
	changed.emit("inventory", 0)
	return true


## bewohner bauen mit dem material vom stapel und eigenem werkzeug.
func build_from_pile(site_id: int, part: int, minutes: float) -> bool:
	if not sites.has(site_id):
		return false
	var site: Site = sites[site_id]
	if not part in site.available():
		return false
	var good: String = site.parts[part].good
	if site.pile.get(good, 0) < 1:
		return false
	if not _advance("part:%d:%d" % [site_id, part], minutes, catalog.minutes_per_part(site.building)):
		return false
	site.pile[good] -= 1
	if site.pile[good] == 0:
		site.pile.erase(good)
	note_use(good, 1)
	_set_part(site, part)
	return true


func _set_part(site: Site, part: int) -> void:
	site.placed[part] = true
	if site.complete():
		_finish(site)
	changed.emit("site", site.id)


func finish_site(site_id: int) -> void:
	var site: Site = sites[site_id]
	for part in site.parts.size():
		site.placed[part] = true
	_finish(site)
	changed.emit("site", site_id)


## lager und stapel eines fertigen gebäudes anlegen.
func _equip(site: Site) -> void:
	var building: Dictionary = catalog.buildings[site.building]
	if building.has("storage_kg"):
		site.storage = Storage.new(catalog.goods, float(building.storage_kg), int(building.get("storage_slots", 0)))
	if building.has("chest_kg"):
		site.chest = Storage.new(catalog.goods, float(building.chest_kg), int(building.get("chest_slots", 0)))
	if building.has("station") or building.get("field", false):
		# die grenze eines betriebs zählt in stück, nicht in kilo
		site.input = Storage.new(catalog.goods, 1000000.0)
		site.output = Storage.new(catalog.goods, 1000000.0)
	if building.get("field", false) and site.field.is_empty():
		site.field = Farming.fresh()
	if building.get("herd", false) and site.herd.is_empty():
		site.herd = Livestock.fresh()
		if is_private(site.id):
			livestock.stock_start(self, site.id)


func _finish(site: Site) -> void:
	_equip(site)
	# was noch auf dem stapel liegt, bleibt neben dem haus liegen
	_spill_pile(site)


func _spill_pile(site: Site) -> void:
	var beside := Placement.to_world(Vector2(_size(site.building).x / 2.0 + 0.9, 0.0), site.position, site.yaw)
	var offset := 0.0
	for good: String in site.pile:
		drop(good, site.pile[good], beside.x, beside.y + offset)
		offset += 0.8
	site.pile = {}


func take_down(site_id: int, part: int) -> bool:
	if not sites.has(site_id) or is_private(site_id) or not part in sites[site_id].removable():
		return false
	var site: Site = sites[site_id]
	if inventory.add(site.parts[part].good, 1) == 0:
		return false
	site.placed.erase(part)
	changed.emit("site", site_id)
	changed.emit("inventory", 0)
	return true


## legt passendes material aus den händen auf den stapel an der baustelle.
func deliver(site_id: int) -> int:
	if is_private(site_id):
		return 0
	var site: Site = sites[site_id]
	var moved := 0
	var missing := site.missing()
	for good: String in missing:
		var amount := inventory.remove(good, missing[good])
		if amount > 0:
			site.pile[good] = site.pile.get(good, 0) + amount
			moved += amount
	if moved > 0:
		changed.emit("site", site_id)
		changed.emit("inventory", 0)
	return moved


func add_to_pile(site_id: int, good: String, amount: int) -> void:
	sites[site_id].pile[good] = sites[site_id].pile.get(good, 0) + amount
	changed.emit("site", site_id)


func take_from_pile(site_id: int, good: String) -> int:
	if is_private(site_id):
		return 0
	var site: Site = sites[site_id]
	var taken := inventory.add(good, site.pile.get(good, 0))
	if taken > 0:
		site.pile[good] -= taken
		if site.pile[good] == 0:
			site.pile.erase(good)
		changed.emit("site", site_id)
		changed.emit("inventory", 0)
	return taken


## einen leeren bauplatz wieder aufheben.
func abandon(site_id: int) -> bool:
	if not sites.has(site_id) or is_private(site_id) or not sites[site_id].placed.is_empty():
		return false
	_spill_pile(sites[site_id])
	sites.erase(site_id)
	changed.emit("site", site_id)
	return true


## ein gebäude verschwindet (abgebrannt oder eingestürzt), ohne etwas zurückzulassen.
func remove_site(site_id: int) -> void:
	sites.erase(site_id)
	marks.erase(site_id)
	for key: String in progress.keys():
		if key == "station:%d" % site_id or key == "mend:%d" % site_id:
			progress.erase(key)
	hearth.erase(site_id)
	changed.emit("site", site_id)


## heil genug zum wohnen und arbeiten?
func usable(site: Site) -> bool:
	return site.complete() and site.condition >= Upkeep.UNSAFE and site.burning <= 0.0


## alles, was gerade brennt.
func burning() -> Array:
	return sites.values().filter(func(s: Site) -> bool: return s.burning > 0.0)


func has_fire() -> bool:
	for site: Site in sites.values():
		if site.burning > 0.0:
			return true
	return false


## ein eimer wasser auf das feuer.
func throw_bucket(site_id: int) -> bool:
	if not bucket or not sites.has(site_id) or sites[site_id].burning <= 0.0:
		return false
	bucket = false
	buckets_thrown += 1
	fire_alarm = fire_alarm or is_near(sites[site_id].position)
	sites[site_id].burning -= Blaze.BUCKET
	if sites[site_id].burning < Blaze.OUT:
		Blaze.put_out(self, sites[site_id])
	return true


## ausbessern mit dem hammer und einem stück baustoff aus den händen.
func mend(site_id: int, minutes: float) -> bool:
	if not sites.has(site_id) or is_private(site_id):
		return false
	var good := Upkeep.good_for(sites[site_id])
	if inventory.count(good) < 1 or not tool_ok("hammer") or not _mend(sites[site_id], minutes):
		return false
	inventory.remove(good, 1)
	_wear("hammer")
	changed.emit("inventory", 0)
	return true


## bewohner nehmen den baustoff, der am haus bereitliegt.
func mend_from_pile(site_id: int, minutes: float) -> bool:
	var site: Site = sites[site_id]
	var good := Upkeep.good_for(site)
	if site.pile.get(good, 0) < 1 or not _mend(site, minutes):
		return false
	site.pile[good] -= 1
	if site.pile[good] <= 0:
		site.pile.erase(good)
	return true


func _mend(site: Site, minutes: float) -> bool:
	if not Upkeep.ages(site) or site.condition >= 100.0 or site.burning > 0.0:
		return false
	if not _advance("mend:%d" % site.id, minutes, catalog.minutes_per_part(site.building)):
		return false
	note_use(Upkeep.good_for(site), 1)
	Upkeep.wear(self, site, -Upkeep.gain(site))
	return true


func mend_share(site_id: int) -> float:
	return clampf(progress.get("mend:%d" % site_id, 0.0) / catalog.minutes_per_part(sites[site_id].building), 0.0, 1.0)


# --- lager ---

func storage_of(site_id: int) -> Storage:
	return sites[site_id].storage if sites.has(site_id) else null


func chest_of(site_id: int) -> Storage:
	return sites[site_id].chest if sites.has(site_id) else null


func store(storage: Storage, good: String, amount: int) -> int:
	var moved := storage.add(good, mini(amount, inventory.count(good)))
	inventory.remove(good, moved)
	if moved > 0:
		changed.emit("inventory", 0)
	return moved


func withdraw(storage: Storage, good: String, amount: int) -> int:
	var moved := inventory.add(good, mini(amount, storage.count(good)))
	storage.remove(good, moved)
	if moved > 0:
		changed.emit("inventory", 0)
	return moved


# --- betriebe ---

## die angaben eines fertigen betriebs, sonst leer.
func station(site_id: int) -> Dictionary:
	if not sites.has(site_id) or sites[site_id].input == null:
		return {}
	return catalog.buildings[sites[site_id].building].get("station", {})


## das rezept, nach dem gerade gearbeitet wird: das gewählte, oder ein anderes,
## wenn vom gewählten schon genug da ist.
func recipe(site_id: int) -> Dictionary:
	var data := station(site_id)
	if data.is_empty():
		return {}
	var chosen: Dictionary = data.recipes[0]
	for entry: Dictionary in data.recipes:
		if entry.job == sites[site_id].recipe:
			chosen = entry
	# ein betrieb mit herde, in dem ein bewohner arbeitet, nimmt den nächsten auftrag, der geht
	if is_private(site_id) and livestock.blocked(self, site_id, chosen.job):
		for entry: Dictionary in data.recipes:
			if not livestock.blocked(self, site_id, entry.job):
				return entry
	# deine vorratsziele gelten nicht für fremde betriebe
	if _goal_reached(chosen.job) and not is_private(site_id):
		for entry: Dictionary in data.recipes:
			if not _goal_reached(entry.job):
				return entry
	return chosen


func set_recipe(site_id: int, job_id: String) -> void:
	sites[site_id].recipe = job_id
	progress.erase("station:%d" % site_id)
	changed.emit("station", site_id)


## ruht der betrieb, weil das vorratsziel erreicht ist?
func paused(site_id: int) -> bool:
	var active := recipe(site_id)
	if Placer.halted(self, site_id) or (not active.is_empty() and livestock.blocked(self, site_id, active.job)):
		return true
	return not active.is_empty() and not is_private(site_id) and _goal_reached(active.job)


func _goal_reached(job_id: String) -> bool:
	var made: Dictionary = catalog.jobs[job_id].outputs
	return not made.is_empty() and made.keys().all(func(good: String) -> bool: return target_reached(good))


func set_target(good: String, amount: int) -> void:
	if amount > 0:
		targets[good] = amount
	else:
		targets.erase(good)


## ohne eigenes ziel wird brot nur für einen tag gebacken, sonst verdirbt die ernte.
func target_reached(good: String) -> bool:
	if targets.has(good):
		return stock(good) >= int(targets[good])
	var data: Dictionary = catalog.goods[good]
	if not data.get("on_demand", false):
		return false
	var eaters: int = eaters_count.call() if eaters_count.is_valid() else 0
	return stock(good) >= maxi(ceili(eaters / float(data.ne)), 1)


## vorrat: lager, fertiges in betrieben und was herumliegt.
func stock(good: String) -> int:
	var total := 0
	for site: Site in _own_sites():
		if site.storage != null:
			total += site.storage.count(good)
		if site.output != null:
			total += site.output.count(good)
	for item: Dictionary in items.values():
		if item.good == good and is_near(Vector2(item.x, item.z)):
			total += item.count
	return total


func station_inputs(site_id: int) -> Dictionary:
	if sites.has(site_id) and not sites[site_id].field.is_empty():
		return Farming.inputs(self, site_id)
	var active := recipe(site_id)
	return {} if active.is_empty() else catalog.jobs[active.job].get("inputs", {})


func input_max(site_id: int) -> int:
	if not sites[site_id].field.is_empty():
		return 1
	return int(station(site_id).get("input_max", 0))


func station_ready(site_id: int) -> bool:
	var active := recipe(site_id)
	if active.is_empty() or not usable(sites[site_id]) or Placer.halted(self, site_id) or livestock.blocked(self, site_id, active.job):
		return false
	var site: Site = sites[site_id]
	var needed := station_inputs(site_id)
	for good: String in needed:
		if site.input.count(good) < int(needed[good]):
			return false
	var made: Dictionary = catalog.jobs[active.job].outputs
	for good: String in made:
		if site.output.count(good) + int(made[good]) > int(station(site_id).output_max):
			return false
	return true


func station_share(site_id: int) -> float:
	return clampf(progress.get("station:%d" % site_id, 0.0) / float(recipe(site_id).minutes), 0.0, 1.0)


func produce(site_id: int, minutes: float) -> bool:
	if not station_ready(site_id):
		return false
	var active := recipe(site_id)
	# am goldfund zählt die ausbeute: wasser und restgold bestimmen, wie schnell eine unze fertig wird
	if sites[site_id].condition < Upkeep.SHABBY:
		minutes *= Upkeep.SHABBY_SPEED
	var bound := Placer.bound(self, site_id)
	if bound:
		minutes *= Placer.factor(self, site_id)
	if not _advance("station:%d" % site_id, minutes, float(active.minutes)):
		return false
	var site: Site = sites[site_id]
	var needed := station_inputs(site_id)
	for good: String in needed:
		site.input.remove(good, int(needed[good]))
		note_use(good, int(needed[good]))
	var made: Dictionary = catalog.jobs[active.job].outputs
	for good: String in made:
		site.output.add(good, int(made[good]))
	if bound:
		Placer.record(self, site_id, int(made.get("goldstaub", 0)))
	livestock.apply(self, site_id, active.job)
	changed.emit("station", site_id)
	return true


## legt rohstoffe aus den händen in den betrieb oder saatgut aufs feld.
func supply(site_id: int) -> int:
	if not sites.has(site_id) or is_private(site_id) or sites[site_id].input == null:
		return 0
	var moved := 0
	for good: String in station_inputs(site_id):
		var free: int = input_max(site_id) - sites[site_id].input.count(good)
		var amount := inventory.remove(good, mini(free, inventory.count(good)))
		sites[site_id].input.add(good, amount)
		moved += amount
	if moved > 0:
		changed.emit("station", site_id)
		changed.emit("inventory", 0)
	return moved


## legt heu aus den händen in den betrieb, damit die herde im winter zu fressen hat.
func put_hay(site_id: int) -> int:
	if not sites.has(site_id) or sites[site_id].herd.is_empty() or sites[site_id].input == null:
		return 0
	var amount := inventory.remove("heu", inventory.count("heu"))
	sites[site_id].input.add("heu", amount)
	if amount > 0:
		changed.emit("station", site_id)
		changed.emit("inventory", 0)
	return amount


## nimmt fertige waren mit, so viel die hände fassen.
func collect(site_id: int) -> int:
	if is_private(site_id):
		return 0
	var output: Storage = sites[site_id].output
	var moved := 0
	for good: String in output.counts.keys():
		var amount := inventory.add(good, output.count(good))
		output.remove(good, amount)
		moved += amount
	if moved > 0:
		changed.emit("station", site_id)
		changed.emit("inventory", 0)
	return moved


## nimmt einen stamm zum heizen: erst aus lagern und ausgängen, dann vom boden in der mitte.
func burn_log() -> bool:
	for site: Site in near_sites():
		if site.business.has("owner"):
			continue
		for stored: Storage in [site.storage, site.output]:
			if stored != null and stored.remove("stamm", 1) > 0:
				changed.emit("station", site.id)
				return true
	for id: int in items:
		if items[id].good == "stamm" and is_near(Vector2(items[id].x, items[id].z)):
			return take_item(id, 1) > 0
	return false


# --- felder ---

func field_task(site_id: int) -> String:
	return Farming.task(self, site_id)


func work_field(site_id: int, minutes: float, wear: bool = true) -> bool:
	return Farming.work(self, site_id, minutes, wear)


func field_share(site_id: int) -> float:
	var task := field_task(site_id)
	return 0.0 if task == "" else work_share("field:%d" % site_id, task)


func season() -> int:
	return (day / catalog.days_per_season) % 4


## ein leeres feld wieder aufheben; was darin liegt, bleibt am boden.
func remove_field(site_id: int) -> void:
	if not sites.has(site_id) or sites[site_id].field.is_empty():
		return
	var site: Site = sites[site_id]
	var offset := 0.0
	for stored: Storage in [site.input, site.output]:
		for good: String in stored.counts:
			drop(good, stored.count(good), site.position.x + offset, site.position.y)
			offset += 0.8
	sites.erase(site_id)
	progress.erase("field:%d" % site_id)
	changed.emit("site", site_id)


# --- essen und werkzeug ---

## liegt in lagern oder betrieben etwas zu essen?
func has_meal() -> bool:
	for site: Site in _own_sites():
		for stored: Storage in [site.storage, site.output]:
			if stored != null and ["brot", "gemuese", "verpflegung"].any(func(good: String) -> bool: return stored.count(good) > 0):
				return true
	return false


## eine mahlzeit aus lagern und betrieben, nie vom wagen. gegessen wird,
## was zuerst verdirbt.
func take_meal() -> String:
	return _take_food(_own_sites(), INF).good


## eine mahlzeit im laden, wenn das geld dafür reicht: {"good", "price"}.
## das geld geht an den, dem der laden gehört.
func buy_meal(budget: float) -> Dictionary:
	return _take_food(near_sites().filter(is_shop), budget, true)


## eine ware aus dem laden, wenn das geld dafür reicht und sie da ist: der preis oder -1.
## das geld geht an den, dem der laden gehört, sonst in deine kasse.
func buy_good(good: String, budget: float) -> float:
	var best_site: Site = null
	var best_price := INF
	for site: Site in near_sites():
		if not is_shop(site) or site.storage == null or site.storage.count(good) == 0 or catalog.buildings[site.building].has("pour"):
			continue
		var asked := _meal_price(site, good)
		if asked <= budget and asked < best_price:
			best_site = site
			best_price = asked
	if best_site == null:
		return -1.0
	best_site.storage.remove(good, 1)
	if best_site.business.has("owner"):
		best_site.business.cash = Economy.cents(best_site.business.cash + best_price)
	else:
		pay("laden", best_price)
	note_use(good, 1)
	changed.emit("site", best_site.id)
	return best_price


func is_shop(site: Site) -> bool:
	return site.complete() and catalog.buildings[site.building].get("shop", false)


func _take_food(places: Array, budget: float, sold: bool = false) -> Dictionary:
	var best_good := ""
	var best_key := ""
	var best_site: Site = null
	var best_store: Storage = null
	var best_left := INF
	for good: String in ["brot", "gemuese", "verpflegung"]:
		for site: Site in places:
			if sold and budget < _meal_price(site, good):
				continue
			for entry: Array in [["store", site.storage], ["out", site.output]]:
				var stored: Storage = entry[1]
				if stored == null or stored.count(good) == 0:
					continue
				var key := "%s:%d:%s" % [entry[0], site.id, good]
				var days: float = catalog.goods[good].get("spoils", 0)
				var left: float = INF if days <= 0.0 else (rot[key][0][1] if rot.has(key) else days)
				if best_good == "" or left < best_left:
					best_good = good
					best_key = key
					best_site = site
					best_store = stored
					best_left = left
	if best_good == "":
		return {"good": "", "price": 0.0}
	var paid := _meal_price(best_site, best_good)
	if sold:
		if best_site.business.has("owner"):
			best_site.business.cash = Economy.cents(best_site.business.cash + paid)
		else:
			pay("laden", paid)
	best_store.remove(best_good, 1)
	note_use(best_good, 1)
	if rot.has(best_key):
		_take_oldest(rot[best_key], 1)
		if rot[best_key].is_empty():
			rot.erase(best_key)
	changed.emit("station", best_site.id)
	return {"good": best_good, "price": paid}


func _meal_price(site: Site, good: String) -> float:
	var markup := float(catalog.business.shop_markup) if site.business.has("owner") else 1.0
	return Economy.cents(price(good) * markup)


## ein neues werkzeug ersetzt das schlechteste. gibt dessen namen zurück oder "".
func repair() -> String:
	var worst := ""
	for tool: String in tools:
		if tools[tool] < 100.0 and (worst == "" or tools[tool] < tools[worst]):
			worst = tool
	if worst == "" or inventory.remove("werkzeug", 1) == 0:
		return ""
	tools[worst] = 100.0
	changed.emit("inventory", 0)
	return worst


func set_in_use(site_id: int, in_use: bool) -> void:
	if sites.has(site_id) and sites[site_id].in_use != in_use:
		sites[site_id].in_use = in_use
		changed.emit("cart", site_id)


func accepts(site_id: int, good: String) -> bool:
	if not sites.has(site_id) or sites[site_id].storage == null or sites[site_id].refused.has(good):
		return false
	var sells: Array = catalog.buildings[sites[site_id].building].get("sells", [])
	return sells.is_empty() or good in sells


func set_accept(site_id: int, good: String, accept: bool) -> void:
	if accept:
		sites[site_id].refused.erase(good)
	else:
		sites[site_id].refused[good] = true


# --- geld und handel ---

func year() -> int:
	return catalog.start_year + day / catalog.days_per_year


## preisstand gegenüber 1865. nach dem letzten jahr der tabelle bleibt er stehen.
func price_index() -> float:
	if catalog.price_index.is_empty():
		return 1.0
	return _of_year(catalog.price_index, year()) / _of_year(catalog.price_index, catalog.start_year)


## tabellen je jahr; nach dem letzten eintrag bleibt der wert stehen.
func _of_year(table: Dictionary, which: int) -> float:
	return float(table[str(mini(which, catalog.start_year + table.size() - 1))])


## ein betrag von 1865 im geld von heute, auf cent.
func indexed(amount: float) -> float:
	return Economy.cents(amount * price_index())


## tagelohn für ungelernte, historisch: er fiel weniger als die preise.
func wage() -> float:
	return 0.0 if catalog.daily_wage.is_empty() else _of_year(catalog.daily_wage, year())


## lohn für einen auftrag: bergleute im goldfeld bekommen mehr als den tagelohn der ostküste.
## raymond 1870: in montana 3 bis 7 $ je tag; die gewerkschaft in virginia city forderte 1866 vier dollar.
## faktor 2,7 = 4,00 $ bei 1,48 $ tagelohn, und er folgt der lohnreihe mit.
func wage_for(order: String) -> float:
	return Economy.cents(wage() * float(catalog.wage_factor.get(order, 1.0)))


func pay(kind: String, amount: float) -> void:
	money = Economy.cents(money + amount)
	ledger.today[kind] = Economy.cents(ledger.today.get(kind, 0.0) + amount)


func price(good: String) -> float:
	return prices.get(good, Economy.base(self, good))


func note_use(good: String, amount: int) -> void:
	var days: Array = used.get(good, [0.0])
	days[days.size() - 1] += amount
	used[good] = days


func sell_price(good: String) -> float:
	return Economy.sell_price(self, good)


func buy_price(good: String) -> float:
	return Economy.buy_price(self, good)


## verkauft aus dem wagen und kauft hinein. gibt "" oder den textschlüssel des problems zurück.
func trade(sell: Dictionary, buy: Dictionary, from_merchant: bool = false) -> String:
	return Economy.trade(self, sell, buy, from_merchant)


func set_wagon_load(good: String, on: bool) -> void:
	if on:
		wagon_load[good] = true
	else:
		wagon_load.erase(good)


## elf leute, ein brunnen und drei blockhütten (design 11).
func is_settlement() -> bool:
	var finished := {}
	for site: Site in sites.values():
		if site.complete():
			finished[site.building] = finished.get(site.building, 0) + 1
	var people: int = eaters_count.call() if eaters_count.is_valid() else 0
	return people >= 11 and finished.get("brunnen", 0) >= 1 and finished.get("blockhuette", 0) >= 3


func merchant_here(hour: float) -> bool:
	return merchant.get("day", -1) == day and hour >= Economy.MERCHANT_OPENS and hour < Economy.MERCHANT_CLOSES


## wo wie viel von jeder ware ist: {ware: {ort: anzahl}}.
func goods_overview() -> Dictionary:
	var result := {}
	var add := func(place: String, good: String, amount: int) -> void:
		if amount > 0:
			var entry: Dictionary = result.get_or_add(good, {})
			entry[place] = entry.get(place, 0) + amount
	for item: Dictionary in items.values():
		add.call("boden", item.good, item.count)
	for site: Site in _own_sites():
		for entry: Array in [["lager", site.storage], ["kiste", site.chest], ["betrieb", site.input], ["betrieb", site.output]]:
			if entry[1] != null:
				for good: String in entry[1].counts:
					add.call(entry[0], good, entry[1].count(good))
		for good: String in site.pile:
			add.call("baustelle", good, site.pile[good])
	for good: String in inventory.counts:
		add.call("hand", good, inventory.count(good))
	for good: String in wagon_storage.counts:
		add.call("wagen", good, wagon_storage.count(good))
	for good: String in horse.bags.counts:
		add.call("satteltaschen", good, horse.bags.count(good))
	return result


# --- zeit ---

func new_day(day_index: int) -> void:
	# auch übersprungene tage zählen einzeln
	while day < day_index:
		var before := season()
		day += 1
		weather.advance_to(day * 1440.0)
		Economy.new_day(self)
		_spoil()
		if season() != before:
			Farming.on_season(self)
			wildlife.on_season(season())
			livestock.on_season(self, season())
			predators.on_season(season())
		dry_days = 0 if int(weather.yesterday.rain) > 0 else dry_days + 1
		Hardship.new_day(self)
		Upkeep.new_day(self)
		_spoil_carcasses()
		wildlife.new_day(observer)
		livestock.new_day(self)
		predators.new_day(self)
		horse.new_day(season(), _hay_for_horse)
		var coming := day % Economy.MERCHANT_DAYS == 0 and is_settlement() and not Hardship.snowed_in(self)
		merchant = {"day": day, "stock": Economy.MERCHANT_STOCK.duplicate()} if coming else {}
	day = day_index
	for tree_id: int in felled.keys():
		if day - felled[tree_id] < regrow_days() or _covered(trees[tree_id]):
			continue
		felled.erase(tree_id)
		changed.emit("tree", tree_id)
	for key: String in wild_felled.keys():
		if wild_growth(key) >= 1.0:
			wild_felled.erase(key)
			wild_changed.emit(key)


## verderbliches hält seine tage und ist dann weg, ohne dach doppelt so schnell.
## je ort und ware stehen die lieferungen mit restzeit da, die älteste vorne.
func _spoil() -> void:
	_forget_empty_places()
	for id: int in items.keys():
		var item: Dictionary = items[id]
		var lost := _rotten("item:%d" % id, item.good, item.count, 2.0)
		if lost > 0:
			_take_item(id, lost)
	for good: String in wagon_storage.counts.keys():
		wagon_storage.remove(good, _rotten("wagon", good, wagon_storage.count(good), 2.0))
	for good: String in horse.bags.counts.keys():
		horse.bags.remove(good, _rotten("bags", good, horse.bags.count(good), 1.0))
	for good: String in inventory.counts.keys():
		var lost := _rotten("hand", good, inventory.count(good), 1.0)
		if lost > 0:
			inventory.remove(good, lost)
			changed.emit("inventory", 0)
	for site: Site in sites.values():
		var touched := false
		for entry: Array in [["store", site.storage], ["in", site.input], ["out", site.output], ["chest", site.chest]]:
			var stored: Storage = entry[1]
			if stored == null:
				continue
			for good: String in stored.counts.keys():
				var lost := _rotten("%s:%d" % [entry[0], site.id], good, stored.count(good), 1.0)
				stored.remove(good, lost)
				touched = touched or lost > 0
		if touched:
			changed.emit("station", site.id)


## wo nichts mehr liegt, zählt auch das alter nicht weiter: sonst gälte die nächste lieferung als alt.
func _forget_empty_places() -> void:
	var there := {}
	for id: int in items:
		there["item:%d:%s" % [id, items[id].good]] = true
	var places := {"wagon": wagon_storage, "hand": inventory, "bags": horse.bags}
	for site: Site in sites.values():
		for entry: Array in [["store", site.storage], ["in", site.input], ["out", site.output], ["chest", site.chest]]:
			if entry[1] != null:
				places["%s:%d" % [entry[0], site.id]] = entry[1]
	for place: String in places:
		var stored: Storage = places[place]
		for good: String in stored.counts:
			if not stored.emptied.has(good):
				there["%s:%s" % [place, good]] = true
		stored.emptied.clear()
	for key: String in rot.keys():
		if not there.has(key):
			rot.erase(key)


## ein tag vergeht für einen stapel. gibt zurück, wie viel davon verdorben ist.
func _rotten(place: String, good: String, count: int, factor: float) -> int:
	var days: float = catalog.goods[good].get("spoils", 0)
	if days <= 0.0:
		return 0
	# fleisch hält im winter länger (design 9.14)
	var winter_days: float = catalog.goods[good].get("spoils_winter", 0)
	if winter_days > 0.0 and season() == 3:
		factor *= days / winter_days
	var key := "%s:%s" % [place, good]
	var batches: Array = rot.get(key, [])
	var known := 0
	for batch: Array in batches:
		known += batch[0]
	# was seit gestern dazukam, ist frisch; was fehlt, war das älteste
	if count > known:
		batches.append([count - known, days])
	else:
		_take_oldest(batches, known - count)
	var lost := 0
	var left: Array = []
	for batch: Array in batches:
		batch[1] -= factor
		if batch[1] <= 0.001:
			lost += batch[0]
		else:
			left.append(batch)
	if left.is_empty():
		rot.erase(key)
	else:
		rot[key] = left
	return lost


func _take_oldest(batches: Array, amount: int) -> void:
	while amount > 0 and not batches.is_empty():
		var used := mini(amount, batches[0][0])
		batches[0][0] -= used
		amount -= used
		if batches[0][0] == 0:
			batches.remove_at(0)


## das fertige gebäude mit dach über diesem punkt, sonst null.
func roof_over(point: Vector2) -> Site:
	for site: Site in sites.values():
		if catalog.buildings[site.building].get("roof", false) and site.complete() and Placement.contains(_size(site.building), site.position, site.yaw, point, 0.0):
			return site
	return null


func _covered(point: Vector2) -> bool:
	for site: Site in sites.values():
		if Placement.contains(_size(site.building), site.position, site.yaw, point, Placement.CLEARANCE):
			return true
	return false


# --- speichern ---

## anordnung der plätze eines lagers (leer, wenn es keine plätze hat).
func _layout_of(storage: Storage) -> Dictionary:
	if storage == null or storage.layout == null:
		return {}
	storage.sync_slots()
	return storage.layout.to_dict()


func _layouts_of(site: Site) -> Dictionary:
	return {"storage": _layout_of(site.storage), "chest": _layout_of(site.chest)}


func _restore_layout(storage: Storage, data: Dictionary) -> void:
	if storage == null or storage.layout == null:
		return
	if not data.is_empty():
		storage.layout.from_dict(data)
	storage.sync_slots()


func to_dict() -> Dictionary:
	sync_loadout()
	var site_list := []
	for site: Site in sites.values():
		var parts := site.placed.keys()
		parts.sort()
		site_list.append({
			"id": site.id, "building": site.building, "x": site.position.x, "z": site.position.y, "yaw": site.yaw,
			"placed": parts, "pile": site.pile.duplicate(),
			"storage": site.storage.to_dict() if site.storage != null else {},
			"input": site.input.to_dict() if site.input != null else {},
			"output": site.output.to_dict() if site.output != null else {},
			"chest": site.chest.to_dict() if site.chest != null else {},
			"layouts": _layouts_of(site),
			"refused": site.refused.keys(), "condition": site.condition, "burning": site.burning, "recipe": site.recipe, "field": site.field.duplicate(), "herd": site.herd.duplicate(true),
			"business": site.business.duplicate(),
		})
	return {
		"money": money, "tools": tools.duplicate(), "day": day, "next_id": next_id,
		"inventory": inventory.to_dict(), "wagon": wagon_storage.to_dict(), "wagon_slots": _layout_of(wagon_storage),
		"wagon_x": wagon_position.x, "wagon_z": wagon_position.y, "wagon_yaw": wagon_yaw,
		"needs": needs.to_dict(), "felled": _string_keys(felled), "rock_taken": _string_keys(rock_taken),
		"items": _string_keys(items.duplicate(true)), "sites": site_list, "progress": progress.duplicate(),
		"targets": targets.duplicate(), "rot": rot.duplicate(true), "supplies": 1,
		"prices": prices.duplicate(), "used": used.duplicate(true), "ledger": ledger.duplicate(true),
		"market": market.duplicate(), "wagon_load": wagon_load.keys(), "wagon_unload": wagon_unload, "wagon_away": wagon_away, "trip": trip.duplicate(),
		"merchant": merchant.duplicate(true),
		"town": town.duplicate(true), "bank": bank.duplicate(true), "lockout": lockout.duplicate(),
		"gold_left": gold_fields.map(func(field: Dictionary) -> int: return int(field.left)),
		"weather": weather.to_dict(), "wildlife": wildlife.to_dict(), "predators": predators.to_dict(), "horse": horse.to_dict(), "known_places": known_places.duplicate(), "survey": survey.to_text(), "wild_felled": wild_felled.duplicate(true), "wild_rock_taken": wild_rock_taken.duplicate(), "home_camp": [home_camp.x, home_camp.y], "bags_slots": _layout_of(horse.bags), "tended": _string_keys(tended), "hearth": _string_keys(hearth), "dry_days": dry_days, "carcasses": _string_keys(carcasses.duplicate(true)), "rounds": rounds, "loaded": loaded.duplicate(), "loadout": loadout.to_dict(),
	}


## alte spielstände haben keine stadtkasse und keine bank.
func _load_town(saved: Dictionary, saved_bank: Dictionary) -> void:
	town = {"cash": float(saved.get("cash", 0.0)), "rates": {}, "wages": bool(saved.get("wages", true)), "last": {}}
	for kind: String in ["grund", "gewerbe", "kopf"]:
		town.rates[kind] = float(saved.get("rates", {}).get(kind, catalog.town.default[kind]))
		town.last[kind] = float(saved.get("last", {}).get(kind, 0.0))
	bank = {
		"deposit": float(saved_bank.get("deposit", 0.0)), "loan": float(saved_bank.get("loan", 0.0)),
		"rate": float(saved_bank.get("rate", 0.0)), "paid_day": int(saved_bank.get("paid_day", 0)),
		"seized": bool(saved_bank.get("seized", false)), "warned": bool(saved_bank.get("warned", false)),
		"auto": bool(saved_bank.get("auto", false)),
	}


func from_dict(data: Dictionary) -> void:
	money = float(data.money)
	day = int(data.day)
	_load_town(data.get("town", {}), data.get("bank", {}))
	lockout = {}
	for trade: String in data.get("lockout", {}):
		lockout[trade] = int(data.lockout[trade])
	next_id = int(data.next_id)
	for tool: String in data.tools:
		tools[tool] = float(data.tools[tool])
	inventory.from_dict(data.inventory)
	wagon_storage.from_dict(data.wagon)
	_restore_layout(wagon_storage, data.get("wagon_slots", {}))
	wagon_position = Vector2(data.wagon_x, data.wagon_z)
	wagon_yaw = float(data.wagon_yaw)
	needs.from_dict(data.needs)
	felled = {}
	for key: String in data.felled:
		felled[int(key)] = int(data.felled[key])
	rock_taken = {}
	for key: String in data.rock_taken:
		rock_taken[int(key)] = int(data.rock_taken[key])
	_near_stamp = Vector2i(-1, -1)
	wild_felled = {}
	for key: String in data.get("wild_felled", {}):
		var stump: Dictionary = data.wild_felled[key]
		wild_felled[key] = {"day": int(stump.day), "x": float(stump.x), "z": float(stump.z)}
	wild_rock_taken = {}
	for key: String in data.get("wild_rock_taken", {}):
		wild_rock_taken[key] = int(data.wild_rock_taken[key])
	var camp_at: Array = data.get("home_camp", [wagon_position.x, wagon_position.y])
	home_camp = Vector2(camp_at[0], camp_at[1])
	items = {}
	for key: String in data.items:
		var item: Dictionary = data.items[key]
		if catalog.goods.has(item.good):
			items[int(key)] = {"good": item.good, "count": int(item.count), "x": float(item.x), "z": float(item.z)}
	sites = {}
	for entry: Dictionary in data.sites:
		if not catalog.buildings.has(entry.building):
			continue
		var site := Site.new(int(entry.id), entry.building, Vector2(entry.x, entry.z), float(entry.yaw), catalog.buildings[entry.building].parts)
		for part: Variant in entry.placed:
			if int(part) < site.parts.size():
				site.placed[int(part)] = true
		for good: String in entry.pile:
			site.pile[good] = int(entry.pile[good])
		if site.complete():
			_equip(site)
			for pair: Array in [["storage", site.storage], ["input", site.input], ["output", site.output], ["chest", site.chest]]:
				if pair[1] != null and not entry.get(pair[0], {}).is_empty():
					pair[1].from_dict(entry[pair[0]])
			var saved_layouts: Dictionary = entry.get("layouts", {})
			_restore_layout(site.storage, saved_layouts.get("storage", {}))
			_restore_layout(site.chest, saved_layouts.get("chest", {}))
		for good: String in entry.get("refused", []):
			site.refused[good] = true
		site.recipe = entry.get("recipe", "")
		site.condition = clampf(float(entry.get("condition", 100.0)), 0.0, 100.0)
		site.burning = clampf(float(entry.get("burning", 0.0)), 0.0, 1.0)
		site.business = entry.get("business", {}).duplicate()
		for key: String in ["owner", "broke"]:
			if site.business.has(key):
				site.business[key] = int(site.business[key])
		if not entry.get("herd", {}).is_empty():
			site.herd = Livestock.from_saved(entry.herd)
		if not entry.get("field", {}).is_empty():
			site.field = Farming.from_saved(entry.field)
		sites[site.id] = site
	progress = {}
	for key: String in data.progress:
		progress[key] = float(data.progress[key])
	targets = {}
	for good: String in data.get("targets", {}):
		targets[good] = int(data.targets[good])
	rot = {}
	for key: String in data.get("rot", {}):
		# aus einer früheren fassung stehen hier nur bruchteile
		if data.rot[key] is Array:
			rot[key] = data.rot[key].map(func(batch: Array) -> Array: return [int(batch[0]), float(batch[1])])
	_load_economy(data)
	carcasses = {}
	for key: String in data.get("carcasses", {}):
		var saved_carcass: Dictionary = data.carcasses[key]
		if not beast(saved_carcass.species).is_empty():
			carcasses[int(key)] = {"species": saved_carcass.species, "x": float(saved_carcass.x), "z": float(saved_carcass.z), "day": int(saved_carcass.day)}
	rounds = int(data.get("rounds", 0))
	marks = {}
	loaded = {}
	var saved_loaded: Variant = data.get("loaded", {})
	if typeof(saved_loaded) == TYPE_DICTIONARY:
		for weapon: String in saved_loaded:
			if catalog.weapons.has(weapon):
				loaded[weapon] = clampi(int(saved_loaded[weapon]), 0, int(catalog.weapons[weapon].rounds))
	wildlife.from_dict(data.get("wildlife", {}))
	weather.from_dict(data.get("weather", {}), day * 1440.0)
	predators.from_dict(data.get("predators", {}))
	horse.from_dict(data.get("horse", {}), wagon_position + HORSE_SPOT)
	_restore_layout(horse.bags, data.get("bags_slots", {}))
	known_places = {}
	for key: String in data.get("known_places", {}):
		known_places[key] = int(data.known_places[key])
	survey.from_text(data.get("survey", ""), landmarks.filter(func(p: Dictionary) -> bool: return known_places.has(p.id)).map(func(p: Dictionary) -> Vector2: return p.at))
	hearth = {}
	for key: String in data.get("hearth", {}):
		hearth[int(key)] = float(data.hearth[key])
	weather_log = []
	fire_log = []
	fire_alarm = has_fire()
	bucket = false
	buckets_thrown = 0
	dry_days = int(data.get("dry_days", 0))
	tended = {}
	for key: String in data.get("tended", {}):
		tended[int(key)] = int(data.tended[key])
	loadout.from_dict(data.get("loadout", {}))
	sync_loadout()
	# ältere spielstände bekommen eisen und kohle nachgeliefert
	if not data.has("supplies"):
		for good: String in ["roheisen", "kohle"]:
			wagon_storage.add(good, catalog.start_wagon.get(good, 0))


func _load_economy(data: Dictionary) -> void:
	prices = {}
	for good: String in data.get("prices", {}):
		prices[good] = float(data.prices[good])
	used = {}
	for good: String in data.get("used", {}):
		used[good] = data.used[good].map(func(amount: Variant) -> float: return float(amount))
	ledger = {"today": {}, "yesterday": {}}
	for key: String in ledger:
		var entry: Dictionary = data.get("ledger", {}).get(key, {})
		for kind: String in entry:
			ledger[key][kind] = float(entry[kind])
	market = {}
	for good: String in data.get("market", {}):
		market[good] = float(data.market[good])
	wagon_load = {}
	for good: String in data.get("wagon_load", []):
		wagon_load[good] = true
	wagon_unload = data.get("wagon_unload", false)
	wagon_away = data.get("wagon_away", false)
	var saved_gold: Array = data.get("gold_left", [])
	for i in mini(saved_gold.size(), gold_fields.size()):
		gold_fields[i].left = int(saved_gold[i])
	var saved_trip: Dictionary = data.get("trip", {})
	trip = {"carter": int(saved_trip.get("carter", -1)), "back": int(saved_trip.get("back", -1)), "last": int(saved_trip.get("last", -1)), "wage": float(saved_trip.get("wage", 0.0))}
	merchant = {}
	var saved: Dictionary = data.get("merchant", {})
	if not saved.is_empty():
		var goods := {}
		for good: String in saved.stock:
			goods[good] = int(saved.stock[good])
		merchant = {"day": int(saved.day), "stock": goods}


func _string_keys(source: Dictionary) -> Dictionary:
	var result := {}
	for key: Variant in source:
		result[str(key)] = source[key]
	return result
