extends "res://tests/test_case.gd"
## kleidung selbst herstellen: wolle oder baumwolle, die schneiderei arbeitet auf anteil (design 9.11).

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Business = preload("res://sim/business.gd")
const Economy = preload("res://sim/economy.gd")
const Carter = preload("res://sim/carter.gd")


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wagon_position = Vector2(-60, 0)
	state.wagon_storage.counts.clear()
	return state


func _village() -> Dictionary:
	var state := _state()
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 7.0 * 60.0
	var store := state.start_site("vorratsschuppen", 0, 0, 0.0)
	state.finish_site(store)
	var tailor := state.start_site("schneiderei", 20, 0, 0.0)
	state.finish_site(tailor)
	var r: RefCounted = people.add_resident(Vector2(2, 4))
	return {"state": state, "people": people, "store": store, "tailor": tailor, "r": r}


func test_wool_and_cotton_come_from_outside() -> void:
	var state := _state()
	for good: String in ["wolle", "baumwolle"]:
		ok(state.catalog.goods.has(good), good + " ist eine ware")
		ok(state.catalog.goods[good].get("import", false), good + " kommt aus bozeman")
		ok(state.catalog.goods[good].price > 0.0, good + " hat einen preis")
		ok(Economy.MERCHANT_STOCK.get(good, 0) > 0, good + " beim händler")


func test_cotton_is_dearer_than_wool_in_1865() -> void:
	# die baumwollpreise der kriegsjahre: etwa 0,80 $ je pfund, wolle weit darunter
	var state := _state()
	var wool: Dictionary = state.catalog.goods.wolle
	var cotton: Dictionary = state.catalog.goods.baumwolle
	ok(cotton.price / float(cotton.kg) > 2.0 * wool.price / float(wool.kg), "baumwolle je kilo mehr als doppelt so teuer")


func test_the_tailor_makes_clothes_from_wool_or_from_cotton() -> void:
	var state := _state()
	var station: Dictionary = state.catalog.buildings.schneiderei.station
	eq(station.order, "schneidern", "auftrag")
	var made := {}
	for recipe: Dictionary in station.recipes:
		var job: Dictionary = state.catalog.jobs[recipe.job]
		eq(job.outputs, {"kleidung": 1}, recipe.job + ": ein satz kleidung")
		made[job.inputs.keys()[0]] = true
	ok(made.has("wolle") and made.has("baumwolle"), "beide rohstoffe")
	eq(station.recipes[0].job, "schneidern_wolle", "wolle ist die erste wahl")


func test_the_tailor_works_for_a_share() -> void:
	var state := _state()
	ok(state.catalog.buildings.schneiderei.get("business", false), "ein betrieb")
	var toll := Business.toll(state, "schneiderei")
	ok(toll > 0.0 and toll < 0.5, "anteil")
	ok("schneiderei" in Business.trades(state), "ein bewohner kann ihn aufmachen")


func test_clothes_can_be_ordered_when_a_tailor_stands() -> void:
	var t := _village()
	ok("schneidern" in t.people.orders(), "auftrag schneidern")
	var state := _state()
	var people := Population.new(state, Population.load_data(), 7)
	ok(not "schneidern" in people.orders(), "ohne schneiderei kein auftrag")


func test_the_tailor_turns_wool_into_clothes() -> void:
	var t := _village()
	var state: WorldState = t.state
	state.sites[t.tailor].input.add("wolle", 1)
	var before: int = state.sites[t.tailor].output.count("kleidung")
	var minutes: float = state.recipe(t.tailor).minutes
	state.produce(t.tailor, minutes)
	eq(state.sites[t.tailor].output.count("kleidung"), before + 1, "ein satz kleidung")
	eq(state.sites[t.tailor].input.count("wolle"), 0, "die wolle ist weg")


func test_the_tailor_can_be_switched_to_cotton() -> void:
	var t := _village()
	var state: WorldState = t.state
	state.set_recipe(t.tailor, "schneidern_baumwolle")
	state.sites[t.tailor].input.add("baumwolle", 1)
	state.produce(t.tailor, state.recipe(t.tailor).minutes)
	eq(state.sites[t.tailor].output.count("kleidung"), 1, "kleidung aus baumwolle")


func test_the_driver_buys_only_what_the_chosen_recipe_needs() -> void:
	var t := _village()
	var state: WorldState = t.state
	state.money = 300.0
	state.storage_of(t.store).add("verpflegung", 40)
	state.wagon_storage.add("brett", 80)
	state.set_wagon_load("brett", true)
	var plan: Dictionary = Carter.plan(state, t.people)
	ok(plan.buy.get("wolle", 0) > 0, "wolle für die schneiderei")
	ok(not plan.buy.has("baumwolle"), "keine baumwolle, solange wolle gewählt ist")
	state.set_recipe(t.tailor, "schneidern_baumwolle")
	plan = Carter.plan(state, t.people)
	ok(plan.buy.get("baumwolle", 0) > 0 and not plan.buy.has("wolle"), "jetzt baumwolle")


func test_a_tailor_keeps_his_share_of_the_clothes() -> void:
	var t := _village()
	var state: WorldState = t.state
	state.sites[t.tailor].business = {"owner": t.r.id, "deal": "pacht", "cash": 5.0, "broke": 0, "sales": 0.0, "season_sales": 0.0}
	state.sites[t.tailor].output.add("kleidung", 10)
	var before: float = state.sites[t.tailor].business.cash
	Business._sell(state, state.sites[t.tailor])
	ok(state.sites[t.tailor].business.cash > before, "sein anteil bringt geld")
	ok(state.sites[t.tailor].output.count("kleidung") <= 7, "der rest liegt vor der tür")
