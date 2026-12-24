extends "res://tests/test_case.gd"
## draußen im tal: fällen, steine, bauen, wild, wagen; die bewohner bleiben in der mitte (design 9.21).

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Economy = preload("res://sim/economy.gd")
const Carter = preload("res://sim/carter.gd")
const Terrain = preload("res://world/terrain.gd")
const LandNear = preload("res://world/land_near.gd")
const MainScene = preload("res://main.tscn")
const PATH := "user://settings_outback_test.cfg"
const FAR := Vector2(2500.0, -600.0)
const KEY := "39:-10:3"


func _new() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.predators.clear()
	return state


# --- fällen und steine ---

func test_a_wild_tree_gives_logs_and_grows_back() -> void:
	var state := _new()
	var changes: Array[String] = []
	state.wild_changed.connect(func(key: String) -> void: changes.append(key))
	near(state.wild_growth(KEY), 1.0, 0.001, "steht")
	ok(not state.fell_wild(KEY, FAR, 1.0), "noch nicht")
	ok(state.fell_wild(KEY, FAR, 10000.0), "gefällt")
	eq(changes, [KEY], "die anzeige erfährt es")
	var logs: Array = state.items.values().filter(func(item: Dictionary) -> bool: return item.good == "stamm")
	eq(logs.size(), int(state.catalog.jobs.faellen.outputs.stamm), "stämme wie in der mitte")
	ok(Vector2(logs[0].x, logs[0].z).distance_to(FAR) < 4.0, "liegen daneben")
	ok(not state.fell_wild(KEY, FAR, 10000.0), "nicht zweimal")
	state.new_day(30)
	near(state.wild_growth(KEY), 0.5, 0.02, "halb nachgewachsen")
	state.new_day(60)
	near(state.wild_growth(KEY), 1.0, 0.001, "wieder ein baum")
	ok(state.wild_felled.is_empty(), "vergessen")


func test_a_wild_rock_runs_out() -> void:
	var state := _new()
	eq(state.wild_stones_left(KEY), 10)
	for i in 10:
		state.inventory.counts.clear()
		ok(state.gather_wild(KEY, FAR, 10000.0), "stein %d" % i)
	eq(state.wild_stones_left(KEY), 0)
	ok(not state.gather_wild(KEY, FAR, 10000.0), "leer")


func test_wild_things_are_saved_and_old_saves_load() -> void:
	var state := _new()
	state.fell_wild(KEY, FAR, 10000.0)
	state.gather_wild("1:2:0", FAR, 10000.0)
	state.home_camp = Vector2(5, 6)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	var copy := _new()
	copy.from_dict(saved)
	near(copy.wild_growth(KEY), 0.0, 0.001)
	eq(copy.wild_stones_left("1:2:0"), 9)
	eq(copy.home_camp, Vector2(5, 6))
	for key: String in ["wild_felled", "wild_rock_taken", "home_camp"]:
		saved.erase(key)
	copy.from_dict(saved)
	near(copy.wild_growth(KEY), 1.0, 0.001)


# --- bauen ---

func test_building_far_out_follows_the_same_rules() -> void:
	var state := _new()
	eq(state.placement_problem("blockhuette", FAR.x, FAR.y, 0.0), "", "erlaubt")
	state.wild_trees_near = func(center: Vector2, _radius: float) -> Array: return [{"key": KEY, "at": center + Vector2(1, 0)}]
	eq(state.placement_problem("blockhuette", FAR.x, FAR.y, 0.0), "PLACE_TREE", "ein baum im weg")
	state.fell_wild(KEY, FAR, 10000.0)
	eq(state.placement_problem("blockhuette", FAR.x, FAR.y, 0.0), "", "gefällt")
	state.wild_rocks_near = func(center: Vector2, _radius: float) -> Array: return [{"key": "1:1:1", "at": center + Vector2(1, 0)}]
	eq(state.placement_problem("blockhuette", FAR.x, FAR.y, 0.0), "PLACE_ROCK", "ein fels im weg")
	eq(state.placement_problem("steinbruch", FAR.x + 6.0, FAR.y, 0.0), "PLACE_ROCK", "hier steht immer einer im weg")
	eq(state.placement_problem("grundstueck", FAR.x, FAR.y, 0.0), "PLACE_ONLY_HOME", "bewohner siedeln nur in der mitte")
	eq(state.placement_problem("zelt", 7449.0, 0.0, 0.0), "PLACE_EDGE", "am rand des tals ist schluss")


