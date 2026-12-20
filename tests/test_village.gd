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
	eq(main.state.money, 165.2, "zehn löhne")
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


## knöpfe und zeilen, deren text fehlt, zeigen den schlüssel an.
func _untranslated(node: Node) -> Array:
	var found: Array = []
	var pattern := RegEx.create_from_string("[A-Z]{2,}_[A-Za-z_]+|\\{[a-z]+\\}")
	for child in node.find_children("*", "", true, false):
		if (child is Label or child is Button) and pattern.search(child.atr(child.text)) != null:
			found.append(child.text)
	return found


func _finished(main: Node, building: String, offset: Vector2) -> int:
	var p: Vector3 = main.player.position
	var id: int = main.state.start_site(building, p.x + offset.x, p.z + offset.y, 0.0)
	for part in main.state.sites[id].parts.size():
		main.state.sites[id].placed[part] = true
	main.state.finish_site(id)
	return id


func test_a_field_in_the_game() -> void:
	var main := await _setup()
	var field := _finished(main, "feld", Vector2(-16.0, -16.0))
	var what := {"kind": "building", "site": field}
	await _frames(3)
	var hint: String = main.interaction._hint(what)
	ok("Pflügen" in hint, "hinweis am feld: " + hint)
	main.state.loadout.select_item("schaufel")
	main.interaction.act_use(what, 300.0)
	eq(main.state.sites[field].field.stage, "gepfluegt", "selbst gepflügt")
	main.state.inventory.add("saatgut", 1)
	main.interaction.act_interact(what)
	eq(main.state.sites[field].input.count("saatgut"), 1, "mit e saatgut eingelegt")
	main.interaction.act_interact(what)
	ok(main.panels.is_open, "fenster des felds")
	main.panels.press("crop:gemuese")
	await _frames(2)
	eq(main.state.sites[field].field.crop, "gemuese", "frucht gewählt")
	eq(_untranslated(main.panels), [], "fehlende texte im feldfenster")
	main.panels.press("abandon")
	await _frames(2)
	ok(not main.state.sites.has(field), "feld aufgegeben")
	ok(not main.panels.is_open, "fenster zu")
	_done(main)


func test_the_overview_sets_targets_and_standing_orders() -> void:
	var main := await _setup()
	var mill := _finished(main, "saegemuehle", Vector2(-14.0, -8.0))
	_finished(main, "vorratsschuppen", Vector2(12.0, -10.0))
	var r := await _face(main)
	eq(main.population.hire(r.id, "saegen"), "", "eingestellt")
	main.panels.open_overview()
	main.panels.press("more:brett")
	await _frames(2)
	main.panels.press("more:brett")
	await _frames(2)
	eq(main.state.targets.get("brett", 0), 12, "ziel gesetzt")
	main.panels.press("less:brett")
	await _frames(2)
	eq(main.state.targets.get("brett", 0), 6, "ziel gesenkt")
	main.panels.press("standing:%d" % r.id)
	await _frames(2)
	eq(r.standing, "saegen", "dauerauftrag")
	eq(_untranslated(main.panels), [], "fehlende texte in der übersicht")
	main.panels.close()
	main.panels.open_talk(r.id)
	eq(_untranslated(main.panels), [], "fehlende texte im gespräch")
	main.panels.press("standing:off")
	await _frames(2)
	eq(r.standing, "", "dauerauftrag beendet")
	main.panels.close()
	ok(mill >= 0, "mühle")
	_done(main)


func test_every_workshop_window_has_its_texts() -> void:
	var main := await _setup()
	var spot := -24.0
	for building: String in ["muehle", "baeckerei", "schmiede", "schreinerei", "steinbruch"]:
		var id := _finished(main, building, Vector2(spot, -20.0))
		spot += 12.0
		main.panels.open_station(id)
		eq(_untranslated(main.panels), [], "fehlende texte: " + building)
		main.panels.close()
		ok(not _untranslated_hint(main, id), "fehlender hinweistext: " + building)
	main.panels.open_build()
	eq(_untranslated(main.panels), [], "fehlende texte im baumenü")
	main.panels.close()
	_done(main)


