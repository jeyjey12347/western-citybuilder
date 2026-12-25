extends SceneTree
## wie geht ein brand aus? viele brände in einem kleinen dorf, je nach abstand der häuser, wasser, wind und helfern.
## aufruf: godot --headless --path . -s res://tools/feuer_lauf.gd -- [braende=20]

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Blaze = preload("res://sim/blaze.gd")

const CASES := [
	{"name": "kleines lager am bach, 4 leute", "people": 4, "gap": 14.0, "creek": 25.0, "well": false, "wind": false},
	{"name": "dasselbe, du mit eimer alle 12 min", "people": 4, "gap": 14.0, "creek": 25.0, "well": false, "wind": false, "you": 12},
	{"name": "du allein, eimer alle 12 min", "people": 0, "gap": 14.0, "creek": 25.0, "well": false, "wind": false, "you": 12},
	{"name": "du allein, eimer alle 6 min", "people": 0, "gap": 14.0, "creek": 25.0, "well": false, "wind": false, "you": 6},
	{"name": "kleines lager weit weg vom wasser", "people": 4, "gap": 14.0, "creek": 200.0, "well": false, "wind": false},
	{"name": "dorf, brunnen, locker, windstill", "people": 16, "gap": 16.0, "creek": 200.0, "well": true, "wind": false},
	{"name": "dorf, brunnen, dicht, windstill", "people": 16, "gap": 7.5, "creek": 200.0, "well": true, "wind": false},
	{"name": "dorf, brunnen, dicht, sturm", "people": 16, "gap": 7.5, "creek": 200.0, "well": true, "wind": true},
	{"name": "dorf ohne wasser, dicht, sturm", "people": 16, "gap": 7.5, "creek": 200.0, "well": false, "wind": true},
	{"name": "dorf ohne wasser, locker, sturm", "people": 16, "gap": 16.0, "creek": 200.0, "well": false, "wind": true},
]


func _initialize() -> void:
	var fires := 20
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("braende="):
			fires = int(arg.get_slice("=", 1))
	for case: Dictionary in CASES:
		var lost := 0
		var saved := 0
		var worst := 0
		var minutes := 0
		var damage := 0.0
		for i in fires:
			var state := WorldState.new(Catalog.load_default())
			state.height_at = func(_x: float, _z: float) -> float: return 0.0
			state.water_at = func(_x: float, _z: float) -> bool: return false
			state.creek_gap = func(_x: float, _z: float) -> float: return case.creek
			state.weather.still = true
			state.weather.force("chinook" if case.wind else "klar", 12.0)
			state.fire_rng.seed = i
			var homes: Array = []
			for k in 9:
				var id: int = state.start_site("blockhuette", (k % 3 - 1) * case.gap, (k / 3 - 1) * case.gap, 0.0)
				state.finish_site(id)
				homes.append(id)
			if case.well:
				state.finish_site(state.start_site("brunnen", case.gap * 1.5 + 4.0, 0.0, 0.0))
			var people := Population.new(state, Population.load_data(), i)
			people.total_minutes = (10.0 if i % 2 == 0 else 23.5) * 60.0
			for k in int(case.people):
				people.add_resident(Vector2((k % 4) * 6.0 - 9.0, (k / 4) * 6.0 - 9.0))
			Blaze.ignite(state, homes[i % 9])
			var spent := 0
			while state.has_fire() and spent < 1000:
				people.advance(1.0)
				spent += 1
				# du merkst es mit dem alarm und trägst dann eimer um eimer
				if state.fire_alarm and spent % int(case.get("you", 100000)) == 0 and not state.burning().is_empty():
					state.bucket = true
					state.throw_bucket(state.burning()[0].id)
			var gone := homes.filter(func(id: int) -> bool: return not state.sites.has(id)).size()
			lost += gone
			worst = maxi(worst, gone)
			saved += int(gone == 0)
			minutes += spent
			for id: int in homes:
				if state.sites.has(id):
					damage += 100.0 - state.sites[id].condition
		print("%-36s ohne verlust %2d von %d, verlorene häuser im mittel %.1f, höchstens %d von 9, dauer %d min, schaden am rest %.0f" % [case.name, saved, fires, float(lost) / fires, worst, minutes / fires, damage / fires])
	quit()
