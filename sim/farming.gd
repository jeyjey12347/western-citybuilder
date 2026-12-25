extends RefCounted
## ein feld im jahreslauf (design 8.3). stufen: brach, gepfluegt, gesaet, reif.
## frühling: pflügen und säen. frühling und sommer: einmal pflegen. herbst: ernten.

const SPRING := 0
const SUMMER := 1
const AUTUMN := 2
const WINTER := 3

const YIELD := 8
## feuchte des bodens: am anfang, ab hier leidet die saat, ab hier lohnt bewässern
const FRESH_WATER := 0.8
const THIRSTY := 0.25
const WATER_BELOW := 0.45
## so weit vom bach reicht ein graben (nach dem gesetz von 1865 darf jeder anlieger wasser auf sein feld leiten)
const DITCH := 45.0
const DROUGHT_LOSS := 0.1
const DROUGHT_DAYS := 5
const HAIL_LOSS := 0.3
const CROPS := ["getreide", "gemuese"]


static func fresh() -> Dictionary:
	return {"crop": "getreide", "stage": "brach", "care": false}


static func from_saved(saved: Dictionary) -> Dictionary:
	var field := {"crop": saved.crop, "stage": saved.stage, "care": bool(saved.care)}
	if saved.has("water"):
		field.water = clampf(float(saved.water), 0.0, 1.0)
	if saved.has("dry"):
		field.dry = int(saved.dry)
	if saved.has("hail"):
		field.hail = bool(saved.hail)
	return field


## alles auf anfang, nur die frucht bleibt gewählt.
static func reset(site: RefCounted) -> void:
	site.field = {"crop": site.field.crop, "stage": "brach", "care": false}


## kann man dieses feld vom bach her bewässern?
static func has_ditch(state: RefCounted, site: RefCounted) -> bool:
	return state.creek_gap.call(site.position.x, site.position.y) <= DITCH


## was das feld im herbst bringt.
static func harvest(field: Dictionary) -> int:
	var share := 1.0 if field.care else 0.5
	share *= 1.0 - DROUGHT_LOSS * mini(int(field.get("dry", 0)), DROUGHT_DAYS)
	if field.get("hail", false):
		share *= 1.0 - HAIL_LOSS
	return maxi(roundi(YIELD * share), 1)


## die arbeit, die gerade ansteht ("" = keine). sie ist auch eine id in jobs.json.
static func task(state: RefCounted, site_id: int) -> String:
	if not state.sites.has(site_id) or state.sites[site_id].field.is_empty():
		return ""
	var field: Dictionary = state.sites[site_id].field
	var season: int = state.season()
	match field.stage:
		"brach":
			return "pfluegen" if season == SPRING else ""
		"gepfluegt":
			return "saeen" if season == SPRING and state.sites[site_id].input.count("saatgut") > 0 else ""
		"gesaet":
			if season in [SPRING, SUMMER] and float(field.get("water", FRESH_WATER)) < WATER_BELOW and has_ditch(state, state.sites[site_id]):
				return "bewaessern"
			return "pflegen" if not field.care and season in [SPRING, SUMMER] else ""
		"reif":
			return "ernten" if season == AUTUMN else ""
	return ""


## was das feld an material braucht.
static func inputs(state: RefCounted, site_id: int) -> Dictionary:
	var stage: String = state.sites[site_id].field.stage
	return {"saatgut": 1} if state.season() == SPRING and stage in ["brach", "gepfluegt"] else {}


static func work(state: RefCounted, site_id: int, minutes: float, wear: bool) -> bool:
	var job := task(state, site_id)
	if job == "" or not state._job("field:%d" % site_id, job, minutes, wear):
		return false
	var site: RefCounted = state.sites[site_id]
	match job:
		"pfluegen":
			site.field.stage = "gepfluegt"
		"saeen":
			site.input.remove("saatgut", 1)
			state.note_use("saatgut", 1)
			site.field.stage = "gesaet"
			site.field.care = false
			site.field.water = FRESH_WATER
		"bewaessern":
			site.field.water = 1.0
		"pflegen":
			site.field.care = true
		"ernten":
			site.output.add(site.field.crop, harvest(site.field))
			# ein teil der ernte ist die saat für das nächste jahr
			site.output.add("saatgut", 1)
			reset(site)
	state.changed.emit("site", site_id)
	return true


static func on_season(state: RefCounted) -> void:
	var season: int = state.season()
	for site: RefCounted in state.sites.values():
		if site.field.is_empty():
			continue
		var stage: String = site.field.stage
		if season == AUTUMN and stage == "gesaet":
			site.field.stage = "reif"
		elif (season == SUMMER and stage == "gepfluegt") or (season == WINTER and stage != "brach"):
			# zu spät gesät oder nicht geerntet: verloren
			reset(site)
		else:
			continue
		state.progress.erase("field:%d" % site.id)
		state.changed.emit("site", site.id)
