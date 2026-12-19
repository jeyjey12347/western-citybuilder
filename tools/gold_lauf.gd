extends SceneTree
## goldwäsche-simulation ohne grafik: eine mannschaft arbeitet jahrelang am fund, mit den echten regeln.
## gezählt werden unzen je jahreszeit und jahr, restgold, umsatz beim händler und lohnkosten.
## aufruf: godot --headless --path . -s res://tools/gold_lauf.gd -- jahre=5 mann=5

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Economy = preload("res://sim/economy.gd")
const Placer = preload("res://sim/placer.gd")

var years := 5
var crew := 5


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		if parts[0] == "jahre":
			years = int(parts[1])
		elif parts[0] == "mann":
			crew = int(parts[1])
	_run.call_deferred()


func _run() -> void:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wagon_position = Vector2(-60, 0)
	state.wagon_storage.counts.clear()
	state.gold_fields = [{"name": "Testbach", "at": Vector2(40, 0), "radius": 40.0, "grade": 1.0, "total": 4000, "left": 4000}]
	var people := Population.new(state, Population.load_data(), 5)
	people.total_minutes = 7.0 * 60.0
	var store: int = state.start_site("vorratsschuppen", 0, 0, 0.0)
	state.finish_site(store)
	var works: int = state.start_site("goldwaesche", 40, 0, 0.0)
	state.finish_site(works)
	people.fill_village(crew)
	var paid := [0.0]
	people.paid.connect(func(_r: RefCounted, amount: float) -> void: paid[0] += amount)
	var days_in_year: int = state.catalog.days_per_season * 4
	var per_season := {}
	var worked_days := 0
	var total_days := years * days_in_year
	var before := 4000
	for day in total_days:
		for r: RefCounted in people.residents.values():
			r.money = maxf(r.money, 30.0)
			if people.hire(r.id, "waschen") == "":
				people.set_standing(r.id, true)
		state.storage_of(store).add("verpflegung", 40)
		state.money = maxf(state.money, 500.0)
		state.new_day(day)
		while people.total_minutes < (day + 1) * 1440.0:
			people.advance(2.0)
		# der spieler leert den ausgang jeden tag (und verkauft später alles auf einmal)
		state.sites[works].output.remove("goldstaub", state.sites[works].output.count("goldstaub"))
		var left: int = state.gold_fields[0].left
		var key := "jahr %d, jahreszeit %d" % [day / days_in_year + 1, (day % days_in_year) / state.catalog.days_per_season]
		per_season[key] = int(per_season.get(key, 0)) + before - left
		worked_days += 0 if Placer.halted(state, works) else 1
		before = left
	var ounces: int = 4000 - int(state.gold_fields[0].left)
	print("--- goldwäsche-simulation: %d jahre, %d mann ---" % [years, crew])
	for key: String in per_season:
		print("%s: %d unzen" % [key, per_season[key]])
	print("unzen insgesamt: %d, restgold im kies: %d" % [ounces, state.gold_fields[0].left])
	var income: float = Economy.revenue(state, {"goldstaub": ounces})
	print("umsatz beim händler: %.2f $ (%.2f $ je unze im schnitt)" % [income, income / maxf(ounces, 1)])
	print("lohn an die mannschaft: %.2f $ (bergmannslohn %.2f $ je mann und tag), gewinn des spielers: %.2f $" % [paid[0], state.wage_for("waschen"), income - paid[0]])
	var per_man_day: float = float(ounces) / maxf(float(crew) * worked_days * 5.0 / 6.0, 1.0)
	print("tage mit betrieb: %d von %d, rund %.2f unzen je mann und werktag" % [worked_days, total_days, per_man_day])
	quit()
