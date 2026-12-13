extends RefCounted
## ein feld im jahreslauf (design 8.3). stufen: brach, gepfluegt, gesaet, reif.
## frühling: pflügen und säen. frühling und sommer: einmal pflegen. herbst: ernten.

const SPRING := 0
const SUMMER := 1
const AUTUMN := 2
const WINTER := 3

const YIELD := 8
const CROPS := ["getreide", "gemuese"]


static func fresh() -> Dictionary:
	return {"crop": "getreide", "stage": "brach", "care": false}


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
		"pflegen":
			site.field.care = true
		"ernten":
			site.output.add(site.field.crop, YIELD if site.field.care else YIELD / 2)
			# ein teil der ernte ist die saat für das nächste jahr
			site.output.add("saatgut", 1)
			site.field.stage = "brach"
			site.field.care = false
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
			site.field.stage = "brach"
			site.field.care = false
		else:
			continue
		state.progress.erase("field:%d" % site.id)
		state.changed.emit("site", site.id)