func _untranslated_hint(main: Node, id: int) -> bool:
	var hint: String = main.interaction._hint({"kind": "building", "site": id})
	return RegEx.create_from_string("[A-Z]{2,}_[A-Za-z_]+|\\{[a-z]+\\}").search(hint) != null


func test_choosing_what_the_smithy_makes() -> void:
	var main := await _setup()
	var smithy := _finished(main, "schmiede", Vector2(-14.0, -8.0))
	main.panels.open_station(smithy)
	main.panels.press("recipe:werkzeug_schmieden")
	await _frames(2)
	eq(main.state.recipe(smithy).job, "werkzeug_schmieden", "werkzeug gewählt")
	main.panels.close()
	_done(main)


func test_repairing_and_skipping_a_season() -> void:
	var main := await _setup()
	main.state.tools["axt"] = 3
	main.state.inventory.add("werkzeug", 1)
	main.panels.open_inventory()
	main.panels.press("repair")
	await _frames(2)
	eq(main.state.inventory.count("werkzeug"), 0, "werkzeug verbraucht")
	eq(_untranslated(main.panels), [], "fehlende texte im inventar")
	main.panels.close()
	var season: String = main.clock.season_id()
	main.run_test_aid("season")
	await _frames(5)
	ok(main.clock.season_id() != season, "jahreszeit gewechselt: " + main.clock.season_id())
	eq(main.clock.day_index() % main.catalog.days_per_season, 0, "erster tag der jahreszeit")
	near(main.clock.hour_float(), 7.0, 0.2, "morgens")
	_done(main)


func test_the_overview_warns_when_there_is_nothing_to_eat() -> void:
	var main := await _setup()
	var shed := _finished(main, "vorratsschuppen", Vector2(12.0, -10.0))
	await _face(main)
	var warning: String = main.panels.tr("PANEL_NOTHING_TO_EAT")
	main.panels.open_overview()
	ok(warning in _texts(main.panels), "warnung fehlt")
	main.panels.close()
	main.state.storage_of(shed).add("verpflegung", 5)
	main.panels.open_overview()
	ok(not warning in _texts(main.panels), "warnung trotz essen")
	main.panels.close()
	_done(main)


func _texts(node: Node) -> Array:
	return node.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)


func test_the_wagon_window_starts_a_trip_to_bozeman() -> void:
	var main := await _setup()
	main.state.wagon_storage.counts.clear()
	main.state.wagon_storage.add("brett", 30)
	main.panels.open_storage(main.state.wagon_storage, "PANEL_WAGON", true)
	main.panels.press("load:brett")
	await _frames(2)
	ok(main.state.wagon_load.has("brett"), "träger sollen bretter laden")
	main.panels.press("unload")
	await _frames(2)
	ok(main.state.wagon_unload, "ausladen erlaubt")
	eq(_untranslated(main.panels), [], "fehlende texte am wagen")
	main.panels.press("bozeman")
	await _frames(2)
	for i in 3:
		main.panels.press("sell+:brett")
		await _frames(2)
	main.panels.press("buy+:nagelpaket")
	await _frames(2)
	eq(_untranslated(main.panels), [], "fehlende texte im handel")
	var before: float = main.clock.total_minutes
	main.panels.press("deal")
	await _frames(3)
	near(main.clock.total_minutes - before, 2880.0, 5.0, "zwei tage unterwegs")
	eq(main.state.day, main.clock.day_index(), "tage mitgerechnet")
	eq(main.state.wagon_storage.count("brett"), 0, "verkauft")
	eq(main.state.wagon_storage.count("nagelpaket"), 10, "gekauft")
	ok(not main.panels.is_open and not main.state.wagon_away, "zurück")
	_done(main)


func test_the_overview_shows_cash_and_prices() -> void:
	var main := await _setup()
	_finished(main, "vorratsschuppen", Vector2(12.0, -10.0))
	main.state.pay("laden", 1.5)
	main.panels.open_overview()
	var texts := " ".join(_texts(main.panels))
	ok("181,50" in texts, "kasse")
	ok("Preis im Tal" in texts, "preise")
	ok("Preise 1865: 100 %" in texts and "Tagelohn: 1,48 $" in texts, "preisstand")
	eq(_untranslated(main.panels), [], "fehlende texte in der übersicht")
	main.panels.close()
	_done(main)


