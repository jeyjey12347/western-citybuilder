extends RefCounted
## wer was wohin trägt. eine beförderung ist {"from", "to", "good", "amount"}.
## orte: "item:<nr>", "store:<nr>", "out:<nr>", "in:<nr>", "pile:<nr>", "fix:<nr>" (baustoff zum ausbessern), "wagon:0".
## was schon jemand holt oder bringt, zählt mit, damit nichts doppelt geholt wird.

const Placement = preload("res://sim/placement.gd")
const Upkeep = preload("res://sim/upkeep.gd")
const Economy = preload("res://sim/economy.gd")

const CARRY_KG := 30.0


static func _kind(place: String) -> String:
	return place.get_slice(":", 0)


static func _number(place: String) -> int:
	return int(place.get_slice(":", 1))


static func _exists(state: RefCounted, place: String) -> bool:
	var id := _number(place)
	match _kind(place):
		"item":
			return state.items.has(id)
		"store":
			return state.sites.has(id) and state.sites[id].storage != null
		"in", "out":
			return state.sites.has(id) and state.sites[id].input != null
		"pile":
			return state.sites.has(id) and not state.sites[id].complete()
		"fix":
			return state.sites.has(id) and Upkeep.wants_mending(state.sites[id])
		"wagon":
			return state.wagon_here()
	return false


static func position(people: RefCounted, place: String) -> Vector2:
	var state: RefCounted = people.state
	var id := _number(place)
	if _kind(place) == "item":
		return Vector2(state.items[id].x, state.items[id].z)
	if _kind(place) == "wagon":
		return state.wagon_position + Vector2(0.0, 2.2)
	var site: RefCounted = state.sites[id]
	if _kind(place) == "out":
		# der ausgang liegt auf der anderen seite
		var size: Array = state.catalog.buildings[site.building].size
		return Placement.to_world(Vector2(-float(size[0]) / 2.0 - 1.3, 0.0), site.position, site.yaw)
	return people._beside(site)


static func _stock(state: RefCounted, place: String, good: String) -> int:
	if not _exists(state, place):
		return 0
	var id := _number(place)
	match _kind(place):
		"item":
			return state.items[id].count if state.items[id].good == good else 0
		"store":
			return state.sites[id].storage.count(good)
		"out":
			return state.sites[id].output.count(good)
		"wagon":
			return 0 if not state.wagon_here() else state.wagon_storage.count(good)
	return 0


## was an einem ort noch zu haben ist.
static func available(people: RefCounted, place: String, good: String, except: RefCounted = null) -> int:
	var amount := _stock(people.state, place, good)
	for other: RefCounted in people.residents.values():
		if other != except and other.carrying == "" and other.haul.get("from", "") == place and other.haul.get("good", "") == good:
			amount -= int(other.haul.amount)
	return amount


## was schon auf dem weg an diesen ort ist.
static func incoming(people: RefCounted, place: String, good: String) -> int:
	var amount := 0
	for other: RefCounted in people.residents.values():
		if other.haul.get("to", "") == place and other.haul.get("good", "") == good:
			amount += int(other.haul.amount)
	return amount


## wie viel an diesem ort noch gebraucht wird oder platz hat.
static func room(people: RefCounted, place: String, good: String) -> int:
	var state: RefCounted = people.state
	if not _exists(state, place):
		return 0
	var id := _number(place)
	if _kind(place) == "wagon":
		return _fits(people, place, good, state.wagon_storage) if state.wagon_load.has(good) and state.wagon_here() else 0
	var site: RefCounted = state.sites[id]
	match _kind(place):
		"pile":
			return int(site.missing().get(good, 0)) - incoming(people, place, good)
		"fix":
			return Upkeep.pieces(site) - int(site.pile.get(good, 0)) - incoming(people, place, good) if good == Upkeep.good_for(site) else 0
		"in":
			return state.input_max(id) - site.input.count(good) - incoming(people, place, good)
		"store":
			if not state.accepts(id, good):
				return 0
			var fits := _fits(people, place, good, site.storage)
			return mini(fits, _shop_wants(people, place, good)) if state.is_shop(site) else fits
	return 0


## wie viel noch hineinpasst, das unterwegs befindliche mitgerechnet.
static func _fits(people: RefCounted, place: String, good: String, storage: RefCounted) -> int:
	var goods: Dictionary = people.state.catalog.goods
	var free: float = storage.capacity_kg - storage.weight()
	for other: RefCounted in people.residents.values():
		if other.haul.get("to", "") == place:
			free -= int(other.haul.amount) * float(goods[other.haul.good].kg)
	return int(free / float(goods[good].kg))


