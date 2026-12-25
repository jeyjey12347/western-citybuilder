extends RefCounted
## waren, arbeiten und baupläne aus data/. querverweise werden beim start geprüft.

const DataLoader = preload("res://core/data_loader.gd")
const GameClock = preload("res://sim/game_clock.gd")

var goods := {}
var jobs := {}
var buildings := {}
var tools: Array = []
var start_wagon := {}
var errors: PackedStringArray = []
var days_per_season := 15
var days_per_year := 60
var start_year := 1865
## startgeld, dazu preisstand und tagelohn je jahr
var daily_wage := {}
var start_money := 180.0
var price_index := {}
## grundstücke und betriebe: preise und grenzen
var business := {}
## steuern und bank: grenzen, stufen, zinsen
var town := {}
var bank := {}
## wann neue bewohner kommen: sattheit, lohnpolster, essensvorrat
var growth := {}
## der fuhrmann: lohn, fahrtdauer, wann sich eine fahrt lohnt
var carter := {}
## lohnfaktoren je auftrag gegenüber dem tagelohn (bergleute im montana-goldfeld verdienten ein vielfaches)
var wage_factor := {}
## das wild des tals (data/wildlife.json), nach art
var wildlife := {}
## waffen (data/weapons.json), nach id
var weapons := {}
## viehzucht (data/livestock.json): arten, verluste, preise
var livestock := {}
## raubtiere (data/predators.json), arten nach id
var predators := {}
## das reitpferd (data/horse.json)
var horse := {}


static func load_default() -> RefCounted:
	var goods_file := DataLoader.load_dict("res://data/goods.json", {"goods": TYPE_ARRAY})
	var jobs_file := DataLoader.load_dict("res://data/jobs.json", {"jobs": TYPE_ARRAY, "tools": TYPE_ARRAY, "start_wagon": TYPE_DICTIONARY})
	var buildings_file := DataLoader.load_dict("res://data/buildings.json", {"buildings": TYPE_ARRAY})
	var economy_file := DataLoader.load_dict("res://data/economy.json", {"daily_wage": TYPE_DICTIONARY, "start_money": TYPE_FLOAT, "price_index": TYPE_DICTIONARY, "business": TYPE_DICTIONARY})
	var problems: PackedStringArray = []
	for file: Dictionary in [goods_file, jobs_file, buildings_file, economy_file]:
		problems.append_array(file.errors)
	var script: GDScript = load("res://sim/catalog.gd")
	if not problems.is_empty():
		var broken: RefCounted = script.new({"goods": []}, {"jobs": [], "tools": [], "start_wagon": {}}, {"buildings": []})
		broken.errors = problems
		return broken
	var result: RefCounted = script.new(goods_file.data, jobs_file.data, buildings_file.data)
	var calendar := GameClock.load_default()
	if calendar.errors.is_empty():
		result.days_per_season = int(calendar.data.days_per_season)
		result.days_per_year = result.days_per_season * calendar.data.seasons.size()
		result.start_year = int(calendar.data.start_year)
	result.daily_wage = economy_file.data.daily_wage
	result.start_money = float(economy_file.data.start_money)
	result.price_index = economy_file.data.price_index
	result.business = economy_file.data.business
	result.town = economy_file.data.get("town", {})
	result.bank = economy_file.data.get("bank", {})
	result.growth = economy_file.data.get("growth", {})
	result.carter = economy_file.data.get("carter", {})
	result.wage_factor = economy_file.data.get("wage_factor", {})
	var weapons_file := DataLoader.load_dict("res://data/weapons.json", {"weapons": TYPE_ARRAY})
	result.errors.append_array(weapons_file.errors)
	if weapons_file.errors.is_empty():
		for weapon: Dictionary in weapons_file.data.weapons:
			result.weapons[weapon.id] = weapon
	var wildlife_file := DataLoader.load_dict("res://data/wildlife.json", {"species": TYPE_ARRAY})
	result.errors.append_array(wildlife_file.errors)
	if wildlife_file.errors.is_empty():
		for species: Dictionary in wildlife_file.data.species:
			result.wildlife[species.id] = species
	var livestock_file := DataLoader.load_dict("res://data/livestock.json", {"species": TYPE_ARRAY})
	result.errors.append_array(livestock_file.errors)
	if livestock_file.errors.is_empty():
		result.livestock = livestock_file.data.duplicate()
		result.livestock.species = {}
		for entry: Dictionary in livestock_file.data.species:
			result.livestock.species[entry.id] = entry
	var predators_file := DataLoader.load_dict("res://data/predators.json", {"species": TYPE_ARRAY})
	result.errors.append_array(predators_file.errors)
	if predators_file.errors.is_empty():
		result.predators = predators_file.data.duplicate()
		result.predators.species = {}
		for entry: Dictionary in predators_file.data.species:
			result.predators.species[entry.id] = entry
	var horse_file := DataLoader.load_dict("res://data/horse.json", {"gaits": TYPE_DICTIONARY})
	result.errors.append_array(horse_file.errors)
	result.horse = horse_file.data
	return result