func test_a_house_over_a_stump_keeps_it_down() -> void:
	var state := _new()
	state.fell_wild(KEY, FAR, 10000.0)
	state.start_site("blockhuette", FAR.x, FAR.y, 0.0)
	state.new_day(70)
	near(state.wild_growth(KEY), 0.0, 0.001, "unter dem haus wächst nichts")


# --- die bewohner bleiben in der mitte ---

func _village(state: WorldState) -> Population:
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 7.0 * 60.0
	return people


func test_nobody_moves_into_a_far_house_or_works_there() -> void:
	var state := _new()
	var people := _village(state)
	var house := state.start_site("blockhuette", FAR.x, FAR.y, 0.0)
	state.finish_site(house)
	var fire := state.start_site("lagerfeuer", FAR.x + 10.0, FAR.y, 0.0)
	state.finish_site(fire)
	var r: RefCounted = people.add_resident(Vector2(2, 4))
	people.assign_homes()
	ok(r.home != house, "zu weit weg zum wohnen")
	ok(people.camp().length() < 200.0, "der treffpunkt bleibt daheim")
	var mill := state.start_site("saegemuehle", FAR.x + 30.0, FAR.y, 0.0)
	state.finish_site(mill)
	eq(people._missing_for("saegen"), "HIRE_NO_SAWMILL", "eine ferne sägemühle zählt nicht")
	ok(state.near_sites().is_empty(), "nichts in reichweite")


func test_far_stores_are_yours_alone() -> void:
	var state := _new()
	var people := _village(state)
	var shed := state.start_site("vorratsschuppen", FAR.x, FAR.y, 0.0)
	state.finish_site(shed)
	state.storage_of(shed).add("brot", 20)
	eq(state.stock("brot"), 0, "zählt nicht zum vorrat des dorfs")
	eq(state.take_meal(), "", "niemand isst dort")
	eq(people._missing_for("tragen"), "HIRE_NO_STORE", "träger haben hier nichts")
	var home := state.start_site("vorratsschuppen", 20.0, 0.0, 0.0)
	state.finish_site(home)
	state.storage_of(home).add("brot", 5)
	eq(state.stock("brot"), 5, "daheim schon")


func test_builders_do_not_walk_to_a_far_site() -> void:
	var state := _new()
	var people := _village(state)
	state.start_site("zelt", FAR.x, FAR.y, 0.0)
	state.drop("stamm", 20, 5.0, 5.0)
	var r: RefCounted = people.add_resident(Vector2(2, 4))
	r.money = 50.0
	people.hire(r.id, "bauen")
	for i in 240:
		people.advance(2.0)
	ok(r.position.length() < 150.0, "bleibt in der mitte: %s" % r.position)


# --- wagen und händler ---

func test_a_far_wagon_is_out_of_reach_for_the_village() -> void:
	var state := _new()
	state.wagon_position = Vector2(4, 0)
	ok(state.wagon_here(), "steht in der mitte")
	eq(state.wagon_camp(), Vector2(4, 0))
	state.home_camp = Vector2(4, 0)
	state.wagon_position = FAR
	ok(not state.wagon_here(), "zu weit")
	eq(state.wagon_camp(), Vector2(4, 0), "das lager bleibt, wo es war")
	var people := _village(state)
	eq(people._missing_for("fuhrmann"), "HIRE_WAGON_AWAY", "kein fuhrmann")
	state.wagon_storage.add("brett", 5)
	state.merchant = {"day": 0, "stock": {"brot": 5}}
	eq(Economy.problem(state, {"brett": 1}, {}, true), "TRADE_WAGON_FAR", "der händler braucht den wagen")
	eq(Economy.problem(state, {"brett": 1}, {}, false), "", "nach bozeman kommt man von überall")


# --- wild ---

func _prairie(at: Vector2) -> String:
	return "tal" if at.x < 2600.0 else "hang"


