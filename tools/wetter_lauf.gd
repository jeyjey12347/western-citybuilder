extends SceneTree
## 41 jahre wetter in zahlen: nasse tage, temperatur, schnee, stürme. aufruf:
## godot --headless --path . -s res://tools/wetter_lauf.gd

const Weather = preload("res://sim/weather.gd")
const Catalog = preload("res://sim/catalog.gd")
const Livestock = preload("res://sim/livestock.gd")
const YEARS := 41


func _initialize() -> void:
	var weather := Weather.new()
	var livestock := Livestock.new(Catalog.load_default().livestock)
	weather.is_hard = livestock.is_hard
	var wet := {}
	var warmth := {}
	var kinds := {}
	var depths := [[], []]
	var storms := 0
	var coldest := 99.0
	var warmest := -99.0
	var before := ""
	for day in YEARS * 60:
		var month := day % 60 / 5
		var any := false
		var depth := 0.0
		for hour in 24:
			weather.advance_to(day * 1440.0 + hour * 60.0)
			any = any or weather.is_wet()
			var degrees := weather.temperature()
			warmth[month] = warmth.get(month, 0.0) + degrees / 24.0
			kinds[weather.kind] = kinds.get(weather.kind, 0) + 1
			storms += int(weather.kind == "schneesturm" and before != "schneesturm")
			before = weather.kind
			depth = maxf(depth, weather.snow)
			coldest = minf(coldest, degrees)
			warmest = maxf(warmest, degrees)
		wet[month] = wet.get(month, 0) + int(any)
		if month >= 9:
			depths[int(livestock.is_hard(1865 + day / 60))].append(depth)
	var names := ["märz", "april", "mai", "juni", "juli", "august", "september", "oktober", "november", "dezember", "januar", "februar"]
	for month in 12:
		var days := YEARS * 5
		print("%s: nasse tage %.0f %% (soll %.0f %%), im mittel %.1f °c" % [names[month], 100.0 * wet[month] / days, 100.0 * weather.data.months[month].wet, warmth[month] / days])
	print("stunden je art: ", kinds)
	print("schneestürme: %d in %d jahren, kälteste stunde %.0f °c, wärmste %.0f °c" % [storms, YEARS, coldest, warmest])
	for hard in 2:
		var list: Array = depths[hard]
		list.sort()
		if not list.is_empty():
			print("schnee im %s winter: meist %.0f cm, höchstens %.0f cm (%d winter)" % [["üblichen", "harten"][hard], list[list.size() / 2], list[-1], list.size() / 15])
	quit()
