extends "res://tests/test_case.gd"

const MainScene = preload("res://main.tscn")
const PATH := "user://settings_village_test.cfg"


func _setup() -> Node:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var main: Node = MainScene.instantiate()
	main.settings_path = PATH
	main.save_folder = "user://saves_village_test"
	tree.root.add_child(main)
	await _frames(20)
	main.clock.total_minutes = 9.0 * 60.0
	await _frames(3)
	return main


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame
	await tree.process_frame


func _done(main: Node) -> void:
	tree.paused = false
	Engine.max_fps = 0
	main.free()


## eine person direkt vor die figur stellen und ansehen.
func _face(main: Node) -> RefCounted:
	var p: Vector3 = main.player.position
	var r: RefCounted = main.population.add_resident(Vector2(p.x, p.z - 2.0))
	r.clock = main.population.total_minutes + 1000.0
	main.player.yaw = 0.0
	main.player.pitch = -0.15
	await _frames(8)
	return r


func test_summoned_people_are_seen() -> void:
	var main := await _setup()
	main.run_test_aid("residents")
	await _frames(10)
	eq(main.population.count(), 10, "zehn bewohner")
	ok(main.crowd.near_count > 0, "keine figuren zu sehen")
	ok(main.population.total_minutes > 9.0 * 60.0 - 1.0, "bewohner haben eine andere uhr")
	_done(main)


func test_looking_at_a_person_and_talking() -> void:
	var main := await _setup()
	var r := await _face(main)
	eq(main.interaction.target, {"kind": "person", "id": r.id}, "angesehen")
	ok(r.first in main.hud.hint_text(), "hinweis ohne namen: " + main.hud.hint_text())
	main.interaction.act_interact(main.interaction.target)
	ok(main.panels.is_open, "kein gespräch")
	main.panels.press("hire:faellen")
	await _frames(2)
	eq(r.order, "faellen", "angeheuert")
	_done(main)


func test_requests_in_the_conversation() -> void:
	var main := await _setup()
	var r := await _face(main)
	r.request = {"good": "verpflegung", "amount": 2}
	main.state.inventory.add("verpflegung", 2)
	main.panels.open_talk(r.id)
	main.panels.press("request:yes")
	await _frames(2)
	eq([r.opinion, main.state.inventory.count("verpflegung")], [10, 0], "erfüllt")
	_done(main)


func test_load_test_fills_the_detail_levels() -> void:
	var main := await _setup()
	main.run_test_aid("load")
	await _frames(20)
	eq(main.population.count(), 500, "fünfhundert")
	ok(main.crowd.near_count <= 60 and main.crowd.mid_count <= 120, "zu viele figuren: %d %d" % [main.crowd.near_count, main.crowd.mid_count])
	ok(main.crowd.near_count + main.crowd.mid_count > 100, "kaum figuren: %d %d" % [main.crowd.near_count, main.crowd.mid_count])
	main.run_test_aid("clear")
	await _frames(5)
	eq(main.population.count(), 0, "aufgeräumt")
	_done(main)