func test_herds_appear_around_you_far_out() -> void:
	var state := _new()
	state.wildlife.zone_at = _prairie
	var stock: Dictionary = state.wildlife.stock.duplicate()
	state.wildlife.follow(Vector2.ZERO)
	var home: Array = state.wildlife.herds.keys()
	ok(not home.is_empty(), "daheim gibt es herden")
	state.wildlife.follow(FAR)
	ok(state.wildlife.herds.keys().all(func(id: int) -> bool: return not id in home), "die von daheim sind weg")
	eq(state.wildlife.stock, stock, "der bestand ist derselbe")
	var fits := 0
	for herd: Dictionary in state.wildlife.herds.values():
		var at := Vector2(herd.x, herd.z)
		var gap := at.distance_to(FAR)
		ok(gap >= 150.0 and gap <= 450.0, "%s in %.0f m" % [herd.species, gap])
		if _prairie(at) == state.wildlife.species[herd.species].summer:
			fits += 1
	ok(fits >= state.wildlife.herds.size() - 1, "in ihrem gelände: %d von %d" % [fits, state.wildlife.herds.size()])
	eq(state.wildlife.visible("wapiti"), 18, "so viele wie sonst")


func test_shot_animals_do_not_return_until_you_move_on() -> void:
	var state := _new()
	state.wildlife.zone_at = _prairie
	state.wildlife.follow(FAR)
	var id: int = state.wildlife.animals.keys()[0]
	var species: String = state.wildlife.animals[id].species
	var seen := state.wildlife.visible(species)
	state.wildlife.kill(id)
	state.wildlife.follow(FAR + Vector2(20, 0))
	eq(state.wildlife.visible(species), seen - 1, "kein ersatz auf der stelle")
	state.wildlife.follow(FAR + Vector2(3000, 0))
	eq(state.wildlife.visible(species), seen, "woanders sind andere")


func test_far_herds_flee_beyond_the_old_edge_and_home_herds_stay() -> void:
	var state := _new()
	state.wildlife.herds = {}
	state.wildlife.animals = {}
	var far := state.wildlife.add_herd("wapiti", FAR, 1)
	var home := state.wildlife.add_herd("wapiti", Vector2(120, 0), 1)
	for i in 100:
		state.wildlife.update(0.1, [{"at": Vector2(FAR.x - 10.0, FAR.y), "noise": 1.0}, {"at": Vector2(110, 0), "noise": 1.0}])
	ok(state.wildlife.herds[far].x > FAR.x + 50.0, "läuft weg")
	ok(state.wildlife.herds[home].x <= 140.0, "bleibt in der mitte")


func test_predators_roam_where_you_are() -> void:
	var state := _new()
	state.predators.reset_stock()
	state.predators.data.roam_chance = 1.0
	state.observer = FAR
	state.predators.new_day(state)
	eq(state.predators.packs.size(), 1, "ein rudel")
	var pack: Dictionary = state.predators.packs.values()[0]
	var gap := Vector2(pack.x, pack.z).distance_to(FAR)
	ok(gap > 100.0 and gap < 350.0, "in der gegend: %.0f m" % gap)


# --- gelände: nachbarn finden ---

func test_the_ground_knows_its_trees_by_key() -> void:
	var land := LandNear.new()
	land.setup(Terrain.new(), preload("res://world/land_paint.gd").new(), false)
	var cell := Vector2i(floori(5200.0 / 64.0), 1)
	var first: Array = land.trees_in(cell)[0]
	var at := Vector2(first[0].x, first[0].z)
	var found: Array = land.trees_near(at, 1.0)
	ok(found.any(func(t: Dictionary) -> bool: return t.key == "%d:%d:0" % [cell.x, cell.y] and t.at.distance_to(at) < 0.01), "der erste baum der zelle")
	eq(LandNear.cell_of("-3:12:7"), Vector2i(-3, 12), "zelle aus dem schlüssel")
	land.free()


# --- im spiel ---

func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame
	await tree.process_frame


func _setup() -> Node:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var main: Node = MainScene.instantiate()
	main.settings_path = PATH
	main.save_folder = "user://saves_outback_test"
	tree.root.add_child(main)
	await _frames(30)
	main.state.predators.clear()
	return main


func _done(main: Node) -> void:
	for action: String in ["move_forward", "jog"]:
		Input.action_release(action)
	tree.paused = false
	Engine.max_fps = 0
	main.free()


