extends SceneTree
## wie oft treffen räude und rauschbrand eine koppel, und was bringt es, sich zu kümmern?
## aufruf: godot --headless --path . -s res://tools/seuchen_lauf.gd -- [laeufe=20]
## je lauf 1865 bis 1905, jedes jahr wird die herde auf 8 rinder und 36 schafe aufgefüllt. ohne wetter, raubtiere und winter.

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Disease = preload("res://sim/disease.gd")


func _initialize() -> void:
	var runs := 20
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("laeufe="):
			runs = int(arg.get_slice("=", 1))
	for care: bool in [false, true]:
		# je zeitabschnitt: ausbrüche und verluste
		var sums := {}
		var packs := 0
		var wool := 0.0
		for i in runs:
			var state := WorldState.new(Catalog.load_default())
			state.weather.still = true
			state.predators.clear()
			state.height_at = func(_x: float, _z: float) -> float: return 0.0
			state.water_at = func(_x: float, _z: float) -> bool: return false
			state.livestock.hard_years = []
			state.disease_rng.seed = i
			var id := state.start_site("koppel", 0.0, 0.0, 0.0)
			state.finish_site(id)
			var herd: Dictionary = state.sites[id].herd
			for day in range(1, 41 * 60 + 1):
				state.day = day
				if day % 60 == 1:
					herd.schaf = 36
					herd.rind = 8
				state.livestock.new_day(state)
				if herd.wool >= 1.0:
					herd.wool -= 1.0
					wool += 1.0
				var era: String = "1865-74" if state.year() < 1875 else "1875-80" if state.year() < 1881 else "1881-96" if state.year() < 1897 else "1897-05"
				var sum: Dictionary = sums.get_or_add(era, {"scab": 0, "scab_dead": 0, "blackleg": 0, "tote_rinder": 0})
				for event: Dictionary in state.livestock.log:
					if event.kind == "blackleg":
						sum.tote_rinder += event.count
						sum.blackleg += int(herd.dead == event.count)
					elif sum.has(event.kind):
						sum[event.kind] += event.count if event.kind == "scab_dead" else 1
				state.livestock.log.clear()
				if care:
					for job: String in Disease.JOBS:
						if job == "baden" and not Disease.visible(herd) and int(herd.dips) == 0:
							continue
						while not Disease.blocked(state, herd, job):
							Disease.apply(state, state.sites[id], job)
							packs += int(job == "baden")
		print("mit pflege" if care else "ohne pflege")
		for era: String in sums:
			var years: int = {"1865-74": 10, "1875-80": 6, "1881-96": 16, "1897-05": 9}[era]
			var line := "  %s je zehn jahre:" % era
			for kind: String in sums[era]:
				line += " %s %.1f" % [kind, 10.0 * sums[era][kind] / runs / years]
			print(line)
		print("  wolle je jahr %.1f einheiten, räudebad je jahr %.1f pakete" % [wool / runs / 41.0, float(packs) / runs / 41.0])
	quit()
