extends RefCounted
## das wetter im tal (design 9.23). rechnet in ganzen stunden aus der spielzeit und eigenem zufall, kennt keine darstellung.
## klima: monatswerte von bozeman (data/weather.json), fünf spieltage sind ein monat, das jahr beginnt im märz.

const DataLoader = preload("res://core/data_loader.gd")
const PATH := "res://data/weather.json"
const SCHEMA := {"days_per_month": TYPE_INT, "months": TYPE_ARRAY, "kinds": TYPE_DICTIONARY, "snow_per_hour": TYPE_DICTIONARY}
const KINDS: Array[String] = ["klar", "bewoelkt", "regen", "gewitter", "schneefall", "schneesturm", "nebel", "chinook"]
const WET: Array[String] = ["regen", "gewitter", "schneefall", "schneesturm"]
const START_YEAR := 1865
## wechsel der bewölkung zu niederschlag je wechsel, mal nasse tage durch trübe tage des monats (eingestellt mit tests/test_weather.gd)
const WET_RATE := 0.25
const FOG_CHANCE := 0.12
const CHINOOK_CHANCE := 0.018
## so viele tage wetter rechnet ein alter spielstand nach
const CATCH_UP_DAYS := 20

## ein gewitter bringt so oft hagel
const HAIL_CHANCE := 0.04
const NEUTRAL := {"mean": 10.0, "rain": 2, "storm": 0, "hail": false, "flood": 0.0}
## schmelzwasser und regen in den bach, je monat (märz zuerst): die berge tauen im mai und juni
const RUNOFF := [0.8, 1.0, 1.5, 1.4, 0.5, 0.3, 0.3, 0.3, 0.4, 0.4, 0.4, 0.5]
const FLOOD := 1.5

static var _shared := {}

var data := {}
var kind := "klar"
## schneehöhe in cm, nässe des bodens und eis auf dem bach von 0 bis 1
var snow := 0.0
var wet := 0.0
var ice := 0.0
var minutes := 0.0
## stand des bachs: 0 = üblich, ab FLOOD tritt er über die ufer
var flow := 0.0
## was gestern war: mittlere temperatur, stunden mit regen und schneesturm, hagel, höchster stand über dem ufer
var yesterday := NEUTRAL.duplicate()
## für tests und läufe ohne wetter: die zeit geht weiter, sonst ändert sich nichts
var still := false
## harter winter? func(jahr) -> bool, dieselbe antwort wie bei der viehzucht
var is_hard := func(_year: int) -> bool: return false

var _hour := 0
var _left := 10
## luftmasse: abweichung vom monatsmittel, ihr ziel und wie lange es noch gilt; `_push` = chinook oder sturm
var _air := 0.0
var _air_goal := 0.0
var _air_left := 0
var _push := 0.0
var _forced := NAN
var _today := {"sum": 0.0, "hours": 0, "rain": 0, "storm": 0, "hail": false, "flood": 0.0}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	if _shared.is_empty():
		_shared = DataLoader.load_dict(PATH, SCHEMA)
	data = _shared.data
	restart(START_YEAR)


static func errors() -> PackedStringArray:
	if _shared.is_empty():
		_shared = DataLoader.load_dict(PATH, SCHEMA)
	return _shared.errors


## neues spiel: tag 1 beginnt klar und ohne schnee.
func restart(seed_value: int) -> void:
	_rng.seed = seed_value
	kind = "klar"
	snow = 0.0
	wet = 0.0
	ice = 0.0
	minutes = 0.0
	_hour = 0
	_left = 13
	_air = 0.0
	_air_goal = 0.0
	_air_left = 24
	_push = 0.0
	_forced = NAN
	flow = 0.0
	yesterday = NEUTRAL.duplicate()
	_clear_today()


## bringt das wetter auf den stand der spieluhr; sprünge werden stunde für stunde nachgerechnet.
func advance_to(total_minutes: float) -> void:
	minutes = maxf(total_minutes, minutes)
	if still:
		_hour = int(minutes / 60.0)
	while (_hour + 1) * 60.0 <= minutes:
		_hour += 1
		_step()


## für testhilfe und tests: diese art für einen halben tag, auf wunsch mit fester temperatur.
func force(new_kind: String, degrees: float = NAN) -> void:
	kind = new_kind
	_left = 12
	_forced = degrees


func is_wet() -> bool:
	return kind in WET


func look() -> Dictionary:
	return data.kinds[kind]


func month() -> int:
	return _month_at(minutes)


## aussentemperatur in °c.
func temperature() -> float:
	return _temperature_at(minutes)


## was man auf der haut spürt: wind und nässe kühlen aus. unter einem dach zählt nur die luft.
func felt(sheltered: bool) -> float:
	if sheltered:
		return temperature()
	return temperature() - 8.0 * float(look().wind) - (5.0 if kind in ["regen", "gewitter"] else 0.0)