## ein laden braucht essen für einen tag, nicht mehr, sonst verdirbt es.
static func _shop_wants(people: RefCounted, place: String, good: String) -> int:
	var state: RefCounted = people.state
	var storage: RefCounted = state.sites[_number(place)].storage
	var habit: Dictionary = state.catalog.goods[good].get("habit", {})
	if not habit.is_empty() or state.catalog.buildings[state.sites[_number(place)].building].has("pour"):
		# kleidung, whiskey, heizkohle, waffen: für gut zehn tage, kohle nur im winter
		if habit.has("season") and state.season() != int(habit.season):
			return 0
		var held: int = storage.count(good)
		for other: RefCounted in people.residents.values():
			if other.haul.get("to", "") == place and other.haul.good == good:
				held += int(other.haul.amount)
		return maxi(Economy.shelf_goal(state, state.sites[_number(place)].building, good, people.eaters(), 10.0) - held, 0)
	var units: float = people.eaters()
	for food: String in storage.counts:
		units -= storage.count(food) * float(state.catalog.goods[food].get("ne", 0))
	for other: RefCounted in people.residents.values():
		if other.haul.get("to", "") == place:
			units -= int(other.haul.amount) * float(state.catalog.goods[other.haul.good].get("ne", 0))
	return maxi(ceili(units / float(state.catalog.goods[good].ne)), 0)


## wie viel auf einmal getragen oder geschoben wird.
static func load_size(state: RefCounted, good: String, cart_kg: float) -> int:
	var data: Dictionary = state.catalog.goods[good]
	var by_hand := clampi(int(CARRY_KG / float(data.kg)), 1, data.max)
	return maxi(by_hand, int(cart_kg / float(data.kg)))


static func _cart_kg(state: RefCounted, site_id: int) -> float:
	if not state.sites.has(site_id):
		return 0.0
	return float(state.catalog.buildings[state.sites[site_id].building].get("cart_kg", 0))


static func _free_cart(people: RefCounted, r: RefCounted) -> int:
	var taken := {}
	for other: RefCounted in people.residents.values():
		taken[other.cart] = true
	var best := -1
	var gap := INF
	for site: RefCounted in people.state.near_sites():
		if site.complete() and _cart_kg(people.state, site.id) > 0.0 and not taken.has(site.id) and r.position.distance_squared_to(site.position) < gap:
			best = site.id
			gap = r.position.distance_squared_to(site.position)
	return best


static func release_cart(people: RefCounted, r: RefCounted) -> void:
	if r.cart >= 0:
		people.state.set_in_use(r.cart, false)
		r.cart = -1


static func _start(people: RefCounted, r: RefCounted, from: String, to: String, good: String) -> bool:
	var state: RefCounted = people.state
	var limit := mini(available(people, from, good, r), room(people, to, good))
	var private := _private(state, to)
	if private and not state.is_custom(_number(to)) and state.price(good) > 0.0:
		# nur so viel, wie er bezahlen kann
		limit = mini(limit, int(state.sites[_number(to)].business.cash / state.price(good) + 0.0001))
	if limit <= 0:
		return false
	var haul := {"from": from, "to": to, "good": good}
	# ein karren lohnt nur, wenn damit mehr auf einmal geht
	if r.cart < 0 and not private:
		var cart := _free_cart(people, r)
		if cart >= 0 and mini(load_size(state, good, _cart_kg(state, cart)), limit) > load_size(state, good, 0.0):
			r.cart = cart
			haul.to_cart = true
	haul.amount = mini(load_size(state, good, _cart_kg(state, r.cart)), limit)
	r.haul = haul
	return true


## nächstgelegene stelle, an der es diese ware gibt.
static func _source(people: RefCounted, r: RefCounted, good: String, kinds: Array) -> String:
	var state: RefCounted = people.state
	var places: Array[String] = []
	if "item" in kinds:
		for id: int in state.items:
			if state.items[id].good == good and people.reachable(Vector2(state.items[id].x, state.items[id].z)):
				places.append("item:%d" % id)
	for site: RefCounted in state.near_sites():
		# was jemand anderem gehört, rührt keiner an
		if site.business.has("owner"):
			continue
		# was im laden liegt, bleibt dort
		if "store" in kinds and site.storage != null and not state.is_shop(site) and site.storage.count(good) > 0:
			places.append("store:%d" % site.id)
		if "out" in kinds and site.output != null and site.output.count(good) > 0 and not (good == "heu" and not site.herd.is_empty()):
			places.append("out:%d" % site.id)
	return _nearest(people, r, places, good)


