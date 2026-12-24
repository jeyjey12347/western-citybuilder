extends "res://tests/test_case.gd"
## das große tal: kacheln, fester boden, mitwandernder nullpunkt, grenzen, orte (design 9.20).

const Terrain = preload("res://world/terrain.gd")
const LandPaint = preload("res://world/land_paint.gd")
const LandTiles = preload("res://world/land_tiles.gd")
const LandNear = preload("res://world/land_near.gd")
const Jobs = preload("res://world/jobs.gd")
const Placement = preload("res://sim/placement.gd")
const MainScene = preload("res://main.tscn")
const PATH := "user://settings_valley_test.cfg"
## ein flaches stück prärie, 2,5 km von der mitte
const FAR := Vector2(2500.0, -600.0)


# --- kacheln ---

func test_tiles_cover_everything_once_fine_near_coarse_far() -> void:
	for at: Vector2 in [Vector2.ZERO, FAR, Vector2(-7300, 7300)]:
		var wanted := LandTiles.wanted_tiles(at)
		var area := 0.0
		for key: Vector3 in wanted:
			area += key.z * key.z
			if at.x >= key.x and at.x < key.x + key.z and at.y >= key.y and at.y < key.y + key.z:
				eq(key.z, 64.0, "unter der figur am feinsten")
		near(area, LandTiles.ROOT * LandTiles.ROOT, 1.0, "lückenlos und nichts doppelt")
		ok(wanted.size() < 260, "nicht zu viele: %d" % wanted.size())


func test_a_tile_follows_the_ground() -> void:
	var tiles := LandTiles.new()
	var terrain := Terrain.new()
	tiles.setup(terrain, LandPaint.new())
	var arrays: Array = tiles._compute(Vector3(2496.0, -640.0, 64.0))
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in [0, 40, 500, 1088]:
		near(vertices[i].y, terrain.height_at(2496.0 + vertices[i].x, -640.0 + vertices[i].z), 0.01, "punkt %d" % i)
	ok(arrays[Mesh.ARRAY_NORMAL][500].y > 0.5, "normale zeigt nach oben")
	arrays = tiles._compute(Vector3(0.0, 0.0, 64.0))
	ok(arrays[Mesh.ARRAY_VERTEX][500].y < -5.0, "unter der mitte versenkt")
	tiles.free()


func test_no_hole_appears_while_tiles_change() -> void:
	var tiles := LandTiles.new()
	tree.root.add_child(tiles)
	tiles.setup(Terrain.new(), LandPaint.new())
	# das große rundherum gibt es schon, jetzt kommt das feine
	var old := Vector3(-8192.0, -8192.0, 16384.0)
	tiles._wanted = {old: 0.0}
	tiles._show(old, tiles._compute(old))
	tiles._wanted = {}
	for corner: Vector2 in [Vector2(-8192, -8192), Vector2(0, -8192), Vector2(-8192, 0), Vector2(0, 0)]:
		tiles._wanted[Vector3(corner.x, corner.y, 8192.0)] = 0.0
	var keys := tiles._wanted.keys()
	for i in 3:
		tiles._show(keys[i], tiles._compute(keys[i]))
		tiles._swap()
		ok(tiles._tiles.has(old) and tiles._tiles[old].visible, "das alte bleibt, bis alles neue da ist")
		ok(not tiles._tiles[keys[i]].visible, "nicht doppelt")
	tiles._show(keys[3], tiles._compute(keys[3]))
	tiles._swap()
	ok(not tiles._tiles.has(old), "jetzt weg")
	eq(tiles._tiles.values().filter(func(n: Node3D) -> bool: return n.visible).size(), 4, "vier neue")
	tiles.free()


func test_a_cell_always_grows_the_same_trees() -> void:
	var near_land := LandNear.new()
	near_land.setup(Terrain.new(), LandPaint.new(), false)
	var key := Vector2i(floori(5200.0 / 64.0), 1)
	var first: Array = near_land.trees_in(key)
	ok(first.size() > 15, "wald: %d bäume" % first.size())
	eq(str(first), str(near_land.trees_in(key)), "immer gleich")
	for cx in range(-3, 3):
		for cz in range(-3, 3):
			for tree_data: Array in near_land.trees_in(Vector2i(cx, cz)):
				ok(not Terrain.is_home(tree_data[0].x, tree_data[0].z), "keiner in der mitte")
	near_land.free()


func test_jobs_return_results_one_by_one() -> void:
	var jobs := Jobs.new()
	for i in 5:
		jobs.add(i, func() -> int: return i * i)
	jobs.add(3, func() -> int: return -1)
	var found := {}
	for i in 2000:
		var ready := jobs.poll()
		if not ready.is_empty():
			found[ready[0]] = ready[1]
		if jobs.idle():
			break
		OS.delay_usec(500)
	eq(found, {0: 0, 1: 1, 2: 4, 3: 9, 4: 16}, "alles einmal")
	jobs.add("a", func() -> int: return 1)
	jobs.keep_only({})
	ok(jobs.idle(), "nicht mehr gebraucht")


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
	main.save_folder = "user://saves_valley_test"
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


func test_you_can_walk_out_of_the_old_map() -> void:
	var main := await _setup()
	main.travel_to(Vector2(20.0, 146.0))
	main.player.yaw = PI
	Input.action_press("move_forward")
	Input.action_press("jog")
	await _frames(330)
	ok(main.player.position.z > 155.0, "draußen bei z=%.1f" % main.player.position.z)
	near(main.player.position.y, main.map.terrain.height_at(main.player.position.x, main.player.position.z), 0.4, "auf dem boden")
	_done(main)