## wie weit der bach über die ufer steht, 0 bis 1.
func flood() -> float:
	return clampf((flow - FLOOD) / 0.6, 0.0, 1.0)


# --- boden ---

## aufgeweichter boden bremst, gefrorener und verschneiter nicht.
func mud() -> float:
	return wet if temperature() > -1.0 and snow < 2.0 else 0.0


func walk_factor() -> float:
	return (1.0 - 0.45 * smoothstep(8.0, 60.0, snow)) * (1.0 - 0.2 * mud())


## arbeit im freien: regen, strenger frost und tiefer schnee bremsen.
func work_factor() -> float:
	var factor := 0.85 if kind in ["regen", "gewitter"] else 1.0
	if temperature() < -10.0:
		factor *= 0.8
	return factor * (1.0 - 0.2 * smoothstep(15.0, 60.0, snow))


func horse_factor() -> float:
	return (1.0 - 0.4 * smoothstep(20.0, 90.0, snow)) * (1.0 - 0.2 * mud())


func wagon_factor() -> float:
	return (1.0 - 0.6 * smoothstep(8.0, 60.0, snow)) * (1.0 - 0.2 * mud())


# --- rechnen ---

func _month_at(at: float) -> int:
	return int(at / 1440.0) / int(data.days_per_month) % 12


func _temperature_at(at: float) -> float:
	if not is_nan(_forced):
		return _forced
	# monatswerte gelten für die mitte des monats, dazwischen gleitet es
	var length := int(data.days_per_month) * 1440.0
	var place := at / length - 0.5
	var first := floori(place)
	var share := place - first
	var a: Dictionary = data.months[posmod(first, 12)]
	var b: Dictionary = data.months[posmod(first + 1, 12)]
	var high := lerpf(float(a.high), float(b.high), share)
	var low := lerpf(float(a.low), float(b.low), share)
	# wolken gleichen tag und nacht aus
	var swing := (high - low) / 2.0 * lerpf(1.15, 0.6, float(look().cloud))
	return (high + low) / 2.0 + swing * cos((fmod(at, 1440.0) / 60.0 - 15.0) / 24.0 * TAU) + _air + _push


func _step() -> void:
	_left -= 1
	if _left <= 0:
		_change()
	_move_air()
	_ground()
	_note()


func _clear_today() -> void:
	_today = {"sum": 0.0, "hours": 0, "rain": 0, "storm": 0, "hail": false, "flood": 0.0}


## führt tagebuch; um mitternacht wird aus heute gestern.
func _note() -> void:
	_today.sum += _temperature_at(_hour * 60.0)
	_today.hours += 1
	_today.rain += int(kind in ["regen", "gewitter"])
	_today.storm += int(kind == "schneesturm")
	_today.flood = maxf(_today.flood, flood())
	if _hour % 24 == 0:
		yesterday = {"mean": _today.sum / _today.hours, "rain": _today.rain, "storm": _today.storm, "hail": _today.hail, "flood": _today.flood}
		_clear_today()


func _hard() -> bool:
	return month() >= 9 and is_hard.call(START_YEAR + _hour / 24 / (int(data.days_per_month) * 12))


func _move_air() -> void:
	_air_left -= 1
	if _air_left <= 0:
		_air_left = _rng.randi_range(24, 96)
		_air_goal = clampf(_rng.randfn(), -2.6, 2.6) * float(data.months[_month_at(_hour * 60.0)].spread) - (float(data.hard_cold) if _hard() else 0.0)
	_air = move_toward(_air, _air_goal, 0.8)
	var goal := 0.0
	if kind == "chinook":
		goal = float(data.chinook_warmth)
	elif kind == "schneesturm":
		goal = -float(data.blizzard_cold)
	_push = move_toward(_push, goal, 2.5)


func _ground() -> void:
	var degrees := _temperature_at(_hour * 60.0)
	var fallen: float = data.snow_per_hour.get(kind, 0.0)
	snow += fallen
	var melted := minf(maxf(degrees - 1.0, 0.0) * float(data.melt_per_degree_hour), snow)
	snow = maxf(snow - melted - snow * float(data.settle_per_hour), 0.0)
	if snow < 0.05:
		snow = 0.0
	wet += float(look().rain) * 0.3 + melted * 0.12
	if melted <= 0.0 and float(look().rain) <= 0.0:
		wet -= 0.012 + maxf(degrees, 0.0) * 0.002 + float(look().wind) * 0.02
	wet = clampf(wet, 0.0, 1.0)
	var running: float = RUNOFF[_month_at(_hour * 60.0)]
	flow = maxf(flow + (float(look().rain) * 0.085 + melted * 0.03) * running * (0.5 + wet) - flow * 0.045, 0.0)
	ice = clampf(ice + (minf(degrees + 3.0, 0.0) * -0.0012 if degrees < 0.0 else -degrees * 0.004), 0.0, 1.0)


