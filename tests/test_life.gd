extends "res://tests/test_case.gd"

const MainScene = preload("res://main.tscn")
const PATH := "user://settings_life_test.cfg"


func _setup() -> Node:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var main: Node = MainScene.instantiate()
	main.settings_path = PATH
	main.save_folder = "user://saves_life_test"
	tree.root.add_child(main)
	await _frames(30)
	return main


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame
	await tree.process_frame


func _done(main: Node) -> void:
	for action: String in ["move_forward"]:
		Input.action_release(action)
	tree.paused = false
	Engine.max_fps = 0
	main.free()


func test_time_makes_the_player_thirsty() -> void:
	var main := await _setup()
	var before: float = main.state.needs.values.water
	await _frames(120)
	ok(main.state.needs.values.water < before, "kein durst")
	_done(main)


func test_eating_from_the_inventory() -> void:
	var main := await _setup()
	main.state.needs.values.food = 20.0
	main.state.inventory.add("verpflegung", 2)
	main.eat("verpflegung")
	near(main.state.needs.values.food, 70.0, 0.5, "satt")
	eq(main.state.inventory.count("verpflegung"), 1, "eine gegessen")
	_done(main)


func test_drinking_at_the_creek() -> void:
	var main := await _setup()
	main.state.needs.values.water = 5.0
	main.interaction.act_interact({"kind": "water"})
	near(main.state.needs.values.water, 100.0, 0.5, "getrunken")
	_done(main)


func test_sleeping_skips_to_the_morning() -> void:
	var main := await _setup()
	main.clock.total_minutes = 21.0 * 60.0
	main.state.needs.values.rest = 20.0
	var p: Vector3 = main.player.position
	var site: int = main.state.start_site("zelt", p.x + 3.0, p.z - 4.0, 0.0)
	main.state.inventory.add("plane", 1)
	ok(main.state.build(site, 0, 100.0), "zelt steht nicht")
	main.interaction.act_interact({"kind": "building", "site": site})
	eq([main.clock.hour(), main.clock.day_index()], [6, 1], "aufgewacht")
	ok(main.state.needs.values.rest > 95.0, "nicht ausgeruht: %.0f" % main.state.needs.values.rest)
	ok(main.state.needs.values.health > 0.0, "tot im schlaf")
	_done(main)


func test_sleeping_is_refused_when_not_tired() -> void:
	var main := await _setup()
	var time: float = main.clock.total_minutes
	main.sleep()
	near(main.clock.total_minutes, time, 1.0, "trotzdem geschlafen")
	_done(main)


func test_a_fire_keeps_warm() -> void:
	var main := await _setup()
	var p: Vector3 = main.player.position
	ok(not main.is_warm(), "warm ohne feuer")
	var site: int = main.state.start_site("lagerfeuer", p.x + 2.5, p.z, 0.0)
	for part in 2:
		main.state.inventory.add("stamm", 1)
		main.state.build(site, part, 100.0)
	ok(main.is_warm(), "kalt neben dem feuer")
	_done(main)


func test_collapsing_wakes_up_at_the_wagon() -> void:
	var main := await _setup()
	main.state.inventory.add("stamm", 1)
	main.state.needs.values.health = 0.0
	main.player.position = Vector3(40, 2, 40)
	var day: int = main.clock.day_index()
	await _frames(5)
	eq(main.state.money, 162.0, "zehn prozent")
	eq(main.state.inventory.counts, {}, "getragenes weg")
	ok(main.clock.day_index() == day + 1, "kein tag vergangen")
	ok(main.player.position.distance_to(main.wagon.position) < 4.0, "nicht beim wagen")
	ok(main.state.needs.values.health >= 50.0, "gesundheit")
	_done(main)


func test_top_view_shows_from_above_and_returns() -> void:
	var main := await _setup()
	var at: Vector3 = main.player.position
	main.top_view.open()
	await _frames(3)
	ok(main.top_view.active and main.top_view.camera.current, "keine ansicht von oben")
	ok(main.top_view.camera.global_position.y > at.y + 15.0, "nicht oben")
	Input.action_press("move_forward")
	await _frames(30)
	near(main.player.position.distance_to(at), 0.0, 0.05, "figur läuft mit")
	ok(main.top_view.focus.distance_to(at) > 3.0, "kamera steht")
	Input.action_release("move_forward")
	main.top_view.close()
	await _frames(3)
	ok(main.player.camera.current, "nicht zurück")
	_done(main)


func test_pausing_in_the_top_view() -> void:
	var main := await _setup()
	main.top_view.open()
	main.top_view.toggle_pause()
	var time: float = main.clock.total_minutes
	await _frames(30)
	eq(main.clock.total_minutes, time, "zeit läuft")
	main.top_view.close()
	ok(not tree.paused, "bleibt pausiert")
	_done(main)


func test_placing_from_above() -> void:
	var main := await _setup()
	var p: Vector3 = main.player.position
	main.top_view.open()
	main.interaction.begin_placement("lagerfeuer")
	main.top_view.focus = Vector3(p.x - 10.0, p.y, p.z - 6.0)
	await _frames(5)
	eq(main.interaction.placement_problem, "", "grund")
	main.interaction.confirm_placement()
	eq(main.state.sites.size(), 1, "nicht gesetzt")
	var at: Vector2 = main.state.sites.values()[0].position
	near(at.x, p.x - 10.0, 0.5, "ort x")
	near(at.y, p.z - 6.0, 0.5, "ort z")
	main.top_view.close()
	_done(main)


