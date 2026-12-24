extends RefCounted
## eine person. nur daten; das verhalten steht in population.gd.

const SAVED := ["id", "first", "last", "female", "age", "origin", "traits", "story", "home", "opinion", "order", "activity", "job_key", "carrying", "carried", "low_days", "paid_week", "last_worked", "last_talk", "request", "clock", "haul", "cart", "standing", "hired_day", "food_ne", "fed_day", "variety", "last_food", "money", "bought", "away", "hangover", "hurt_until", "cold_days", "cold_day"]

var id := 0
var first := ""
var last := ""
var female := false
var age := 30
var origin := ""
var traits: Array = []
var story := ""
var home := -1
var opinion := 0
## auftrag für heute: "", "faellen", "holen", "bauen", "saegen" oder "tragen"
var order := ""
var activity := ""
## woran gerade gearbeitet wird, z. b. "tree:3"
var job_key := ""
var carrying := ""
var carried := 0
## dauerauftrag ("" = keiner) und der tag, an dem er zuletzt begann
var standing := ""
var hired_day := -10
## vorrat im bauch in nahrungseinheiten, letzter satter tag, abwechslung
var food_ne := 0.0
## erspartes aus dem lohn
var money := 0.0
var fed_day := -10
## seit welchem tag als fuhrmann unterwegs, -1 = im dorf
var away := -1
## wann (tag) zuletzt gekauft wurde: kleidung, whiskey, heizkohle
var bought := {}
## tag, an dem er einen kater hat, und der tag, bis zu dem er nach einer schlägerei oder einem schuss lädiert ist
var hangover := -10
var hurt_until := -10
## kalte tage hintereinander und der letzte davon (heizen, design 9.24)
var cold_days := 0
var cold_day := -10
var variety := false
var last_food := ""
## laufende beförderung, siehe hauling.gd
var haul := {}
## nummer des handkarrens, den diese person schiebt
var cart := -1
var low_days := 0
var paid_week := 0
var last_worked := -10
var last_talk := -10
var request := {}
## spielminute, bis zu der diese person berechnet ist
var clock := 0.0
var position := Vector2.ZERO
var previous := Vector2.ZERO
var path: PackedVector2Array = []
var path_goal := Vector2.INF
## bewohner aus dem lasttest werden nicht gespeichert
var test := false


func full_name() -> String:
	return "%s %s" % [first, last]


func to_dict() -> Dictionary:
	var result := {"x": position.x, "z": position.y}
	for key: String in SAVED:
		var value: Variant = get(key)
		result[key] = value.duplicate() if value is Array or value is Dictionary else value
	return result


func from_dict(data: Dictionary) -> void:
	for key: String in SAVED:
		if not data.has(key):
			continue
		var value: Variant = data[key]
		match typeof(get(key)):
			TYPE_INT:
				set(key, int(value))
			TYPE_FLOAT:
				set(key, float(value))
			_:
				set(key, value)
	for key: String in bought.keys():
		bought[key] = int(bought[key])
	if request.has("amount"):
		request.amount = int(request.amount)
	if haul.has("amount"):
		haul.amount = int(haul.amount)
	position = Vector2(data.x, data.z)
	previous = position