func test_the_shop_window_lists_food_only() -> void:
	var main := await _setup()
	var shop := _finished(main, "laden", Vector2(-14.0, -10.0))
	main.panels.open_storage(main.state.storage_of(shop), "BUILDING_laden", false, shop)
	eq(_untranslated(main.panels), [], "fehlende texte im laden")
	ok(main.panels._buttons.has("accept:brot"), "brot")
	ok(not main.panels._buttons.has("accept:brett"), "keine bretter")
	main.panels.close()
	_done(main)


func test_a_called_merchant_stands_in_the_valley() -> void:
	var main := await _setup()
	main.run_test_aid("merchant")
	await _frames(5)
	ok(main.merchant_wagon != null, "sein wagen steht da")
	ok(main.interaction._hint({"kind": "merchant"}) != "", "hinweis")
	main.interaction.act_interact({"kind": "merchant"})
	ok(main.panels.is_open, "handelsfenster")
	var nails: int = main.state.wagon_storage.count("nagelpaket")
	main.panels.press("buy+:nagelpaket")
	await _frames(2)
	eq(_untranslated(main.panels), [], "fehlende texte beim händler")
	var before: float = main.clock.total_minutes
	main.panels.press("deal")
	await _frames(3)
	eq(main.state.wagon_storage.count("nagelpaket"), nails + 10, "gekauft")
	ok(main.clock.total_minutes - before < 5.0, "ohne reisezeit")
	main.panels.close()
	main.state.merchant = {}
	await _frames(5)
	ok(main.merchant_wagon == null, "wieder weg")
	_done(main)


func test_the_test_aid_hands_you_a_hundred_dollars() -> void:
	var main := await _setup()
	var before: float = main.state.money
	main.run_test_aid("money")
	await _frames(3)
	eq(main.state.money, before + 100.0, "kasse")
	eq(main.state.ledger.today.test, 100.0, "steht in der bilanz")
	main.panels.open_overview()
	eq(_untranslated(main.panels), [], "fehlende texte in der bilanz")
	main.panels.close()
	ok("money" in main.menu.TEST_AIDS, "knopf im menü")
	_done(main)


func _plot(main: Node) -> int:
	var p: Vector3 = main.player.position
	return main.state.start_site("grundstueck", p.x, p.z - 6.0, 0.0)


func test_looking_at_a_plot_opens_its_window() -> void:
	var main := await _setup()
	var id := _plot(main)
	main.player.yaw = 0.0
	main.player.pitch = -0.25
	await _frames(10)
	eq(main.interaction.target, {"kind": "building", "site": id}, "schild angesehen")
	ok("Grundstück" in main.hud.hint_text(), "hinweis: " + main.hud.hint_text())
	main.interaction.act_interact(main.interaction.target)
	ok(main.panels.is_open, "kein fenster")
	eq(_untranslated(main.panels), [], "fehlende texte im grundstück")
	main.panels.press("offer:verkauf")
	await _frames(2)
	eq(main.state.sites[id].business.offer, "verkauf")
	main.panels.press("abandon")
	await _frames(2)
	ok(not main.state.sites.has(id), "zurückgenommen")
	_done(main)


func test_the_test_aid_calls_a_tenant() -> void:
	var main := await _setup()
	main.run_test_aid("tenant")
	eq(main.hud.message_text(), "Stecke zuerst ein Grundstück ab (B).", "ohne grundstück")
	var id := _plot(main)
	main.run_test_aid("tenant")
	await _frames(3)
	ok(main.state.is_private(id), "verpachtet")
	eq(main.population.count(), 1, "notfalls kommt jemand")
	ok("tenant" in main.menu.TEST_AIDS, "knopf im menü")
	main.panels.open_business(id)
	eq(_untranslated(main.panels), [], "fehlende texte im betrieb")
	var texts := ""
	for label: Node in main.panels.find_children("*", "Label", true, false):
		texts += label.text + "\n"
	ok("Es fehlt:" in texts, "was fehlt: " + texts)
	main.state.finish_site(id)
	main.state.sites[id].output.add("brett", 3)
	main.panels.open_business(id)
	eq(_untranslated(main.panels), [], "fehlende texte im fertigen betrieb")
	main.panels.press("buy:brett")
	await _frames(2)
	eq(main.state.inventory.count("brett"), 3, "gekauft")
	main.panels.close()
	var r: RefCounted = main.population.residents.values()[0]
	main.panels.open_talk(r.id)
	ok(not main.panels._buttons.has("hire:faellen"), "nicht anheuerbar")
	eq(_untranslated(main.panels), [], "fehlende texte im gespräch")
	main.panels.open_overview()
	eq(_untranslated(main.panels), [], "fehlende texte in der übersicht")
	main.panels.close()
	_done(main)


