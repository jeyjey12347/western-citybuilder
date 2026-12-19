extends SceneTree
## saloon-simulation ohne grafik: ein dorf mit 45 bewohnern, fertigem saloon und fertiger waffenschmiede,
## und die echten regeln laufen wochenlang. gezählt werden gläser, einnahmen, kater, schlägereien, schüsse und tote.
## aufruf: godot --headless --path . -s res://tools/saloon_lauf.gd -- tage=98 [ohnewaffen]

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Saloon = preload("res://sim/saloon.gd")

var days := 98
var armed_village := true
var fights: Array = []


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		if parts[0] == "tage":
			days = int(parts[1])
		elif parts[0] == "ohnewaffen":
			armed_village = false
	_run.call_deferred()


func _run() -> void:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wagon_position = Vector2(-60, 0)
	state.wagon_storage.counts.clear()
	var people := Population.new(state, Population.load_data(), 11)
	people.total_minutes = 7.0 * 60.0
	var store: int = state.start_site("vorratsschuppen", 0, 0, 0.0)
	state.finish_site(store)
	var bar: int = state.start_site("saloon", 25, 0, 0.0)
	state.finish_site(bar)
	var smith: int = state.start_site("waffenschmiede", -25, 0, 0.0)
	state.finish_site(smith)
	var shop: int = state.start_site("laden", 0, 25, 0.0)
	state.finish_site(shop)
	people.fill_village(45)
	people.fight.connect(func(event: Dictionary) -> void: fights.append(event))
	var glasses := 0
	var hangovers := 0
	var hurt_days := 0
	var deaths := 0
	var start_count := people.count()
	var takings := 0.0
	var by_weekday := [0, 0, 0, 0, 0, 0, 0]
	for day in days:
		if day % 7 == 0:
			# wochenlohn: jeder bekommt wieder etwas
			for r: RefCounted in people.residents.values():
				r.money = maxf(r.money, 30.0)
			state.storage_of(store).add("verpflegung", 200)
		state.storage_of(bar).add("whiskey", maxi(0, 12 - state.storage_of(bar).count("whiskey")))
		state.storage_of(smith).add("revolver", maxi(0, 6 - state.storage_of(smith).count("revolver")) if armed_village else 0)
		state.storage_of(smith).add("patronen", maxi(0, 30 - state.storage_of(smith).count("patronen")) if armed_village else 0)
		state.storage_of(shop).add("whiskey", maxi(0, 6 - state.storage_of(shop).count("whiskey")))
		var before := fights.size()
		var drinks_before: float = float(state.ledger.today.get("saloon", 0.0)) + float(state.ledger.yesterday.get("saloon", 0.0))
		state.new_day(day)
		while people.total_minutes < (day + 1) * 1440.0:
			people.advance(2.0)
		takings += float(state.ledger.today.get("saloon", 0.0))
		for r: RefCounted in people.residents.values():
			if r.hangover == day:
				hangovers += 1
			if r.hurt_until > day:
				hurt_days += 1
		for i in range(before, fights.size()):
			by_weekday[(day - 1 + 7) % 7] += 1
		if drinks_before < 0.0:
			glasses += 0
	var shots := 0
	for event: Dictionary in fights:
		shots += 1 if event.shot else 0
		deaths += 1 if event.dead else 0
	var guns := 0
	for r: RefCounted in people.residents.values():
		guns += 1 if Saloon.armed(r) else 0
	print("--- saloon-simulation: %d tage (%d wochen), %d bewohner am start, %d am ende ---" % [days, days / 7, start_count, people.count()])
	print("kater (summe bewohner-tage): %d, lädiert (summe bewohner-tage): %d" % [hangovers, hurt_days])
	print("schlägereien: %d, davon schüsse: %d, tote: %d" % [fights.size(), shots, deaths])
	print("schlägereien nach wochentag (0 = montag, 5 = samstag): %s" % [by_weekday])
	print("bewaffnete bewohner am ende: %d" % guns)
	print("saloon-einnahmen insgesamt: %.2f $ (%.2f $ je tag)" % [takings, takings / days])
	print("whiskey im saloon-regal am ende: %d flaschen" % state.storage_of(bar).count("whiskey"))
	quit()
