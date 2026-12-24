extends SceneTree
## viehzucht-simulation ohne grafik: ein koppel über viele jahre mit den echten regeln.
## ein besitzer arbeitet täglich 390 minuten: heu im sommer und herbst, scheren, den zuwachs schlachten.
## gezählt werden bestand, heu, verluste und erlös je jahr.
## aufruf: godot --headless --path . -s res://tools/vieh_lauf.gd -- jahre=20 heu=1 rinder=8 schafe=36

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Economy = preload("res://sim/economy.gd")

var years := 20
var with_hay := true
var cattle := 8
var sheep := 36


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"jahre":
				years = int(parts[1])
			"heu":
				with_hay = int(parts[1]) != 0
			"rinder":
				cattle = int(parts[1])
			"schafe":
				sheep = int(parts[1])
	_run.call_deferred()


func _run() -> void:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wagon_storage.counts.clear()
	var id: int = state.start_site("koppel", 0, 0, 0.0)
	state.finish_site(id)
	var herd: Dictionary = state.sites[id].herd
	herd.rind = cattle
	herd.schaf = sheep
	var stock := state.livestock
	var site: RefCounted = state.sites[id]
	var days_in_year: int = state.catalog.days_per_year
	var lost := {"winter": 0, "hard_winter": 0, "starved": 0, "blizzard": 0}
	var born := 0
	var earned := 0.0
	print("jahr  rinder schafe  heu  wolle  geboren  verlust  erlös")
	var year_lost := 0
	var year_born := 0
	var year_earned := 0.0
	for day in years * days_in_year:
		state.new_day(day)
		for event: Dictionary in stock.log:
			if event.kind == "born":
				year_born += event.count
			else:
				lost[event.kind] += event.count
				year_lost += event.count
		stock.log.clear()
		var minutes := 390.0
		while minutes > 0.0:
			var job := _choose(state, id, with_hay)
			if job == "":
				break
			state.set_recipe(id, job)
			if not state.station_ready(id):
				break
			var cost: float = state.catalog.jobs[job].minutes
			state.produce(id, cost)
			minutes -= cost
		# was fertig ist, geht zum händler; das heu bleibt
		var goods := {}
		for good: String in site.output.counts:
			if good != "heu" and Economy.base(state, good) > 0.0:
				goods[good] = site.output.count(good)
		if not goods.is_empty():
			var revenue := Economy.revenue(state, goods)
			year_earned += revenue
			earned += revenue
			for good: String in goods:
				state.market[good] = state.market.get(good, 0.0) + goods[good]
				site.output.remove(good, goods[good])
		if (day + 1) % days_in_year == 0:
			print("%4d  %6d %6d %4d %6.1f %8d %8d %6.1f" % [day / days_in_year + 1865, stock.count(herd, "rind"), stock.count(herd, "schaf"), stock.hay_on_hand(site), herd.wool, year_born, year_lost, year_earned])
			born += year_born
			year_born = 0
			year_lost = 0
			year_earned = 0.0
	print("verluste: %s  geboren: %d  erlös gesamt: %.1f $" % [lost, born, earned])
	quit()


## der besitzer macht, was gerade ansteht.
func _choose(state: WorldState, id: int, hay: bool) -> String:
	var stock := state.livestock
	var herd: Dictionary = state.sites[id].herd
	var need := stock.daily_hay(state, herd) * state.catalog.days_per_season
	for job: String in ["scheren", "rind_schlachten", "schaf_schlachten"]:
		if not stock.blocked(state, id, job) and _surplus(state, id, job):
			return job
	if hay and stock.hay_on_hand(state.sites[id]) < ceili(need * 1.3) and not stock.blocked(state, id, "heu_machen"):
		return "heu_machen"
	return ""


## nur den zuwachs über den zuchtbestand schlachten.
func _surplus(state: WorldState, id: int, job: String) -> bool:
	var herd: Dictionary = state.sites[id].herd
	match job:
		"rind_schlachten":
			return state.livestock.count(herd, "rind") > cattle
		"schaf_schlachten":
			return state.livestock.count(herd, "schaf") > sheep
	return true