func test_his_building_site_is_hands_off() -> void:
	var main := await _setup()
	var id := _plot(main)
	main.run_test_aid("tenant")
	main.state.inventory.add("stamm", 1)
	main.interaction.act_interact({"kind": "pile", "site": id})
	ok(main.panels.is_open, "e zeigt den stand der baustelle")
	ok(main.panels._buttons.keys().all(func(a: String) -> bool: return not a.begins_with("offer:")), "kein angebot mehr")
	eq(main.state.inventory.count("stamm"), 1, "stamm bleibt in der hand")
	_done(main)


func test_the_build_list_has_no_empty_brackets() -> void:
	var main := await _setup()
	main.panels.open_build()
	for label: Node in main.panels.find_children("*", "Label", true, false):
		ok(not "()" in label.text, label.text)
	_done(main)


func test_the_town_window_sets_taxes_and_wages() -> void:
	var main := await _setup()
	main.panels.open_overview()
	ok(main.panels._buttons.has("town"), "knopf zur stadtkasse in der übersicht")
	main.panels.press("town")
	await _frames(2)
	eq(_untranslated(main.panels), [], "fehlende texte in der stadtkasse")
	main.panels.press("rate+:kopf")
	await _frames(2)
	near(main.state.town.rates.kopf, 2.5, 0.0001, "kopfsteuer +0,50")
	main.panels.press("rate+:gewerbe")
	main.panels.press("rate+:grund")
	await _frames(2)
	near(main.state.town.rates.gewerbe, 16.0, 0.0001, "lizenz +4")
	near(main.state.town.rates.grund, 2.0, 0.0001, "vermögensteuer +0,5")
	main.panels.press("rate-:gewerbe")
	await _frames(2)
	near(main.state.town.rates.gewerbe, 12.0, 0.0001, "lizenz −4")
	main.panels.press("wages")
	await _frames(2)
	eq(main.state.town.wages, false, "löhne aus der stadtkasse aus")
	_done(main)


func test_the_bank_window_moves_money() -> void:
	var main := await _setup()
	var p: Vector3 = main.player.position
	var id: int = main.state.start_site("bank", p.x, p.z - 8.0, 0.0)
	main._on_special({"kind": "building", "site": id})
	ok(not main.panels.is_open, "eine baustelle ist keine bank")
	main.state.finish_site(id)
	main._on_special({"kind": "building", "site": id})
	ok(main.panels.is_open, "die fertige bank öffnet ihr fenster")
	eq(_untranslated(main.panels), [], "fehlende texte in der bank")
	main.panels.press("deposit:10")
	await _frames(2)
	near(main.state.bank.deposit, 10.0, 0.001, "10 $ eingezahlt")
	main.panels.press("withdraw:all")
	await _frames(2)
	near(main.state.bank.deposit, 0.0, 0.001, "alles abgehoben")
	main.panels.press("borrow:10")
	await _frames(2)
	near(main.state.bank.loan, 10.0, 0.001, "10 $ geliehen")
	eq(_untranslated(main.panels), [], "fehlende texte mit kredit")
	main.panels.press("repay:all")
	await _frames(2)
	near(main.state.bank.loan, 0.0, 0.001, "zurückgezahlt")
	main.state.money = 0.0
	main.panels.press("deposit:10")
	await _frames(2)
	ok("Geld" in _label_texts(main.panels), "ohne geld meldet das fenster es: " + _label_texts(main.panels))
	_done(main)