## stellt die figur vor den nächsten baum im hangwald und schaut ihn an.
func _before_a_tree(main: Node) -> Dictionary:
	main.travel_to(Vector2(5200, 100))
	await _frames(3)
	while not main.valley.settled():
		await _frames(1)
	var best := {}
	for tree_data: Dictionary in main.valley.near.trees_near(Vector2(5200, 100), 60.0):
		if best.is_empty() or tree_data.at.distance_to(Vector2(5200, 100)) < best.at.distance_to(Vector2(5200, 100)):
			best = tree_data
	main.travel_to(best.at + Vector2(0, 1.4))
	main.player.yaw = 0.0
	main.player.pitch = -0.1
	await _frames(5)
	return best


func test_felling_a_tree_in_the_far_forest() -> void:
	var main := await _setup()
	var best := await _before_a_tree(main)
	var target: Dictionary = main.interaction._look_target()
	eq(target.get("kind", ""), "wild_tree", "der baum wird angesehen")
	eq(target.get("key", ""), best.key, "und zwar dieser")
	ok(main.interaction._hint(target) != "", "mit hinweis")
	main.state.loadout.select_item("axt")
	main.interaction.act_use(target, 10000.0)
	near(main.state.wild_growth(best.key), 0.0, 0.05, "gefällt")
	await _frames(5)
	ok(main.interaction._look_target().get("key", "") != best.key, "steht nicht mehr im weg")
	ok(not main.valley.near.tree_stands(best.key), "auch im gelände")
	# der nächste baum wird trotz der lücke richtig erkannt
	for other: Dictionary in main.valley.near.trees_near(best.at, 30.0):
		if other.key != best.key and LandNear.cell_of(other.key) == LandNear.cell_of(best.key):
			main.travel_to(other.at + Vector2(0, 1.4))
			await _frames(4)
			var seen: Dictionary = main.interaction._look_target()
			if seen.get("kind", "") == "wild_tree":
				eq(seen.key, other.key, "der nachbar")
				ok(seen.at.distance_to(other.at) < 0.1, "am richtigen ort")
			break
	# weg und wieder hin: er bleibt gefällt
	main.travel_to(Vector2(0, 0))
	await _frames(5)
	main.travel_to(best.at + Vector2(0, 3))
	await _frames(5)
	ok(not main.valley.near.tree_stands(best.key), "auch nach dem wiederkommen")
	_done(main)


func test_the_wagon_drives_out_and_the_camp_stays() -> void:
	var main := await _setup()
	var state: RefCounted = main.state
	state.wagon_position = Vector2(-60.0, 140.0)
	state.wagon_yaw = -PI / 2.0
	main._place_wagon()
	main.start_driving()
	Input.action_press("move_forward")
	await _frames(700)
	ok(state.wagon_position.y > 146.0, "über die alte grenze: z=%.1f" % state.wagon_position.y)
	ok(not state.wagon_here(), "für die bewohner weg")
	ok(state.wagon_camp().y <= 145.0, "der lagerplatz bleibt in der mitte")
	main.stop_driving()
	_done(main)


func test_a_wagon_does_not_climb_a_cliff() -> void:
	var main := await _setup()
	var p := Terrain.canyon_point(0.4)
	var q := Terrain.canyon_point(0.402)
	var along := (q - p).normalized()
	main.travel_to(p)
	main.state.wagon_position = p
	# quer zum canyon, auf die wand zu
	main.state.wagon_yaw = atan2(-along.x, -along.y)
	main._place_wagon()
	main.start_driving()
	Input.action_press("move_forward")
	await _frames(900)
	var climbed: float = main.map.terrain.height_at(main.state.wagon_position.x, main.state.wagon_position.y) - main.map.terrain.height_at(p.x, p.y)
	ok(climbed < 12.0, "die wand hält ihn auf: %.1f m" % climbed)
	main.stop_driving()
	_done(main)


func test_a_far_cabin_is_built_and_slept_in() -> void:
	var main := await _setup()
	main.travel_to(FAR)
	await _frames(5)
	var state: RefCounted = main.state
	var spot := Vector2.INF
	for i in 60:
		var at := FAR + Vector2.from_angle(i * 2.4) * (4.0 + i)
		if state.placement_problem("blockhuette", at.x, at.y, 0.0) == "":
			spot = at
			break
	ok(spot != Vector2.INF, "ein platz findet sich")
	var id: int = state.start_site("blockhuette", spot.x, spot.y, 0.0)
	state.finish_site(id)
	await _frames(5)
	ok(main.state_view.part_count(id) > 0, "steht da")
	_done(main)
