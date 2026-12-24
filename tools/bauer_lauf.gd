extends SceneTree
## ein bauer mit eigenem hof über viele jahre, mit den echten regeln für betrieb, arbeit und markt.
## aufruf: godot --headless --path . -s res://tools/bauer_lauf.gd -- jahre=10 [alles]

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Business = preload("res://sim/business.gd")

var years := 10
## `alles`: jeden verkaufstag zeigen
var verbose := false


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "alles":
			verbose = true
		if arg.begins_with("jahre="):
			years = int(arg.get_slice("=", 1))
	_run.call_deferred()


func _run() -> void:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wagon_storage.counts.clear()
	state.catalog.buildings.koppel.min_eaters = 0
	for trade: String in Business.trades(state):
		if trade != "koppel":
			state.lockout[trade] = 1000000
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 7.0 * 60.0
	var plot: int = state.start_site("grundstueck", 30, 0, 0.0)
	var r: RefCounted = people.add_resident(Vector2(2, 4))
	r.money = 1000.0
	Business.found(state, people, true)
	state.finish_site(plot)
	var site: RefCounted = state.sites[plot]
	print("gewinn je tag laut gründung %.2f, lohn %.2f, pacht %.2f, kasse %.2f" % [Business.day_profit(state, people, "koppel"), state.wage(), Business.rent(state), site.business.cash])
	print("jahr rinder schafe heu kasse erlös lohn+pacht")
	var sales := 0.0
	var costs := 0.0
	var days: int = state.catalog.days_per_year
	for day in range(1, years * days + 1):
		while people.total_minutes < day * 1440.0:
			people.advance(2.0)
		r.money = maxf(r.money, 50.0)
		state.storage_of(plot)
		state.wagon_storage.add("verpflegung", 3)
		state.new_day(day)
		people.advance(2.0)
		if not state.is_private(plot):
			print("pleite oder weg an tag %d (jahr %d)" % [day, state.year()])
			break
		for event: Dictionary in state.livestock.log:
			print("   tag %d: %s %d %s" % [day, event.kind, event.count, event.species])
		state.livestock.log.clear()
		if verbose and float(site.business.sales) > 0.0:
			print("   tag %d: verkauft für %.2f, rinder %d schafe %d wolle %.1f auftrag %s" % [day, site.business.sales, site.herd.rind, site.herd.schaf, site.herd.wool, state.recipe(plot).job])
		sales += float(site.business.sales)
		costs += state.wage() + Business.rent(state)
		if day % days == 0:
			print("%d %d %d %d %.2f %.2f %.2f" % [state.year() - 1, site.herd.rind, site.herd.schaf, state.livestock.hay_on_hand(site), site.business.cash, sales, costs])
			sales = 0.0
			costs = 0.0
	quit()