func _change() -> void:
	_forced = NAN
	var hour := _hour % 24
	var now: Dictionary = data.months[_month_at(_hour * 60.0)]
	var cold_half: bool = _month_at(_hour * 60.0) >= 7 or _month_at(_hour * 60.0) == 0
	_left = _rng.randi_range(3, 8)
	var roll := _rng.randf()
	if kind in ["klar", "bewoelkt"] and cold_half:
		if hour >= 3 and hour <= 7 and _rng.randf() < FOG_CHANCE:
			kind = "nebel"
			_left = _rng.randi_range(3, 5)
			return
		if _rng.randf() < CHINOOK_CHANCE:
			kind = "chinook"
			_left = _rng.randi_range(6, 18)
			return
	match kind:
		"klar", "nebel", "chinook":
			kind = "bewoelkt" if roll < float(now.cloudy) else "klar"
		"bewoelkt":
			# im sommer entlädt es sich nachmittags
			var ripe := 1.0 if not _warm_month() else (1.5 if hour >= 12 and hour <= 20 else 0.55)
			if roll < float(now.wet) / float(now.cloudy) * WET_RATE * ripe:
				_begin_wet(hour)
			else:
				kind = "bewoelkt" if _rng.randf() < float(now.cloudy) else "klar"
		_:
			if roll < 0.2:
				_begin_wet(hour)
			else:
				kind = "bewoelkt"


## mai bis september
func _warm_month() -> bool:
	var at := _month_at(_hour * 60.0)
	return at >= 2 and at <= 6


func _begin_wet(hour: int) -> void:
	var at := _hour * 60.0
	var month_now := _month_at(at)
	kind = "bewoelkt"
	if _temperature_at(at) <= 1.0:
		var fierce := month_now >= 8 or month_now <= 1
		var chance := float(data.blizzard_chance_hard if _hard() else data.blizzard_chance)
		if fierce and _rng.randf() < chance:
			kind = "schneesturm"
			_left = _rng.randi_range(8, 20)
		else:
			kind = "schneefall"
	elif _warm_month() and hour >= 12 and hour <= 21 and _rng.randf() < 0.75:
		kind = "gewitter"
		_today.hail = _today.hail or _rng.randf() < HAIL_CHANCE
		_left = _rng.randi_range(1, 4)
	else:
		kind = "regen"


# --- speichern ---

func to_dict() -> Dictionary:
	# der zufall ist eine 64-bit-zahl, json würde sie runden
	return {
		"kind": kind, "snow": snow, "wet": wet, "ice": ice, "hour": _hour, "minutes": minutes, "left": _left,
		"air": _air, "air_goal": _air_goal, "air_left": _air_left, "push": _push,
		"flow": flow, "yesterday": yesterday.duplicate(), "today": _today.duplicate(),
		"seed": str(_rng.seed), "state": str(_rng.state),
	}


## `now` = spielminuten des spielstands; ohne gespeichertes wetter werden die letzten tage nachgerechnet.
func from_dict(saved: Dictionary, now: float) -> void:
	if not saved.has("kind") or not saved.kind in KINDS:
		var seed_value := int(_rng.seed)
		restart(seed_value)
		_hour = maxi(int(now / 60.0) - CATCH_UP_DAYS * 24, 0)
		advance_to(now)
		return
	kind = saved.kind
	snow = maxf(float(saved.snow), 0.0)
	wet = clampf(float(saved.wet), 0.0, 1.0)
	ice = clampf(float(saved.ice), 0.0, 1.0)
	minutes = float(saved.minutes)
	_hour = int(saved.hour)
	_left = int(saved.left)
	_air = float(saved.air)
	_air_goal = float(saved.air_goal)
	_air_left = int(saved.air_left)
	_push = float(saved.push)
	_forced = NAN
	flow = maxf(float(saved.get("flow", 0.0)), 0.0)
	yesterday = _diary(saved.get("yesterday", {}), NEUTRAL)
	_clear_today()
	_today = _diary(saved.get("today", {}), _today)
	_rng.seed = String(saved.seed).to_int()
	_rng.state = String(saved.state).to_int()


## json kennt keine ganzen zahlen: jedes feld bekommt die art zurück, die es im muster hat.
func _diary(saved: Dictionary, pattern: Dictionary) -> Dictionary:
	var result := pattern.duplicate()
	for key: String in pattern:
		if saved.has(key):
			result[key] = type_convert(saved[key], typeof(pattern[key]))
	return result