func _init(goods_data: Dictionary, jobs_data: Dictionary, buildings_data: Dictionary) -> void:
	tools = jobs_data.tools
	for good: Dictionary in goods_data.goods:
		if not _has_fields(good, ["id", "kg", "max"], "Ware"):
			continue
		good.max = int(good.max)
		good.stack = maxi(int(good.get("stack", good.max)), 1)
		goods[good.id] = good
	for job: Dictionary in jobs_data.jobs:
		if not _has_fields(job, ["id", "tool", "minutes", "outputs"], "Arbeit"):
			continue
		if job.tool != "" and not job.tool in tools:
			errors.append("Arbeit '%s': unbekanntes Werkzeug '%s'" % [job.id, job.tool])
		for good: String in job.outputs.keys() + job.get("inputs", {}).keys():
			_need_good(good, "Arbeit '%s'" % job.id)
		# aus json kommen kommazahlen, mengen sind ganz
		for key: String in ["inputs", "outputs"]:
			for good: String in job.get(key, {}):
				job[key][good] = int(job[key][good])
		jobs[job.id] = job
	for building: Dictionary in buildings_data.buildings:
		if not _has_fields(building, ["id", "size", "minutes", "parts"], "Gebäude"):
			continue
		if building.parts.is_empty() and not building.get("field", false) and not building.get("plot", false):
			errors.append("Gebäude '%s': keine Teile" % building.id)
		for part: Dictionary in building.parts:
			if _has_fields(part, ["good", "layer", "boxes"], "Bauteil in '%s'" % building.id):
				_need_good(part.good, "Gebäude '%s'" % building.id)
		if building.has("station") and not building.station.get("recipes", []).all(func(r: Dictionary) -> bool: return jobs.has(r.get("job", ""))):
			errors.append("Gebäude '%s': unbekannte Arbeit" % building.id)
			continue
		buildings[building.id] = building
	for good: String in jobs_data.start_wagon:
		_need_good(good, "startausrüstung")
		start_wagon[good] = int(jobs_data.start_wagon[good])


func materials(building_id: String) -> Dictionary:
	var result := {}
	for part: Dictionary in buildings[building_id].parts:
		result[part.good] = result.get(part.good, 0) + 1
	return result


func minutes_per_part(building_id: String) -> float:
	var building: Dictionary = buildings[building_id]
	return float(building.minutes) / building.parts.size()


func _has_fields(entry: Dictionary, fields: Array, what: String) -> bool:
	for field: String in fields:
		if not entry.has(field):
			errors.append("%s '%s': Feld '%s' fehlt" % [what, entry.get("id", "?"), field])
			return false
	return true


func _need_good(good: String, where: String) -> void:
	if not goods.has(good):
		errors.append("%s: unbekannte Ware '%s'" % [where, good])