func test_the_bank_window_switches_the_automatic_loan() -> void:
	var main := await _setup()
	var p: Vector3 = main.player.position
	var id: int = main.state.start_site("bank", p.x, p.z - 8.0, 0.0)
	main.state.finish_site(id)
	main._on_special({"kind": "building", "site": id})
	eq(main.state.bank.auto, false, "standard aus")
	var button: Button = main.panels._buttons["auto"]
	ok("nein" in button.tr(button.text), "schalter zeigt: aus")
	main.panels.press("auto")
	await _frames(2)
	eq(main.state.bank.auto, true, "an")
	eq(_untranslated(main.panels), [], "fehlende texte")
	_done(main)


func test_the_overview_says_why_nobody_moves_in() -> void:
	var main := await _setup()
	main.population.growth_note = "food"
	main.panels.open_overview()
	ok("Essensvorrat" in _label_texts(main.panels), "grund fehlt: " + _label_texts(main.panels))
	eq(_untranslated(main.panels), [], "fehlende texte")
	main.population.growth_note = ""
	main.panels.close()
	main.panels.open_overview()
	ok(not "Zuzug gebremst" in _label_texts(main.panels), "kein grund, keine meldung")
	_done(main)


func _label_texts(root: Node) -> String:
	var texts := ""
	for label: Node in root.find_children("*", "Label", true, false):
		texts += label.text + "\n"
	return texts


func test_taxes_and_the_bank_have_test_aids_and_messages() -> void:
	var main := await _setup()
	ok("taxes" in main.menu.TEST_AIDS and "treasury" in main.menu.TEST_AIDS, "knöpfe im menü")
	main.run_test_aid("treasury")
	near(main.state.town.cash, 50.0, 0.001, "50 $ in die stadtkasse")
	main.state.town.rates = {"grund": 0.0, "gewerbe": 0.0, "kopf": 4.0}
	var r: RefCounted = main.population.add_resident(Vector2(main.player.position.x + 3.0, main.player.position.z))
	r.money = 4.0
	main.run_test_aid("taxes")
	near(main.state.town.cash, 51.0, 0.001, "sofort eingezogen")
	ok("Steuern" in main.hud.message_text(), "meldung: " + main.hud.message_text())
	main.population.bank_notice.emit("warning", 55.0)
	ok("Bank" in main.hud.message_text(), "mahnung: " + main.hud.message_text())
	main.population.bank_notice.emit("foreclosed", 55.0)
	ok("gepfändet" in main.hud.message_text(), "pfändung: " + main.hud.message_text())
	_done(main)


func test_a_test_aid_calls_a_village_of_45() -> void:
	var main := await _setup()
	ok("village" in main.menu.TEST_AIDS, "knopf im menü")
	main.run_test_aid("village")
	eq(main.population.count(), 45, "ein dorf mit 45 bewohnern")
	var with_money := 0
	for r: RefCounted in main.population.residents.values():
		with_money += 1 if r.money >= 20.0 else 0
	eq(with_money, 45, "alle haben etwas erspartes, damit gegründet werden kann")
	ok("45" in main.hud.message_text(), "meldung: " + main.hud.message_text())
	main.run_test_aid("village")
	eq(main.population.count(), 45, "ein zweites mal kommt niemand dazu")
	_done(main)


func test_the_wagon_window_says_when_it_is_away() -> void:
	var main := await _setup()
	main.state.wagon_away = true
	main.state.trip = {"carter": -1, "back": main.state.day + 2, "last": main.state.day}
	main.panels.open_storage(main.state.wagon_storage, "PANEL_WAGON", true)
	ok("unterwegs" in _label_texts(main.panels), "hinweis fehlt: " + _label_texts(main.panels))
	eq(_untranslated(main.panels), [], "fehlende texte")
	main.state.wagon_away = false
	_done(main)


func test_the_hire_list_offers_the_carter_once_there_is_a_store() -> void:
	var main := await _setup()
	var p: Vector3 = main.player.position
	var id: int = main.state.start_site("vorratsschuppen", p.x, p.z - 8.0, 0.0)
	main.state.finish_site(id)
	ok("fuhrmann" in main.population.orders(), "auftrag da")
	eq(main.tr("ORDER_fuhrmann"), "Fuhrmann nach Bozeman")
	_done(main)