func test_new_keys_are_listed() -> void:
	var main := await _setup()
	for action: String in ["top_view", "interact", "build", "inventory"]:
		ok(action in main.settings.bindings.actions(), "taste fehlt: " + action)
	_done(main)


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	tree.root.push_input(event)
	await _frames(3)


func test_building_works_while_the_top_view_is_paused() -> void:
	var main := await _setup()
	var p: Vector3 = main.player.position
	main.top_view.open(p, 0.0)
	await _press("jump")
	ok(tree.paused, "leertaste pausiert nicht")
	await _press("build")
	ok(main.panels.is_open, "baumenü geht in der pause nicht auf")
	await _press("jump")
	ok(main.top_view.paused, "leertaste schaltet unter dem menü")
	main.panels.press("build:lagerfeuer")
	await _frames(3)
	eq(main.interaction.placing, "lagerfeuer", "bauplan in der hand")
	ok(tree.paused, "nach dem menü läuft die zeit weiter")
	main.top_view.focus = Vector3(p.x - 10.0, p.y, p.z - 6.0)
	await _frames(5)
	await _press("use")
	eq(main.state.sites.size(), 1, "in der pause nicht gesetzt")
	await _press("top_view")
	ok(not main.top_view.active and not tree.paused, "tab führt nicht zurück")
	_done(main)


func test_the_pause_menu_keeps_the_top_view_paused() -> void:
	var main := await _setup()
	main.top_view.open(main.player.position, 0.0)
	main.top_view.toggle_pause()
	main.menu.open()
	main.menu.close()
	ok(tree.paused, "die pause ging verloren")
	_done(main)


func test_sleeping_late_at_night_takes_at_least_six_hours() -> void:
	var main := await _setup()
	main.clock.total_minutes = 1440.0 + 3.0 * 60.0
	main.state.needs.values.rest = 10.0
	main.sleep()
	eq([main.clock.hour(), main.clock.day_index()], [9, 1], "nicht einen ganzen tag verschlafen")
	_done(main)


func test_the_figure_is_visible_from_above() -> void:
	var main := await _setup()
	ok(not main.top_view.figure.visible, "eigene figur in der ego-sicht")
	main.top_view.open(main.player.position, 0.0)
	await _frames(3)
	ok(main.top_view.figure.visible, "keine figur von oben")
	near(main.top_view.figure.global_position.distance_to(main.player.global_position), 0.0, 0.3, "figur am falschen ort")
	ok(not main.hud.crosshair.visible, "fadenkreuz von oben")
	main.top_view.close()
	ok(not main.top_view.figure.visible and main.hud.crosshair.visible, "nicht zurückgesetzt")
	_done(main)


func test_work_runs_as_fast_as_the_clock() -> void:
	var main := await _setup()
	near(main.interaction.minutes_per_second, 1.0, 0.001, "1 echte sekunde = 1 spielminute")
	main.settings.day_length = 48
	main._apply_settings()
	await _frames(2)
	near(main.interaction.minutes_per_second, 0.5, 0.001, "längerer tag, gleiche uhr und arbeit")
	_done(main)


func test_the_creek_can_be_used_from_the_bank() -> void:
	var main := await _setup()
	var z: float = main.player.position.z
	var x: float = load("res://world/terrain.gd").creek_x(z)
	var at := Vector3(x - 4.2, main.map.terrain.height_at(x - 4.2, z) + 0.05, z)
	main.player.position = at
	main.player.reset_physics_interpolation()
	var towards: Vector3 = (Vector3(x - 1.5, -0.5, z) - (at + Vector3(0.0, main.player.eye_height, 0.0))).normalized()
	main.player.yaw = atan2(-towards.x, -towards.z)
	main.player.pitch = asin(towards.y)
	await _frames(10)
	eq(main.interaction.target.get("kind", ""), "water", "blick vom ufer aufs wasser")
	_done(main)


func test_dropping_from_the_inventory() -> void:
	var main := await _setup()
	main.state.inventory.add("verpflegung", 5)
	main.state.inventory.add("nagelpaket", 2)
	main.panels.open_inventory()
	await _frames(2)
	main.panels.press("drop:verpflegung")
	await _frames(2)
	eq(main.state.inventory.count("verpflegung"), 4, "eins abgelegt")
	main.panels.press("dropall:nagelpaket")
	await _frames(2)
	eq(main.state.inventory.count("nagelpaket"), 0, "alle abgelegt")
	var lying := {}
	var spots: Array[Vector2] = []
	for item: Dictionary in main.state.items.values():
		lying[item.good] = item.count
		spots.append(Vector2(item.x, item.z))
	eq(lying, {"verpflegung": 1, "nagelpaket": 2}, "liegt am boden")
	ok(spots.size() == 2 and spots[0].distance_to(spots[1]) >= 0.6, "zwei stapel liegen ineinander: %s" % [spots])
	ok(main.panels.is_open, "das fenster bleibt offen")
	_done(main)
