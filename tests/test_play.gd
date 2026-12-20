extends "res://tests/test_case.gd"

const MainScene = preload("res://main.tscn")
const PATH := "user://settings_play_test.cfg"


func _setup() -> Node:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var main: Node = MainScene.instantiate()
	main.settings_path = PATH
	main.save_folder = "user://saves_test"
	tree.root.add_child(main)
	await _frames(30)
	return main


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame
	await tree.process_frame


func _done(main: Node) -> void:
	for action: String in ["move_forward", "use", "jog"]:
		Input.action_release(action)
	tree.paused = false
	Engine.max_fps = 0
	main.free()


## stellt die figur vor einen punkt und richtet den blick darauf.
func _face(main: Node, point: Vector3, distance: float) -> void:
	var player: Node = main.player
	var x := point.x - distance
	var z := point.z
	player.position = Vector3(x, main.map.terrain.height_at(x, z) + 0.05, z)
	player.reset_physics_interpolation()
	player.yaw = -PI / 2.0
	await _frames(5)
	var eye: Vector3 = player.position + Vector3(0, player.eye_height, 0)
	player.pitch = atan2(point.y - eye.y, distance)
	await _frames(5)


func _tree_point(main: Node, id: int) -> Vector3:
	var at: Vector2 = main.state.trees[id]
	return Vector3(at.x, main.map.terrain.height_at(at.x, at.y) + 1.4, at.y)


func test_looking_at_a_tree_targets_it_and_shows_a_hint() -> void:
	var main := await _setup()
	await _face(main, _tree_point(main, 0), 1.8)
	eq(main.interaction.target.get("kind"), "tree", "ziel")
	eq(main.interaction.target.get("id"), 0, "nummer")
	ok("fällen" in main.hud.hint_text(), "hinweis: " + main.hud.hint_text())
	_done(main)


func test_holding_use_works_on_the_tree() -> void:
	var main := await _setup()
	await _face(main, _tree_point(main, 0), 1.8)
	Input.action_press("use")
	await _frames(90)
	ok(main.state.work_share("tree:0", "faellen") > 0.02, "kein fortschritt")
	eq(main.player.stamina.value < 100.0, true, "arbeit kostet ausdauer")
	Input.action_release("use")
	_done(main)


func test_felled_tree_disappears_and_logs_appear() -> void:
	var main := await _setup()
	main.interaction.act_use({"kind": "tree", "id": 0}, 40.0)
	await _frames(3)
	ok(not main.map.tree_visible(0), "baum noch da")
	eq(main.state_view.item_nodes.size(), 2, "stämme sichtbar")
	_done(main)


func test_a_felled_tree_visibly_grows_back_over_the_days() -> void:
	var main := await _setup()
	main.interaction.act_use({"kind": "tree", "id": 0}, 40.0)
	await _frames(3)
	near(main.map.tree_growth(0), 0.0, 0.05, "frisch gefällt")
	main.clock.total_minutes += 30.0 * 1440.0
	main.state.new_day(main.clock.day_index())
	main.state_view.refresh_growth()
	near(main.map.tree_growth(0), 0.5, 0.05, "nach einer halben zeit")
	ok(main.map.tree_scale(0) > 0.2 and not main.map.tree_visible(0), "setzling")
	main.clock.total_minutes += 31.0 * 1440.0
	main.state.new_day(main.clock.day_index())
	await _frames(3)
	ok(main.map.tree_visible(0), "nach vier jahreszeiten wieder ein baum")
	_done(main)


func test_picking_up_a_log_slows_the_player() -> void:
	var main := await _setup()
	var p: Vector3 = main.player.position
	var id: int = main.state.drop("stamm", 1, p.x + 1.5, p.z)
	await _face(main, Vector3(p.x + 1.5, main.map.terrain.height_at(p.x + 1.5, p.z) + 0.2, p.z), 1.5)
	eq(main.interaction.target.get("kind"), "item", "ziel")
	main.interaction.act_interact(main.interaction.target)
	eq(main.state.inventory.count("stamm"), 1, "nicht aufgehoben")
	ok(not main.state.items.has(id), "liegt noch")
	Input.action_press("move_forward")
	Input.action_press("jog")
	await _frames(90)
	near(main.player.get_real_velocity().length(), 0.7, 0.15, "tempo mit stamm")
	_done(main)