func test_people_are_saved_and_old_saves_still_load() -> void:
	var main := await _setup()
	main.run_test_aid("residents")
	eq(main.save_to_slot("slot1"), "", "gespeichert")
	main.run_test_aid("residents")
	eq(main.load_slot("slot1"), "", "geladen")
	eq(main.population.count(), 10, "bewohner wieder da")
	var file := FileAccess.open(main.save_folder.path_join("slot1.json"), FileAccess.READ)
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	file.close()
	data.erase("people")
	file = FileAccess.open(main.save_folder.path_join("slot1.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	eq(main.load_slot("slot1"), "", "spielstand aus phase 2")
	eq(main.population.count(), 0, "ohne bewohner")
	_done(main)


func test_people_keep_working_while_you_sleep() -> void:
	var main := await _setup()
	main.run_test_aid("residents")
	for r: RefCounted in main.population.residents.values():
		main.population.hire(r.id, "faellen")
	main.state.needs.values.rest = 10.0
	main.sleep()
	ok(main.state.felled.size() >= 3, "kaum bäume gefällt: %d" % main.state.felled.size())
	eq(main.state.money, 110, "zehn löhne")
	near(main.population.total_minutes, main.clock.total_minutes, 1.0, "gleiche uhr")
	_done(main)


func test_the_menu_offers_the_test_aids() -> void:
	var main := await _setup()
	main.menu.open()
	main.menu.show_page("testaid")
	main.menu.test_buttons["residents"].pressed.emit()
	eq(main.population.count(), 10, "über das menü")
	_done(main)


## die ganze kette mit echter wegsuche um bäume, wagen und wände herum.
func test_hired_people_fell_haul_and_build() -> void:
	var main := await _setup()
	var p: Vector3 = main.player.position
	var site: int = main.state.start_site("blockhuette", p.x - 12.0, p.z - 4.0, -PI / 2.0)
	ok(site >= 0, "baustelle")
	main.run_test_aid("residents")
	var orders := ["faellen", "faellen", "faellen", "faellen", "holen", "holen", "holen", "holen", "bauen", "bauen"]
	for day in 2:
		var people: Array = main.population.residents.values()
		for i in people.size():
			eq(main.population.hire(people[i].id, orders[i]), "", "anheuern")
		main.state.needs.values.rest = 10.0
		main.sleep()
		main.clock.total_minutes = floorf(main.clock.total_minutes / 1440.0) * 1440.0 + 9.0 * 60.0
		main.state.needs.values.food = 100.0
		main.state.needs.values.water = 100.0
		await _frames(5)
	var placed: int = main.state.sites[site].placed.size()
	print("   hütte nach zwei tagen: %d teile" % placed)
	ok(placed >= 10, "kaum gebaut: %d teile" % placed)
	_done(main)


func test_a_carried_log_is_visible() -> void:
	var main := await _setup()
	var r := await _face(main)
	eq(main.crowd.load_count, 0, "leere hände")
	r.carrying = "stamm"
	r.carried = 1
	await _frames(5)
	eq(main.crowd.load_count, 1, "stamm auf der schulter")
	_done(main)


func test_the_player_uses_the_sawmill() -> void:
	var main := await _setup()
	main.run_test_aid("material")
	ok(main.state.items.size() >= 4, "material liegt da")
	var p: Vector3 = main.player.position
	var mill: int = main.state.start_site("saegemuehle", p.x - 14.0, p.z - 8.0, 0.0)
	for part in main.state.sites[mill].parts.size():
		main.state.sites[mill].placed[part] = true
	main.state.finish_site(mill)
	var what := {"kind": "building", "site": mill}
	main.state.inventory.add("stamm", 1)
	main.interaction.act_interact(what)
	eq(main.state.sites[mill].input.count("stamm"), 1, "mit e eingelegt")
	var share: float = main.interaction.act_use(what, 15.0)
	near(share, 0.5, 0.01, "halb gesägt")
	main.interaction.act_use(what, 15.0)
	eq(main.state.sites[mill].output.count("brett"), 6, "gesägt")
	main.interaction.act_interact(what)
	ok(main.panels.is_open, "fenster der sägemühle")
	main.panels.press("collect")
	await _frames(2)
	eq(main.state.inventory.count("brett"), 3, "bretter genommen")
	main.panels.close()
	main.panels.open_inventory()
	main.panels.press("goods")
	await _frames(2)
	ok(main.panels.is_open, "warenübersicht")
	var cart: int = main.state.start_site("handkarren", p.x - 6.0, p.z - 6.0, 0.0)
	main.state.finish_site(cart)
	ok(not main._blocked.has(cart), "ein karren sperrt keinen weg, er steht nicht immer dort")
	_done(main)