static func _nearest(people: RefCounted, r: RefCounted, places: Array[String], good: String) -> String:
	var best := ""
	var gap := INF
	for place in places:
		var distance: float = r.position.distance_squared_to(position(people, place))
		if distance < gap and available(people, place, good, r) > 0:
			best = place
			gap = distance
	return best


static func _store_for(people: RefCounted, r: RefCounted, good: String) -> String:
	var best := ""
	var gap := INF
	for site: RefCounted in people.state.near_sites():
		var place := "store:%d" % site.id
		if site.storage != null and not site.business.has("owner") and r.position.distance_squared_to(site.position) < gap and room(people, place, good) > 0:
			best = place
			gap = r.position.distance_squared_to(site.position)
	return best


## material für irgendeine baustelle holen.
static func find_fetch(people: RefCounted, r: RefCounted) -> bool:
	var best := {}
	var gap := INF
	for site: RefCounted in people.state.near_sites():
		if site.complete() or site.business.has("owner"):
			continue
		var to := "pile:%d" % site.id
		for good: String in site.missing():
			if room(people, to, good) <= 0:
				continue
			var from := _source(people, r, good, ["item", "store", "out"])
			if from != "" and r.position.distance_squared_to(position(people, from)) < gap:
				gap = r.position.distance_squared_to(position(people, from))
				best = {"from": from, "to": to, "good": good}
	return not best.is_empty() and _start(people, r, best.from, best.to, best.good)


## der besitzer holt, was seiner baustelle oder seinem laden fehlt.
static func find_for(people: RefCounted, r: RefCounted, to: String, goods: Array) -> bool:
	for good: String in goods:
		if room(people, to, good) <= 0:
			continue
		var from := _source(people, r, good, ["item", "store", "out"])
		if from != "" and _start(people, r, from, to, good):
			return true
	return false


## geht diese beförderung in einen betrieb, der jemandem gehört?
static func _private(state: RefCounted, place: String) -> bool:
	return _kind(place) in ["pile", "fix", "in", "store"] and state.is_private(_number(place))


## einen betrieb mit rohstoffen versorgen.
static func find_input(people: RefCounted, r: RefCounted, site_id: int, only_when_empty: bool) -> bool:
	var state: RefCounted = people.state
	var to := "in:%d" % site_id
	if state.paused(site_id):
		return false
	for good: String in state.station_inputs(site_id):
		if room(people, to, good) <= 0:
			continue
		if only_when_empty and (state.sites[site_id].input.count(good) >= int(state.station_inputs(site_id)[good]) or incoming(people, to, good) > 0):
			continue
		var from := _source(people, r, good, ["item", "store", "out"])
		if from != "" and _start(people, r, from, to, good):
			return true
	return false


## träger: erst betriebe versorgen, dann ausgänge leeren, dann liegendes einräumen.
static func find_carry(people: RefCounted, r: RefCounted) -> bool:
	var state: RefCounted = people.state
	for site: RefCounted in state.near_sites():
		if site.input != null and not state.is_private(site.id) and find_input(people, r, site.id, false):
			return true
	for site: RefCounted in state.near_sites():
		if not state.is_shop(site) or state.is_private(site.id):
			continue
		var shelf := "store:%d" % site.id
		for good: String in state.catalog.buildings[site.building].sells:
			if room(people, shelf, good) <= 0:
				continue
			var from := _source(people, r, good, ["item", "store", "out"])
			if from != "" and _start(people, r, from, shelf, good):
				return true
	for site: RefCounted in state.near_sites():
		if site.output == null or state.is_private(site.id):
			continue
		var from := "out:%d" % site.id
		for good: String in site.output.counts:
			# das heu der herde bleibt auf dem hof
			if good == "heu" and not site.herd.is_empty():
				continue
			var to := _store_for(people, r, good)
			if to != "" and _start(people, r, from, to, good):
				return true
	var best := ""
	var target := ""
	var gap := INF
	# wohin eine ware gehört, ist für alle stücke gleich: nur einmal je ware suchen
	var stores := {}
	for id: int in state.items:
		var item: Dictionary = state.items[id]
		var distance: float = r.position.distance_squared_to(Vector2(item.x, item.z))
		if distance >= gap or not people.reachable(Vector2(item.x, item.z)):
			continue
		if not stores.has(item.good):
			stores[item.good] = _store_for(people, r, item.good)
		var to: String = stores[item.good]
		if to != "" and available(people, "item:%d" % id, item.good, r) > 0:
			best = "item:%d" % id
			target = to
			gap = distance
	if best != "" and _start(people, r, best, target, state.items[_number(best)].good):
		return true
	return _find_wagon_work(people, r)