func test_drop_key_puts_the_load_down() -> void:
	var main := await _setup()
	main.state.inventory.add("stamm", 1)
	main.interaction.drop_load()
	eq(main.state.inventory.count("stamm"), 0, "noch getragen")
	eq(main.state.items.size(), 1, "liegt nicht")
	_done(main)


func test_building_on_a_ghost() -> void:
	var main := await _setup()
	var p: Vector3 = main.player.position
	var site: int = main.state.start_site("lagerfeuer", p.x + 2.5, p.z - 3.0, 0.0)
	main.state.inventory.add("stamm", 1)
	await _face(main, Vector3(p.x + 2.5, main.map.terrain.height_at(p.x + 2.5, p.z - 3.0) + 0.15, p.z - 3.0), 2.0)
	eq(main.interaction.target.get("kind"), "ghost", "ziel")
	main.state.loadout.select_item("hammer")
	main.interaction.act_use(main.interaction.target, 100.0)
	await _frames(3)
	eq(main.state.sites[site].placed.size(), 1, "nicht gesetzt")
	eq(main.state_view.part_count(site), 1, "nicht sichtbar")
	_done(main)


func test_placing_a_building_from_the_menu() -> void:
	var main := await _setup()
	var p: Vector3 = main.player.position
	await _face(main, Vector3(p.x - 8.0, p.y - 0.05, p.z - 6.0), 3.5)
	main.interaction.begin_placement("blockhuette")
	await _frames(3)
	ok(main.interaction.placing == "blockhuette", "kein bauplan in der hand")
	eq(main.interaction.placement_problem, "", "grund")
	main.interaction.confirm_placement()
	eq(main.state.sites.size(), 1, "keine baustelle")
	eq(main.interaction.placing, "", "immer noch in der hand")
	_done(main)


func test_placing_on_the_creek_is_refused() -> void:
	var main := await _setup()
	var z: float = main.player.position.z
	var x: float = main.map.terrain.creek_x(z)
	await _face(main, Vector3(x, -1.0, z), 3.0)
	main.interaction.begin_placement("lagerfeuer")
	await _frames(3)
	eq(main.interaction.placement_problem, "PLACE_WATER", "grund")
	main.interaction.confirm_placement()
	eq(main.state.sites.size(), 0, "trotzdem gebaut")
	main.interaction.cancel_placement()
	eq(main.interaction.placing, "", "nicht abgebrochen")
	_done(main)


func test_panels_pause_and_escape_closes_them() -> void:
	var main := await _setup()
	main.panels.open_inventory()
	ok(tree.paused and main.panels.is_open, "nicht offen")
	var event := InputEventKey.new()
	event.physical_keycode = KEY_ESCAPE
	event.keycode = KEY_ESCAPE
	event.pressed = true
	main.panels._input(event)
	ok(not tree.paused and not main.panels.is_open, "nicht geschlossen")
	ok(not main.menu.is_open, "pausenmenü offen")
	_done(main)


func test_storage_panel_moves_goods() -> void:
	var main := await _setup()
	var wagon: RefCounted = main.state.wagon_storage
	main.panels.open_storage(wagon, "wagen")
	await _frames(2)
	eq(main.panels.other_slot_count(), wagon.layout.slots.size(), "plätze des wagens")
	var from: int = wagon.layout.slots.find("verpflegung")
	ok(from >= 0, "verpflegung liegt im wagen")
	var free: int = main.state.inventory.layout.slots.find("")
	main.panels.slot_drop(from, free, "other", "player")
	ok(main.state.inventory.count("verpflegung") > 0, "nichts genommen")
	eq(main.state.inventory.layout.slots[free], "verpflegung", "auf den gewählten platz")
	await _frames(2)
	var back: int = wagon.layout.slots.find("")
	main.panels.slot_drop(free, back, "player", "other")
	eq(main.state.inventory.count("verpflegung"), 0, "nicht eingelagert")
	_done(main)
