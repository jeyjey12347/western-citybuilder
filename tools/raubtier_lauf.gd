extends SceneTree
## verluste durch raubtiere über viele jahre, je schutz. die herde wird jeden morgen wieder aufgefüllt.
## aufruf: godot --headless --path . -s res://tools/raubtier_lauf.gd -- jahre=100

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")

var years := 100


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("jahre="):
			years = int(arg.get_slice("=", 1))
	_run.call_deferred()


func _run() -> void:
	print("schutz: angriffe, rinder, schafe je jahr (8 rinder, 36 schafe)")
	for setup: Array in [[], ["hund"], ["hirte"], ["pferch"], ["hund", "hirte"], ["hund", "pferch"], ["hund", "pferch", "hirte"]]:
		var state := WorldState.new(Catalog.load_default())
		state.height_at = func(_x: float, _z: float) -> float: return 0.0
		state.water_at = func(_x: float, _z: float) -> bool: return false
		state.trees = []
		state.rocks = []
		state.wagon_position = Vector2(-120, -120)
		var id: int = state.start_site("koppel", 0, 0, 0.0)
		state.finish_site(id)
		if "pferch" in setup:
			state.finish_site(state.start_site("pferch", 42, 0, 0.0))
		var herd: Dictionary = state.sites[id].herd
		herd.dog = "hund" in setup
		var raids := 0
		var lost := {"rind": 0, "schaf": 0}
		for day in range(1, years * state.catalog.days_per_year + 1):
			herd.rind = 8
			herd.schaf = 36
			if "hirte" in setup:
				state.tended[id] = day
			state.day = day
			state.predators.raid(state, state.sites[id])
			for event: Dictionary in state.predators.log:
				if int(event.count) > 0:
					raids += 1
					lost[event.victim] += int(event.count)
			state.predators.log.clear()
			state.predators.packs.clear()
		print("%-22s %.2f  %.2f  %.2f" % [", ".join(setup) if not setup.is_empty() else "keiner", raids / float(years), lost.rind / float(years), lost.schaf / float(years)])
	quit()