func test_the_ground_holds_far_out_and_the_origin_moves_along() -> void:
	var main := await _setup()
	main.travel_to(FAR)
	await _frames(40)
	var p: Vector3 = main.player.position
	near(p.x, FAR.x, 0.5, "die weltkoordinate bleibt")
	near(p.y, main.map.terrain.height_at(p.x, p.z), 0.2, "steht auf dem boden")
	ok(main.player.is_on_floor(), "boden")
	ok(Vector2(main.player.global_position.x, main.player.global_position.z).length() < 1000.0, "nahe am nullpunkt: %s" % main.player.global_position)
	ok(main.player.camera.global_position.distance_to(main.player.global_position) < 3.0, "kamera bei der figur")
	main.travel_to(Vector2(0, 0))
	await _frames(10)
	near(main.world.position.x, 0.0, 0.001, "zurück in der mitte")
	_done(main)


func test_looking_shooting_and_building_work_after_the_shift() -> void:
	var main := await _setup()
	main.travel_to(FAR)
	await _frames(20)
	var state: RefCounted = main.state
	state.inventory.add("gewehr", 1)
	state.inventory.add("patronen", 1)
	state.wildlife.spread_degrees = 0.0
	var ahead := FAR + Vector2(0.0, -30.0)
	state.wildlife.add_herd("wapiti", ahead, 1)
	var body := Vector3(ahead.x, main.map.terrain.height_at(ahead.x, ahead.y) + 0.8, ahead.y)
	var way: Vector3 = body - (main.player.position + Vector3(0.0, main.player.eye_height, 0.0))
	main.player.yaw = atan2(-way.x, -way.z)
	main.player.pitch = asin(way.normalized().y)
	state.sync_loadout()
	state.loadout.select_item("gewehr")
	main.interaction.shoot()
	eq(state.carcasses.size(), 1, "getroffen")
	main.player.pitch = -0.6
	await _frames(3)
	var spot: Vector3 = main.interaction._placement_target()
	ok(Vector2(spot.x, spot.z).distance_to(FAR) < 12.0, "bauplan vor der figur: %s" % spot)
	eq(state.placement_problem("zelt", spot.x, spot.z, 0.0), "PLACE_EDGE", "gebaut wird erst einmal nur in der mitte")
	_done(main)


func test_riding_far_out_and_saving_there() -> void:
	var main := await _setup()
	main.travel_to(FAR)
	await _frames(10)
	ok(main.state.horse.position.distance_to(FAR) < 5.0, "das pferd kommt mit")
	main.mount()
	Input.action_press("move_forward")
	Input.action_press("jog")
	await _frames(200)
	ok(main.state.horse.position.distance_to(FAR) > 6.0, "geritten")
	eq(main.save_to_slot("quick"), "")
	var there: Vector2 = main.state.horse.position
	Input.action_release("move_forward")
	Input.action_release("jog")
	main.dismount(true)
	main.travel_to(Vector2(0, 0))
	eq(main.load_slot("quick"), "")
	await _frames(20)
	ok(Vector2(main.player.position.x, main.player.position.z).distance_to(there) < 4.0, "wieder dort")
	near(main.player.position.y, main.map.terrain.height_at(main.player.position.x, main.player.position.z), 0.3, "auf dem boden")
	_done(main)


func test_the_world_ends_softly() -> void:
	var main := await _setup()
	main.travel_to(Vector2(Terrain.creek_x(-7380.0) + 60.0, -7380.0))
	main.player.yaw = 0.0
	Input.action_press("move_forward")
	Input.action_press("jog")
	await _frames(500)
	near(main.player.position.z, -main.WORLD_EDGE, 0.5, "hier ist schluss")
	_done(main)


func test_places_are_found_once_and_saved() -> void:
	var main := await _setup()
	var mine := Terrain.MINE
	main.travel_to(mine + Vector2(10, 0))
	await _frames(5)
	ok(main.state.known_places.has("mine"), "stollen entdeckt")
	ok(main.hud.message_text() == main.tr("PLACE_FOUND_mine"), "meldung: " + main.hud.message_text())
	ok(main.hud.compass_text().contains("km"), "weg zurück: " + main.hud.compass_text())
	var copy: Dictionary = JSON.parse_string(JSON.stringify(main.state.to_dict()))
	main.state.known_places = {}
	main.state.from_dict(copy)
	ok(main.state.known_places.has("mine"), "gespeichert")
	main.travel_to(Vector2(0, 0))
	await _frames(5)
	eq(main.hud.compass_text(), "", "in der mitte braucht es keinen")
	_done(main)


func test_waking_up_after_a_collapse_brings_the_horse_home() -> void:
	var main := await _setup()
	main.travel_to(FAR)
	main.collapse()
	ok(Vector2(main.player.position.x, main.player.position.z).length() < 200.0, "beim wagen")
	ok(main.state.horse.position.length() < 200.0, "das pferd auch")
	_done(main)


func test_the_wagon_stays_near_the_settlement() -> void:
	var main := await _setup()
	main.state.wagon_position = Vector2(-60.0, Placement.EDGE - 6.0)
	main.state.wagon_yaw = -PI / 2.0
	main._place_wagon()
	main.start_driving()
	Input.action_press("move_forward")
	await _frames(500)
	ok(main.state.wagon_position.y <= Placement.EDGE, "bei z=%.1f" % main.state.wagon_position.y)
	main.stop_driving()
	_done(main)


func test_haulers_leave_things_lying_far_out() -> void:
	var main := await _setup()
	main.state.drop("brett", 5, FAR.x, FAR.y)
	var r: RefCounted = main.population.add_resident(Vector2(0, 0))
	eq(main.population.reachable(FAR), false, "zu weit")
	ok(main.population.reachable(Vector2(20, 20)), "in der mitte ja")
	_done(main)
