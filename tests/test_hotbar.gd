extends "res://tests/test_case.gd"

const MainScene = preload("res://main.tscn")
const PATH := "user://settings_hotbar_test.cfg"


func _setup() -> Node:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var main: Node = MainScene.instantiate()
	main.settings_path = PATH
	main.save_folder = "user://saves_hotbar_test"
	tree.root.add_child(main)
	await _frames(30)
	return main


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame
	await tree.process_frame


func _done(main: Node) -> void:
	for action: String in ["move_forward", "use", "jog", "aim"]:
		Input.action_release(action)
	tree.paused = false
	Engine.max_fps = 0
	main.free()


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	tree.root.push_input(event)
	await _frames(2)


func _wheel(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	tree.root.push_input(event)
	await _frames(2)


func _give_rifle(main: Node) -> void:
	main.state.inventory.add("gewehr", 1)
	main.state.inventory.add("patronen", 1)
	main.state.sync_loadout()


func test_only_the_tool_in_hand_works() -> void:
	var main := await _setup()
	main.state.loadout.select_item("hammer")
	var share: float = main.interaction.act_use({"kind": "tree", "id": 0}, 40.0)
	eq(share, -1.0, "mit dem hammer fällt man keinen baum")
	ok(not main.state.felled.has(0), "baum steht noch")
	ok(main.hud.message_text().contains("Axt"), "meldung nennt die axt: " + main.hud.message_text())
	main.state.loadout.select_item("axt")
	main.interaction.act_use({"kind": "tree", "id": 0}, 40.0)
	ok(main.state.felled.has(0), "mit der axt fällt er")
	_done(main)


func test_a_tool_moved_into_the_backpack_is_not_in_hand() -> void:
	var main := await _setup()
	main.state.loadout.move(0, 12)
	eq(main.interaction.act_use({"kind": "tree", "id": 0}, 40.0), -1.0, "axt im rucksack")
	main.state.loadout.move(12, 4)
	main.state.loadout.select(4)
	eq(main.state.loadout.held(), "axt", "axt wieder in der hand, auf einem anderen platz")
	main.interaction.act_use({"kind": "tree", "id": 0}, 40.0)
	ok(main.state.felled.has(0), "gefällt")
	_done(main)


func test_building_needs_the_hammer_in_hand() -> void:
	var main := await _setup()
	var p: Vector3 = main.player.position
	var site: int = main.state.start_site("lagerfeuer", p.x + 2.5, p.z - 3.0, 0.0)
	main.state.inventory.add("stamm", 1)
	var ghost := {"kind": "ghost", "site": site, "part": main.state.sites[site].available()[0]}
	eq(main.interaction.act_use(ghost, 100.0), -1.0, "mit der axt baut man nicht")
	eq(main.state.sites[site].placed.size(), 0, "nichts gesetzt")
	main.state.loadout.select_item("hammer")
	main.interaction.act_use(ghost, 100.0)
	eq(main.state.sites[site].placed.size(), 1, "mit dem hammer gesetzt")
	_done(main)


func test_number_keys_and_the_wheel_choose_the_slot() -> void:
	var main := await _setup()
	await _key(KEY_3)
	eq(main.state.loadout.selected, 2, "taste 3")
	await _key(KEY_9)
	eq(main.state.loadout.selected, 8, "taste 9")
	await _wheel(MOUSE_BUTTON_WHEEL_DOWN)
	eq(main.state.loadout.selected, 0, "mausrad runter geht weiter und herum")
	await _wheel(MOUSE_BUTTON_WHEEL_UP)
	eq(main.state.loadout.selected, 8, "mausrad hoch geht zurück")
	_done(main)


func test_the_hotbar_shows_the_slots() -> void:
	var main := await _setup()
	var bar = main.hud.hotbar
	eq(bar.item_at(0), "axt", "erster platz")
	eq(bar.item_at(4), "spitzhacke", "fünfter platz")
	eq(bar.item_at(5), "", "sechster leer")
	eq(bar.selected_index(), 0, "gewählt")
	await _key(KEY_2)
	eq(bar.selected_index(), 1, "anzeige folgt der wahl")
	eq(bar.item_at(1), "hammer", "hammer")
	_done(main)


func test_the_rifle_shoots_only_from_the_hand() -> void:
	var main := await _setup()
	_give_rifle(main)
	eq(main.state.loadout.slot_of("gewehr"), 5, "gewehr in der leiste")
	main.interaction.shoot()
	eq(main.state.rounds, 0, "mit der axt in der hand fällt kein schuss")
	eq(main.state.inventory.count("patronen"), 1, "keine patrone verbraucht")
	ok(main.hud.message_text().contains("Hand"), "meldung: " + main.hud.message_text())
	main.state.loadout.select(5)
	main.interaction.shoot()
	eq(main.state.rounds, 19, "ein schuss")
	_done(main)


func test_aiming_narrows_the_view_and_steadies_the_shot() -> void:
	var main := await _setup()
	_give_rifle(main)
	var wide: float = main.player.camera.fov
	near(main.interaction.spread_scale(), main.interaction.HIP_SPREAD, 1.0, "aus der hüfte, stehend")
	main.state.loadout.select(5)
	Input.action_press("aim")
	await _frames(40)
	ok(main.player.aiming, "zielt")
	ok(main.player.camera.fov < wide * 0.7, "bild vergrößert: %.1f gegen %.1f" % [main.player.camera.fov, wide])
	ok(main.interaction.spread_scale() <= 1.5, "über kimme und korn ruhig: %.2f" % main.interaction.spread_scale())
	ok(not main.hud.crosshair.visible or main.hud.crosshair.modulate.a < 0.1, "kein fadenkreuz beim zielen")
	Input.action_release("aim")
	await _frames(40)
	ok(not main.player.aiming, "zielt nicht mehr")
	near(main.player.camera.fov, wide, 0.5, "bild wieder weit")
	_done(main)


func test_aiming_needs_the_rifle_in_hand() -> void:
	var main := await _setup()
	Input.action_press("aim")
	await _frames(10)
	ok(not main.player.aiming, "mit der axt zielt man nicht")
	_done(main)


func test_the_selected_item_is_shown_in_the_hand() -> void:
	var main := await _setup()
	_give_rifle(main)
	await _frames(2)
	eq(main.interaction.held_model(), "axt", "axt")
	main.state.loadout.select(5)
	await _frames(2)
	eq(main.interaction.held_model(), "gewehr", "gewehr")
	main.state.loadout.select(7)
	await _frames(2)
	eq(main.interaction.held_model(), "", "leere hand zeigt nichts")
	_done(main)


func test_the_inventory_shows_slots_and_moves_items_by_drop() -> void:
	var main := await _setup()
	main.panels.open_inventory()
	await _frames(3)
	eq(main.panels.slot_count(), 27, "27 plätze")
	main.panels.slot_drop(3, 0)
	eq(main.state.loadout.slots[0], "schaufel", "getauscht")
	eq(main.state.loadout.slots[3], "axt", "getauscht")
	main.panels.slot_drop(1, 20)
	eq(main.state.loadout.slots[20], "hammer", "in den rucksack gelegt")
	eq(main.state.loadout.slots[1], "", "platz frei")
	_done(main)


func test_the_test_aid_skips_the_tutorial() -> void:
	var main := await _setup()
	ok(not main.tutorial.finished(), "das tutorial läuft am anfang")
	ok(main.hud.tutorial_text() != "", "und zeigt einen text")
	main.run_test_aid("skip_tutorial")
	await _frames(3)
	ok(main.tutorial.finished(), "übersprungen")
	eq(main.hud.tutorial_text(), "", "der kasten ist weg")
	ok("skip_tutorial" in main.menu.test_buttons, "knopf im testmenü")
	_done(main)
