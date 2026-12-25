extends RefCounted
## zustand der gebäude (design 9.26): verfall, ausbessern, einsturz.

const WOOD := 0.07
const STONE := 0.03
const STORM := 2.0
const STORM_HOURS := 6
## ab hier baufällig, ab hier unbrauchbar, ab hier gilt es als gut
const SHABBY := 50.0
const UNSAFE := 20.0
const GOOD := 85.0
const SHABBY_SPEED := 0.8
const RUIN_SHARE := 0.3
## was nicht altert: stoff, offene feuerstelle, bewegliches
const AGELESS := ["zelt", "lagerfeuer", "handkarren", "kiste"]


static func ages(site: RefCounted) -> bool:
	return site.complete() and not site.parts.is_empty() and not site.building in AGELESS


## anteil der steine an den teilen, 0 bis 1.
static func stone_share(site: RefCounted) -> float:
	if site.parts.is_empty():
		return 0.0
	return float(site.parts.filter(func(p: Dictionary) -> bool: return p.good == "stein").size()) / site.parts.size()


## womit ausgebessert wird: der häufigste baustoff.
static func good_for(site: RefCounted) -> String:
	var counts := {}
	var best := ""
	for part: Dictionary in site.parts:
		counts[part.good] = counts.get(part.good, 0) + 1
		if best == "" or counts[part.good] > counts[best]:
			best = part.good
	return best


## was ein stück baustoff an zustand bringt: für alles braucht es das halbe material.
static func gain(site: RefCounted) -> float:
	return 200.0 / site.parts.size()


## so viele stücke fehlen bis zum vollen zustand.
static func pieces(site: RefCounted) -> int:
	return ceili((100.0 - site.condition) / gain(site) - 0.001)


## lohnt es, hier jemanden hinzuschicken?
static func wants_mending(site: RefCounted) -> bool:
	return ages(site) and site.condition < GOOD and site.burning <= 0.0


static func new_day(state: RefCounted) -> void:
	var before: Dictionary = state.weather.yesterday
	var storm: bool = int(before.storm) >= STORM_HOURS or before.hail
	for id: int in state.sites.keys():
		var site: RefCounted = state.sites[id]
		if not ages(site):
			continue
		var loss := lerpf(WOOD, STONE, stone_share(site))
		if storm:
			loss += state.fire_rng.randf_range(0.0, STORM)
		wear(state, site, loss)
		if site.condition <= 0.0:
			_collapse(state, site)


## nimmt zustand weg und lässt neu zeichnen, wenn man es sieht.
static func wear(state: RefCounted, site: RefCounted, loss: float) -> void:
	var before := look(site)
	site.condition = clampf(site.condition - loss, 0.0, 100.0)
	if loss < 0.0 and site.condition > 99.99:
		site.condition = 100.0
	if look(site) != before:
		state.changed.emit("site", site.id)


## stufe für die anzeige, 0 = neu bis 5.
static func look(site: RefCounted) -> int:
	return int((100.0 - site.condition) / 18.0)


static func _collapse(state: RefCounted, site: RefCounted) -> void:
	state.fire_log.append({"kind": "collapsed", "building": site.building, "near": state.is_near(site.position)})
	var left := {}
	for part: Dictionary in site.parts:
		left[part.good] = left.get(part.good, 0) + 1
	for good: String in left:
		left[good] = roundi(left[good] * RUIN_SHARE)
	for stored: RefCounted in [site.storage, site.input, site.output, site.chest]:
		if stored != null:
			for good: String in stored.counts:
				left[good] = left.get(good, 0) + stored.count(good)
	state.remove_site(site.id)
	var offset := -1.0
	for good: String in left:
		if left[good] > 0:
			state.drop(good, left[good], site.position.x + offset, site.position.y)
			offset += 0.9