## den wagen beladen, mit dem was markiert ist, oder den rest ausladen.
static func _find_wagon_work(people: RefCounted, r: RefCounted) -> bool:
	var state: RefCounted = people.state
	for good: String in state.wagon_load:
		if room(people, "wagon:0", good) <= 0:
			continue
		var from := _source(people, r, good, ["item", "store", "out"])
		if from != "" and _start(people, r, from, "wagon:0", good):
			return true
	if not state.wagon_unload:
		return false
	for good: String in state.wagon_storage.counts:
		if state.wagon_load.has(good):
			continue
		var to := _store_for(people, r, good)
		if to != "" and _start(people, r, "wagon:0", to, good):
			return true
	return false


## eine spielminute an der laufenden beförderung. falsch, wenn es keine (mehr) gibt.
static func step(people: RefCounted, r: RefCounted) -> bool:
	if r.haul.is_empty():
		return false
	var state: RefCounted = people.state
	var haul: Dictionary = r.haul
	if haul.get("to_cart", false):
		if not state.sites.has(r.cart):
			r.cart = -1
			r.haul = {}
			return false
		if people._walk_to(r, state.sites[r.cart].position, 1.8):
			state.set_in_use(r.cart, true)
			haul.erase("to_cart")
		return true
	if r.carrying == "":
		if not _exists(state, haul.to) or available(people, haul.from, haul.good, r) <= 0:
			r.haul = {}
			return false
		if people._walk_to(r, position(people, haul.from), _reach(haul.from)):
			_take(people, r)
		return true
	if not _exists(state, haul.to):
		people._drop_load(r)
		return true
	if people._walk_to(r, position(people, haul.to), _reach(haul.to)):
		_deliver(people, r)
	return true


## der wagen ist gross, man lädt von der seite
static func _reach(place: String) -> float:
	return 2.5 if _kind(place) == "wagon" else 1.2


static func _take(people: RefCounted, r: RefCounted) -> void:
	var state: RefCounted = people.state
	var from: String = r.haul.from
	var good: String = r.haul.good
	var id := _number(from)
	var amount := mini(int(r.haul.amount), available(people, from, good, r))
	match _kind(from):
		"item":
			amount = state.take_item(id, amount)
		"store":
			amount = state.sites[id].storage.remove(good, amount)
		"out":
			amount = state.sites[id].output.remove(good, amount)
			state.changed.emit("station", id)
		"wagon":
			amount = state.wagon_storage.remove(good, amount)
			state.changed.emit("wagon", 0)
	if amount <= 0:
		r.haul = {}
		return
	r.carrying = good
	r.carried = amount
	r.haul.amount = amount


static func _deliver(people: RefCounted, r: RefCounted) -> void:
	var state: RefCounted = people.state
	var to: String = r.haul.to
	var id := _number(to)
	if _private(state, to) and not state.is_custom(id):
		# bezahlt wird bei lieferung; was unterwegs liegen bleibt, gehört noch dir
		var business: Dictionary = state.sites[id].business
		var cost: float = minf(Economy.cents(state.price(r.carrying) * r.carried), business.cash)
		business.cash = Economy.cents(business.cash - cost)
		state.pay("betriebe", cost)
	match _kind(to):
		"pile":
			state.add_to_pile(id, r.carrying, r.carried)
			r.carried = 0
		"fix":
			state.sites[id].pile[r.carrying] = int(state.sites[id].pile.get(r.carrying, 0)) + r.carried
			r.carried = 0
		"in":
			state.sites[id].input.add(r.carrying, r.carried)
			r.carried = 0
			state.changed.emit("station", id)
		"store":
			if state.accepts(id, r.carrying):
				r.carried -= state.sites[id].storage.add(r.carrying, r.carried)
		"wagon":
			r.carried -= state.wagon_storage.add(r.carrying, r.carried)
			state.changed.emit("wagon", 0)
	# was nicht hineinpasst, bleibt davor liegen
	if r.carried > 0:
		state.drop(r.carrying, r.carried, r.position.x, r.position.y)
	r.carrying = ""
	r.carried = 0
	r.haul = {}
