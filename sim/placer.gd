extends RefCounted
## seifengold (design 9.12): ein fester fundort am bach, ein waschwerk mit mannschaft, der ertrag hängt an
## wasser (jahreszeit) und am restgold im boden. alle zahlen sind schätzungen nach den quellen in design.md.

## wasser: im frühjahr schmelzwasser, im spätsommer knapp, im winter gefroren (kein betrieb)
const SEASON := [1.2, 0.8, 1.0, 0.0]
## so viel vom ertrag bleibt, wenn die reiche schicht abgebaut ist
const POOR_SHARE := 0.35


## welcher fundort gehört zu dieser stelle? -1 = keiner.
static func field_at(state: RefCounted, at: Vector2) -> int:
	for i in state.gold_fields.size():
		var field: Dictionary = state.gold_fields[i]
		if at.distance_to(field.at) <= float(field.radius):
			return i
	return -1


static func bound(state: RefCounted, site_id: int) -> bool:
	return state.sites.has(site_id) and state.catalog.buildings[state.sites[site_id].building].get("near", "") == "gold"


static func _field(state: RefCounted, site_id: int) -> Dictionary:
	var index := field_at(state, state.sites[site_id].position)
	return state.gold_fields[index] if index >= 0 else {}


## ertragsfaktor des werks: lage, jahreszeit und restgold. 1,0 = eine unze je 710 arbeitsminuten.
static func factor(state: RefCounted, site_id: int) -> float:
	var field := _field(state, site_id)
	if field.is_empty() or int(field.left) <= 0:
		return 0.0
	var rich := POOR_SHARE + (1.0 - POOR_SHARE) * float(field.left) / float(field.total)
	# ohne fließendes wasser geht nichts, und bei hochwasser steht das werk im bach
	if state.weather.ice > 0.6 or state.weather.flood() > 0.0:
		return 0.0
	return float(field.grade) * float(SEASON[state.season()]) * rich


## steht das werk still: eingefroren oder alles gewaschen?
static func halted(state: RefCounted, site_id: int) -> bool:
	return bound(state, site_id) and factor(state, site_id) <= 0.0


## unzen je arbeitstag und mann bei heutigem wasser und restgold (ein arbeitstag zählt 390 minuten).
static func per_day(state: RefCounted, site_id: int) -> float:
	var job: Dictionary = state.catalog.jobs[state.recipe(site_id).job]
	return 390.0 * factor(state, site_id) / float(job.minutes)


## eine unze ist gewaschen.
static func record(state: RefCounted, site_id: int, ounces: int) -> void:
	var field := _field(state, site_id)
	if not field.is_empty():
		field.left = maxi(int(field.left) - ounces, 0)


static func left_of(state: RefCounted, site_id: int) -> int:
	var field := _field(state, site_id)
	return int(field.get("left", 0))


static func total_of(state: RefCounted, site_id: int) -> int:
	var field := _field(state, site_id)
	return int(field.get("total", 0))
