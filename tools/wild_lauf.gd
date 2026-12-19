extends SceneTree
## wie viel jagd hält das wild aus? aufruf: godot --headless --path . -s res://tools/wild_lauf.gd -- jahre=20
## je jagddruck (erlegte wapiti je jahr, dazu halb so viele maultierhirsche und gabelböcke) wird der bestand gezählt.

const Catalog = preload("res://sim/catalog.gd")
const Wildlife = preload("res://sim/wildlife.gd")


func _initialize() -> void:
	var years := 20
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("jahre="):
			years = int(arg.substr(6))
	var catalog := Catalog.load_default()
	print("jahre: %d, bestand zu beginn: %s" % [years, str(_start(catalog))])
	print("erlegt je jahr (wapiti/hirsch/bock) → bestand nach 5, 10 und %d jahren, fleisch in kg je jahr" % years)
	for pressure: int in [0, 1, 2, 4, 8, 12, 20, 40]:
		var wild := Wildlife.new(catalog.wildlife)
		wild.populate(Vector2.INF)
		var snapshots := []
		var meat := 0.0
		for year in years:
			for season in [0, 1, 2, 3]:
				wild.on_season(season)
				wild.new_day(Vector2.INF)
			for species: String in wild.species:
				var take := pressure if species == "wapiti" else int(pressure / 2)
				for i in take:
					var ids: Array = wild.animals.keys().filter(func(key: int) -> bool: return wild.animals[key].species == species)
					if ids.is_empty():
						break
					wild.kill(ids[0])
					meat += float(wild.species[species].meat) * 10.0
					wild.new_day(Vector2.INF)
			if year + 1 in [5, 10, years]:
				snapshots.append(_counts(wild))
		print("%3d/%2d/%2d → %s   fleisch %.0f kg je jahr" % [pressure, int(pressure / 2), int(pressure / 2), "  ".join(snapshots.map(func(entry: Dictionary) -> String: return "%d/%d/%d" % [entry.wapiti, entry.maultierhirsch, entry.gabelbock])), meat / years])
	quit()


func _start(catalog: RefCounted) -> Dictionary:
	var result := {}
	for id: String in catalog.wildlife:
		result[id] = int(catalog.wildlife[id].start)
	return result


func _counts(wild: Wildlife) -> Dictionary:
	return {"wapiti": wild.stock.wapiti, "maultierhirsch": wild.stock.maultierhirsch, "gabelbock": wild.stock.gabelbock}
