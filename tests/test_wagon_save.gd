extends "res://tests/test_case.gd"

const MainScene = preload("res://main.tscn")
const SaveGame = preload("res://sim/save_game.gd")
const PATH := "user://settings_save_test.cfg"
const FOLDER := "user://saves_test"


func _setup(clear: bool = true) -> Node:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	if clear and DirAccess.dir_exists_absolute(FOLDER):
		for file in DirAccess.get_files_at(FOLDER):
			DirAccess.remove_absolute(FOLDER + "/" + file)
	var main: Node = MainScene.instantiate()
	main.settings_path = PATH
	main.save_folder = FOLDER
	tree.root.add_child(main)
	await _frames(30)
	return main


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame
	await tree.process_frame


func _done(main: Node) -> void:
	for action: String in ["move_forward", "move_back", "move_left", "move_right"]:
		Input.action_release(action)
	tree.paused = false
	Engine.max_fps = 0
	main.free()


func test_driving_moves_the_wagon_and_the_player_with_it() -> void:
	var main := await _setup()
	var start: Vector3 = main.wagon.position
	main.start_driving()
	Input.action_press("move_forward")
	await _frames(180)
	var moved := Vector2(main.wagon.position.x - start.x, main.wagon.position.z - start.z)
	near(moved.length(), 3.0, 0.5, "weg in 3 s bei 1 m/s")
	ok(main.player.position.distance_to(main.wagon.position) < 3.0, "figur blieb zurück")
	near(main.state.wagon_position.x, main.wagon.position.x, 0.01, "stand")
	near(main.wagon.position.y, main.map.terrain.height_at(main.wagon.position.x, main.wagon.position.z), 0.01, "auf dem boden")
	_done(main)


func test_steering_turns_the_wagon() -> void:
	var main := await _setup()
	var yaw: float = main.wagon.rotation.y
	main.start_driving()
	Input.action_press("move_forward")
	Input.action_press("move_right")
	await _frames(60)
	ok(wrapf(main.wagon.rotation.y - yaw, -PI, PI) < -0.2, "dreht nicht nach rechts")
	_done(main)


func test_getting_off_puts_the_player_beside_the_wagon() -> void:
	var main := await _setup()
	main.start_driving()
	await _frames(5)
	main.stop_driving()
	await _frames(20)
	ok(main.player.is_on_floor(), "steht nicht")
	var gap := Vector2(main.player.position.x - main.wagon.position.x, main.player.position.z - main.wagon.position.z).length()
	ok(gap > 1.2 and gap < 3.5, "abstand %.2f" % gap)
	_done(main)


func test_cannot_drive_with_a_log_on_the_shoulder() -> void:
	var main := await _setup()
	main.state.inventory.add("stamm", 1)
	main.start_driving()
	ok(not main.driving, "fährt mit stamm")
	_done(main)


func test_quicksave_and_load_restore_the_world() -> void:
	var main := await _setup()
	var p: Vector3 = main.player.position
	main.interaction.act_use({"kind": "tree", "id": 3}, 40.0)
	var site: int = main.state.start_site("lagerfeuer", p.x + 3.0, p.z - 3.0, 0.0)
	main.state.inventory.add("stamm", 1)
	main.state.build(site, 0, 100.0)
	main.clock.total_minutes = 2000.0
	main.player.yaw = 1.25
	eq(main.save_to_slot("quick"), "", "speichern")
	main.state.abandon(site)
	main.state.take_down(site, 0)
	main.state.inventory.add("brett", 2)
	main.state.felled.clear()
	main.clock.total_minutes = 9000.0
	main.player.position = Vector3(30, 5, 30)
	eq(main.load_slot("quick"), "", "laden")
	await _frames(5)
	ok(main.state.is_felled(3) and not main.map.tree_visible(3), "baum")
	eq(main.state.sites[site].placed.size(), 1, "gebautes teil")
	eq(main.state_view.part_count(site), 1, "sichtbares teil")
	eq(main.state.inventory.count("brett"), 0, "inventar")
	near(main.clock.total_minutes, 2000.0, 1.0, "uhr")
	near(main.player.yaw, 1.25, 0.001, "blick")
	near(main.player.position.x, p.x, 0.1, "ort")
	_done(main)


func test_loading_a_broken_file_changes_nothing() -> void:
	var main := await _setup()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var file := FileAccess.open(FOLDER + "/quick.json", FileAccess.WRITE)
	file.store_string('{"version": 1, "state": {')
	file.close()
	main.state.inventory.add("brett", 1)
	ok(main.load_slot("quick") != "", "kein fehler gemeldet")
	eq(main.state.inventory.count("brett"), 1, "stand verändert")
	eq(main.load_slot("gibt_es_nicht"), "LOAD_MISSING", "fehlt")
	_done(main)


func test_newer_or_incomplete_saves_are_refused() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var file := FileAccess.open(FOLDER + "/slot1.json", FileAccess.WRITE)
	file.store_string('{"version": 99}')
	file.close()
	eq(SaveGame.read(FOLDER, "slot1").error, "LOAD_VERSION", "neuere version")
	file = FileAccess.open(FOLDER + "/slot2.json", FileAccess.WRITE)
	file.store_string('{"version": 1, "state": {"money": 1}, "clock": 1, "player": {}}')
	file.close()
	eq(SaveGame.read(FOLDER, "slot2").error, "LOAD_BROKEN", "unvollständig")


func test_autosave_on_a_new_day_rotates_three_files() -> void:
	var main := await _setup()
	for day in range(1, 6):
		main.clock.total_minutes = day * 1440.0 + 60.0
		await _frames(3)
	var files := Array(DirAccess.get_files_at(FOLDER))
	files.sort()
	eq(files, ["auto1.json", "auto2.json", "auto3.json"], "dateien")
	_done(main)


func test_saving_from_the_pause_menu() -> void:
	var main := await _setup()
	main.menu.open()
	main.menu.show_page("save")
	main.menu.slot_buttons["slot1"].pressed.emit()
	ok(FileAccess.file_exists(FOLDER + "/slot1.json"), "nicht gespeichert")
	main.state.inventory.add("brett", 1)
	main.menu.show_page("load")
	main.menu.slot_buttons["slot1"].pressed.emit()
	eq(main.state.inventory.count("brett"), 0, "nicht geladen")
	ok(not main.menu.is_open, "menü noch offen")
	_done(main)
