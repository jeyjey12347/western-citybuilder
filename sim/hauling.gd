extends RefCounted
## wer was wohin trägt. eine beförderung ist {"from", "to", "good", "amount"}.
## orte: "item:<nr>", "store:<nr>", "out:<nr>", "in:<nr>", "pile:<nr>".
## was schon jemand holt oder bringt, zählt mit, damit nichts doppelt geholt wird.

const Placement = preload("res://sim/placement.gd")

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
	return false


static func position(people: RefCounted, place: String) -> Vector2:
	var state: RefCounted = people.state
	var id := _number(place)
	if _kind(place) == "item":
		return Vector2(state.items[id].x, state.items[id].z)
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
	var site: RefCounted = state.sites[id]
	match _kind(place):
		"pile":
			return int(site.missing().get(good, 0)) - incoming(people, place, good)
		"in":
			return state.input_max(id) - site.input.count(good) - incoming(people, place, good)
		"store":
			if not state.accepts(id, good):
				return 0
			var free: float = site.storage.capacity_kg - site.storage.weight()
			for other: RefCounted in people.residents.values():
				if other.haul.get("to", "") == place:
					free -= int(other.haul.amount) * float(state.catalog.goods[other.haul.good].kg)
			return int(free / float(state.catalog.goods[good].kg))
	return 0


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
	for site: RefCounted in people.state.sites.values():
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
	if limit <= 0:
		return false
	var haul := {"from": from, "to": to, "good": good}
	# ein karren lohnt nur, wenn damit mehr auf einmal geht
	if r.cart < 0:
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
			if state.items[id].good == good:
				places.append("item:%d" % id)
	for site: RefCounted in state.sites.values():
		if "store" in kinds and site.storage != null and site.storage.count(good) > 0:
			places.append("store:%d" % site.id)
		if "out" in kinds and site.output != null and site.output.count(good) > 0:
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
	for site: RefCounted in people.state.sites.values():
		var place := "store:%d" % site.id
		if site.storage != null and r.position.distance_squared_to(site.position) < gap and room(people, place, good) > 0:
			best = place
			gap = r.position.distance_squared_to(site.position)
	return best


## material für irgendeine baustelle holen.
static func find_fetch(people: RefCounted, r: RefCounted) -> bool:
	var best := {}
	var gap := INF
	for site: RefCounted in people.state.sites.values():
		if site.complete():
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
	for site: RefCounted in state.sites.values():
		if site.input != null and find_input(people, r, site.id, false):
			return true
	for site: RefCounted in state.sites.values():
		if site.output == null:
			continue
		var from := "out:%d" % site.id
		for good: String in site.output.counts:
			var to := _store_for(people, r, good)
			if to != "" and _start(people, r, from, to, good):
				return true
	var best := ""
	var target := ""
	var gap := INF
	for id: int in state.items:
		var item: Dictionary = state.items[id]
		var distance: float = r.position.distance_squared_to(Vector2(item.x, item.z))
		if distance >= gap or available(people, "item:%d" % id, item.good, r) <= 0:
			continue
		var to := _store_for(people, r, item.good)
		if to != "":
			best = "item:%d" % id
			target = to
			gap = distance
	return best != "" and _start(people, r, best, target, state.items[_number(best)].good)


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
		if people._walk_to(r, position(people, haul.from), 1.2):
			_take(people, r)
		return true
	if not _exists(state, haul.to):
		people._drop_load(r)
		return true
	if people._walk_to(r, position(people, haul.to), 1.2):
		_deliver(people, r)
	return true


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
	match _kind(to):
		"pile":
			state.add_to_pile(id, r.carrying, r.carried)
			r.carried = 0
		"in":
			state.sites[id].input.add(r.carrying, r.carried)
			r.carried = 0
			state.changed.emit("station", id)
		"store":
			if state.accepts(id, r.carrying):
				r.carried -= state.sites[id].storage.add(r.carrying, r.carried)
	# was nicht hineinpasst, bleibt davor liegen
	if r.carried > 0:
		state.drop(r.carrying, r.carried, r.position.x, r.position.y)
	r.carrying = ""
	r.carried = 0
	r.haul = {}
