extends SceneTree
## klickt wie ein mensch mit der maus durch die fenster. braucht eine anzeige (z. b. xvfb),
## weil der mauszeiger ohne fenster nicht gefangen werden kann.

var _main: Node
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := "user://settings_klicktest.cfg"
	var config := ConfigFile.new()
	config.set_value("grafik", "fullscreen", false)
	config.set_value("grafik", "resolution", Vector2i(1280, 720))
	config.save(path)
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	_main.settings_path = path
	_main.weather_seed = 1865
	_main.save_folder = "user://saves_klicktest"
	root.add_child(_main)
	await _frames(20)
	var state: RefCounted = _main.state
	_check(_main.hud.tutorial_text().contains("Maus"), "tutorial zeigt am anfang das erste ziel")
	if "nur=waffen" in OS.get_cmdline_user_args():
		await _guns()
		print("klicktest (nur waffen): %d fehlgeschlagen" % _failed)
		quit(1 if _failed > 0 else 0)
		return
	if "nur=seuche" in OS.get_cmdline_user_args():
		await _sick_herd()
		print("klicktest (nur seuche): %d fehlgeschlagen" % _failed)
		quit(1 if _failed > 0 else 0)
		return
	if "nur=feuer" in OS.get_cmdline_user_args():
		await _fire()
		print("klicktest (nur feuer): %d fehlgeschlagen" % _failed)
		quit(1 if _failed > 0 else 0)
		return

	_main._on_special({"kind": "wagon"})
	await _double_click_slot("other", state.wagon_storage.layout.slots.find("plane"))
	_check(state.inventory.count("plane") > 0, "plane per doppelklick nehmen")
	_check(_cursor_free(), "nach 'nehmen' ist der zeiger noch da")
	await _double_click_slot("other", state.wagon_storage.layout.slots.find("verpflegung"))
	_check(state.inventory.count("verpflegung") > 0, "zweiter doppelklick: verpflegung nehmen")
	await _click_back()
	_check(not _main.panels.is_open, "'zurück' schliesst das fenster")

	await _action("build")
	await _click_button("build:zelt")
	_check(_main.interaction.placing == "zelt" and not paused, "bauen wählen: fenster zu, bauplan in der hand")
	await _action("cancel")

	await _action("inventory")
	var food: int = state.inventory.count("verpflegung")
	await _click_button("eat:verpflegung")
	_check(state.inventory.count("verpflegung") == food - 1, "im inventar essen")
	_check(_cursor_free(), "nach 'essen' ist der zeiger noch da")
	food = state.inventory.count("verpflegung")
	await _click_button("drop:verpflegung")
	_check(state.inventory.count("verpflegung") == food - 1, "im inventar mit klick ablegen")
	await _click_button("dropall:verpflegung")
	_check(state.inventory.count("verpflegung") == 0, "im inventar alles ablegen")
	_check(_cursor_free(), "nach 'ablegen' ist der zeiger noch da")
	await _action("inventory")

	await _action("top_view")
	await _action("build")
	await _click_button("build:lagerfeuer")
	await _frames(10)
	await _click(Vector2(root.size) * Vector2(0.3, 0.6))
	_check(state.sites.size() == 1, "von oben mit der maus platziert")
	_check(_cursor_free(), "von oben bleibt der zeiger sichtbar")
	await _action("top_view")

	await _walkthrough()
	await _horse()
	await _hunt()
	await _village()
	await _business()
	await _town()
	await _trade()

	# ohne fenster fängt ein klick die maus wieder ein
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _click(Vector2(root.size) / 2.0)
	_check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "klick ins spiel fängt die maus")

	await _fire()
	await _sick_herd()
	await _guns()
	await _map()

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("klicktest: %d fehlgeschlagen" % _failed)
	quit(1 if _failed > 0 else 0)


func _cursor_free() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_VISIBLE


func _check(passed: bool, what: String) -> void:
	if not passed:
		_failed += 1
		print("FEHLER klicktest: ", what)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _click_button(key: String) -> void:
	await _frames(3)
	var button: Button = _main.panels._buttons.get(key)
	if button == null:
		_check(false, "knopf fehlt: " + key)
		return
	# lange listen scrollt man erst, bis der knopf zu sehen ist
	var scroll: Node = button.get_parent()
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll != null:
		(scroll as ScrollContainer).ensure_control_visible(button)
		await _frames(2)
	await _click(root.get_final_transform() * button.get_global_rect().get_center())


func _click_back() -> void:
	await _frames(3)
	for node: Node in _main.panels.find_children("*", "Button", true, false):
		if (node as Button).text == "MENU_BACK":
			await _click(root.get_final_transform() * (node as Button).get_global_rect().get_center())


func _click(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.warp_mouse(at)
	Input.parse_input_event(motion)
	await _frames(2)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		event.position = at
		event.global_position = at
		Input.parse_input_event(event)
		await _frames(2)
	await _frames(3)


## doppelklick auf einen platz des offenen fensters (box "player" oder "other")
func _double_click_slot(box: String, index: int) -> void:
	await _frames(3)
	var target: Control = null
	for view: Control in _main.panels._slot_views:
		if view.box == box and view.index == index:
			target = view
	if target == null:
		_check(false, "platz fehlt: %s %d" % [box, index])
		return
	var scroll: Node = target.get_parent()
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll != null:
		(scroll as ScrollContainer).ensure_control_visible(target)
		await _frames(2)
	var at: Vector2 = root.get_final_transform() * target.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.warp_mouse(at)
	Input.parse_input_event(motion)
	await _frames(2)
	for click in 2:
		for pressed: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			event.pressed = pressed
			event.double_click = click == 1 and pressed
			event.position = at
			event.global_position = at
			Input.parse_input_event(event)
			await _frames(2)
	await _frames(3)


func _action(action: String) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(3)


## der weg zur ersten hütte, nur mit tasten und maustaste. hingestellt und ausgerichtet wird direkt.
func _walkthrough() -> void:
	var state: RefCounted = _main.state
	var player: Node3D = _main.player
	state.inventory.counts.clear()
	for id: int in state.sites.keys():
		state.abandon(id)
	var start := player.position

	var tree := 0
	for i in state.trees.size():
		if state.trees[i].distance_to(Vector2(start.x, start.z)) < state.trees[tree].distance_to(Vector2(start.x, start.z)):
			tree = i
	var trunk := Vector3(state.trees[tree].x, 0.0, state.trees[tree].y)
	trunk.y = _main.map.terrain.height_at(trunk.x, trunk.z)
	await _stand(trunk + Vector3(2.0, 0.0, 0.0), trunk + Vector3(0.0, 1.2, 0.0))
	await _tap(KEY_2)
	_check(state.loadout.held() == "hammer", "taste 2 nimmt den hammer in die hand")
	await _tap(KEY_1)
	_check(state.loadout.held() == "axt", "taste 1 nimmt die axt in die hand")
	await _key(KEY_T, true)
	await _mouse(true)
	await _until(func() -> bool: return state.is_felled(tree))
	await _mouse(false)
	await _key(KEY_T, false)
	_check(state.is_felled(tree), "baum mit gehaltener maustaste fällen")

	var log_id := -1
	for id: int in state.items:
		if state.items[id].good == "stamm":
			log_id = id
	_check(log_id >= 0, "stamm liegt da")
	if log_id >= 0:
		var at := Vector3(state.items[log_id].x, 0.0, state.items[log_id].z)
		at.y = _main.map.terrain.height_at(at.x, at.z)
		await _stand(at + Vector3(1.8, 0.0, 0.3), at + Vector3(0.0, 0.15, 0.0))
		await _tap(KEY_E)
		_check(state.inventory.count("stamm") == 1, "stamm mit e aufheben")
		await _tap(KEY_G)
		_check(state.inventory.count("stamm") == 0, "stamm mit g ablegen")

	var wagon: Vector3 = _main.wagon.position
	await _stand(wagon + Vector3(0.0, 0.0, 2.6), wagon + Vector3(0.0, 1.0, 0.0))
	await _tap(KEY_E)
	_check(_main.panels.is_open, "e am wagen öffnet ihn")
	if state.wagon_storage.count("plane") > 0:
		await _double_click_slot("other", state.wagon_storage.layout.slots.find("plane"))
	else:
		state.inventory.add("plane", 1)
	await _click_back()

	await _stand(start, start + Vector3(0.0, 0.0, -5.0))
	await _tap(KEY_B)
	await _click_button("build:zelt")
	for step in 16:
		player.yaw = step * TAU / 16.0
		player.pitch = -0.3
		await _frames(6)
		if _main.interaction.placement_problem == "":
			break
	await _mouse(true)
	await _mouse(false)
	_check(state.sites.size() == 1, "zelt mit linksklick abstecken")
	if state.sites.size() != 1:
		return
	var site: RefCounted = state.sites.values()[0]
	var centre := Vector3(site.position.x, 0.0, site.position.y)
	centre.y = _main.map.terrain.height_at(centre.x, centre.z)
	var side := Basis(Vector3.UP, site.yaw) * Vector3(2.6, 0.0, 0.0)
	await _stand(centre + side, centre + Vector3(0.0, 0.7, 0.0))
	await _tap(KEY_2)
	await _key(KEY_T, true)
	await _mouse(true)
	await _until(func() -> bool: return site.complete())
	await _mouse(false)
	await _key(KEY_T, false)
	_check(site.complete(), "plane am umriss festmachen")

	state.needs.values.rest = 20.0
	var day: int = _main.clock.day_index()
	await _tap(KEY_E)
	_check(_main.clock.day_index() > day or state.needs.values.rest > 90.0, "am zelt schlafen")

	var z: float = start.z
	var x: float = load("res://world/terrain.gd").creek_x(z)
	var water := Vector3(x, -0.4, z)
	var bank := Vector3(x - 5.0, _main.map.terrain.height_at(x - 5.0, z), z)
	await _stand(bank + Vector3(2.5, 0.0, 0.0), water)
	state.needs.values.water = 10.0
	await _tap(KEY_E)
	_check(state.needs.values.water > 99.0, "am bach trinken")


## ein wapiti: mit dem gewehr in der hand schießen, mit gehaltener maustaste aufbrechen, fleisch und haut liegen da.
func _horse() -> void:
	var state: RefCounted = _main.state
	state.inventory.counts.clear()
	var start: Vector3 = _main.player.position
	state.horse.position = Vector2(start.x + 2.0, start.z)
	state.horse.yaw = PI / 2.0
	await _frames(5)
	await _stand(start, _main.horse_body.position + Vector3(0.0, 1.2, 0.0))
	_check(_main.interaction.target.get("kind", "") == "horse", "das pferd wird angesehen")
	await _action("horse")
	_check(_main.panels.is_open, "h am pferd öffnet die satteltaschen")
	await _click_back()
	await _action("interact")
	await _frames(5)
	_check(_main.riding, "e: aufgesessen")
	var from: Vector2 = state.horse.position
	Input.action_press("move_forward")
	await _until(func() -> bool: return state.horse.position.distance_to(from) > 3.0)
	Input.action_release("move_forward")
	_check(state.horse.position.distance_to(from) > 3.0, "geritten")
	await _until(func() -> bool: return absf(state.horse.speed) < 0.1)
	await _action("interact")
	await _frames(5)
	_check(not _main.riding and _main.player.input_enabled, "e: abgesessen")
	_main.player.position = start
	state.horse.position = Vector2(start.x - 40.0, start.z)


func _hunt() -> void:
	var state: RefCounted = _main.state
	var player: Node3D = _main.player
	state.inventory.counts.clear()
	state.inventory.add("gewehr", 1)
	state.inventory.add("patronen", 1)
	state.load_round("gewehr")
	state.wildlife.herds = {}
	state.wildlife.animals = {}
	# hier geht es um die bedienung, nicht um die treffsicherheit
	state.wildlife.spread_degrees = 0.0
	var start := player.position
	state.wildlife.add_herd("wapiti", Vector2(start.x + 30.0, start.z), 1)
	var id: int = state.wildlife.animals.keys()[0]
	await _stand(start, Vector3(start.x + 30.0, start.y, start.z))
	var at: Vector2 = state.wildlife.position_of(id)
	var body := Vector3(at.x, _main.map.terrain.height_at(at.x, at.y) + 0.8, at.y)
	await _stand(start, body)
	await _tap(KEY_6)
	_check(state.loadout.held() == "gewehr", "taste 6 nimmt das gewehr in die hand")
	await _mouse(true)
	await _mouse(false)
	_check(state.carcasses.size() == 1, "mit der linken maustaste ein wapiti erlegt")
	_check(state.wildlife.stock.wapiti == int(state.wildlife.species.wapiti.start) - 1, "der bestand sinkt")
	if state.carcasses.is_empty():
		return
	var carcass: Dictionary = state.carcasses.values()[0]
	var down := Vector3(carcass.x, _main.map.terrain.height_at(carcass.x, carcass.z), carcass.z)
	# von der seite, auf der nichts im weg steht (ein baum, ein stapel)
	for step in 8:
		await _stand(down + Basis(Vector3.UP, step * TAU / 8.0) * Vector3(0.0, 0.0, 2.0), down + Vector3(0.0, 0.3, 0.0))
		if _main.interaction.target.get("kind", "") == "carcass":
			break
	_check(_main.interaction.target.get("kind", "") == "carcass", "der kadaver wird angesehen")
	_check(_main.hud.hint_text().contains("aufbrechen"), "hinweis: aufbrechen")
	await _key(KEY_T, true)
	await _mouse(true)
	await _until(func() -> bool: return state.carcasses.is_empty())
	await _mouse(false)
	await _key(KEY_T, false)
	var meat := 0
	for item: Dictionary in state.items.values():
		if item.good == "frischfleisch":
			meat += item.count
	_check(meat == 7, "aufgebrochen: sieben einheiten frischfleisch")


## testhilfe im menü, dann jemanden ansehen, ansprechen und anheuern.
func _village() -> void:
	var before: int = _main.population.count()
	# je nach tempo der grafik kommt genau jetzt auch jemand von selbst an
	var newcomers: Array = []
	_main.population.arrived.connect(func(r: RefCounted) -> void: newcomers.append(r))
	await _tap(KEY_ESCAPE)
	await _click_menu("MENU_TESTAID")
	await _click_menu("TEST_residents")
	_check(_main.population.count() == before + 10 + newcomers.size(), "bewohner über das menü herbeirufen: vorher %d, zugezogen %d, jetzt %d" % [before, newcomers.size(), _main.population.count()])
	_check(not paused, "nach der testhilfe läuft das spiel weiter")
	_main.clock.total_minutes = floorf(_main.clock.total_minutes / 1440.0) * 1440.0 + 9.0 * 60.0
	while _main.clock.day_index() % 7 == 6:
		_main.clock.total_minutes += 1440.0
	await _frames(3)
	var start: Vector3 = _main.player.position
	var ahead := Vector3(start.x, 0.0, start.z - 2.0)
	var r: RefCounted = _main.population.add_resident(Vector2(ahead.x, ahead.z))
	r.clock = _main.population.total_minutes + 100000.0
	ahead.y = _main.map.terrain.height_at(ahead.x, ahead.z)
	await _stand(start, ahead + Vector3(0.0, 1.2, 0.0))
	await _tap(KEY_E)
	_check(_main.panels.is_open and _cursor_free(), "mit e ansprechen")
	await _click_button("hire:bauen")
	_check(r.order == "bauen", "mit klick anheuern")
	await _click_button("ask:town")
	_check(_cursor_free(), "im gespräch bleibt der zeiger sichtbar")
	await _click_back()
	_check(not _main.panels.is_open, "gespräch schließen")


## grundstück: ansehen, angebot wählen, pächter rufen und in die baustelle schauen.
func _business() -> void:
	await _action("build")
	await _click_button("build:grundstueck")
	_check(_main.interaction.placing == "grundstueck", "grundstück im baumenü")
	await _action("cancel")
	var state: RefCounted = _main.state
	var start: Vector3 = _main.player.position
	var id: int = state.start_site("grundstueck", start.x + 25.0, start.z - 20.0, 0.0)
	var sign_at := Vector3(start.x + 25.0, 0.0, start.z - 20.0 + 3.6)
	sign_at.y = _main.map.terrain.height_at(sign_at.x, sign_at.z)
	await _stand(sign_at + Vector3(0.0, 0.0, 2.2), sign_at + Vector3(0.0, 1.2, 0.0))
	await _tap(KEY_E)
	_check(_main.panels.is_open and _main.panels._buttons.has("offer:verkauf"), "am schild mit e")
	await _click_button("offer:verkauf")
	_check(state.sites[id].business.offer == "verkauf" and _cursor_free(), "angebot mit klick wählen")
	await _click_back()
	var money: float = state.money
	await _tap(KEY_ESCAPE)
	await _click_menu("MENU_TESTAID")
	await _click_menu("TEST_tenant")
	_check(state.is_private(id), "pächter über das menü rufen")
	_check(state.money > money, "grundstück verkauft")
	await _frames(5)
	_main._on_special({"kind": "building", "site": id})
	await _frames(3)
	_check(_main.panels.is_open and not _main.panels._buttons.has("offer:pacht"), "fenster vom betrieb")
	await _click_back()


## stadtkasse und bank mit der maus.
func _town() -> void:
	var state: RefCounted = _main.state
	await _action("inventory")
	await _click_button("goods")
	await _click_button("town")
	_check(_main.panels._buttons.has("rate+:kopf"), "stadtkasse aus der übersicht")
	await _click_button("rate+:kopf")
	_check(absf(state.town.rates.kopf - 2.5) < 0.0001 and _cursor_free(), "kopfsteuer mit klick erhöhen")
	await _click_button("rate+:gewerbe")
	await _click_button("rate-:gewerbe")
	_check(absf(state.town.rates.gewerbe - 12.0) < 0.0001, "lizenz rauf und runter")
	await _click_button("wages")
	_check(not state.town.wages, "schalter für die löhne")
	await _click_back()
	_check(not _main.panels.is_open, "stadtkasse schließen")
	var start: Vector3 = _main.player.position
	var id: int = state.start_site("bank", start.x - 25.0, start.z - 30.0, 0.0)
	state.finish_site(id)
	_main._on_special({"kind": "building", "site": id})
	await _frames(3)
	_check(_main.panels.is_open and _main.panels._buttons.has("deposit:10"), "bankfenster")
	var money: float = state.money
	await _click_button("deposit:10")
	_check(absf(state.bank.deposit - 10.0) < 0.001 and absf(state.money - (money - 10.0)) < 0.001, "10 $ einzahlen")
	await _click_button("borrow:10")
	_check(absf(state.bank.loan - 10.0) < 0.001, "10 $ leihen")
	await _click_button("repay:all")
	_check(state.bank.loan == 0.0, "alles zurückzahlen")
	await _click_button("withdraw:all")
	_check(state.bank.deposit == 0.0 and _cursor_free(), "alles abheben, zeiger bleibt da")
	await _click_back()


## am wagen nach bozeman: fenster öffnen, etwas verkaufen, losfahren, alles mit der maus.
func _trade() -> void:
	var wagon: Vector3 = _main.wagon.position
	await _stand(wagon + Vector3(0.0, 0.0, 2.6), wagon + Vector3(0.0, 1.0, 0.0))
	await _tap(KEY_E)
	await _click_button("bozeman")
	await _frames(3)
	_check(_main.panels.is_open and _main.panels._buttons.has("deal"), "handelsfenster per klick")
	await _click_button("deal")
	_check(_main.panels.is_open, "ohne auswahl wird nicht gefahren")
	var first := ""
	for good: String in _main.state.wagon_storage.counts:
		if _main.panels._buttons.has("sell+:" + good):
			first = good
			break
	_check(first != "", "etwas zu verkaufen")
	if first == "":
		return
	var money: float = _main.state.money
	var before: float = _main.clock.total_minutes
	await _click_button("sell+:" + first)
	await _click_button("deal")
	await _frames(5)
	_check(not _main.panels.is_open and _main.clock.total_minutes - before >= 2880.0, "zwei tage unterwegs")
	_check(_main.state.money > money, "mehr geld in der kasse")


## karte mit m öffnen, mit dem rad zoomen, einen ort auf dem blatt anklicken und hinreisen.
## ausbessern mit der maus, dann brennt das haus: ein eimer mit e.
func _fire() -> void:
	var state: RefCounted = _main.state
	var spot := Vector2.INF
	for ring in range(6, 60):
		for step in 16:
			var at: Vector2 = state.home_camp + Vector2.from_angle(step * TAU / 16.0) * ring * 3.0
			if spot == Vector2.INF and state.placement_problem("vorratsschuppen", at.x, at.y, 0.0) == "":
				spot = at
	var id: int = state.start_site("vorratsschuppen", spot.x, spot.y, 0.0)
	state.finish_site(id)
	var site: RefCounted = state.sites[id]
	site.condition = 60.0
	var body: Vector3 = _main.state_view.site_nodes[id].position
	var depth: float = state.catalog.buildings.vorratsschuppen.size[1]
	for good: String in state.inventory.counts.keys():
		state.inventory.remove(good, state.inventory.count(good))
	state.inventory.add(preload("res://sim/upkeep.gd").good_for(site), 1)
	state.sync_loadout()
	state.loadout.select_item("hammer")
	for way: Vector3 in [Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -1.0), Vector3(1.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0)]:
		await _stand(body + way * (depth / 2.0 + 1.4), body + Vector3(0.0, 1.1, 0.0))
		if _main.interaction.target.get("site", -1) == id:
			break
	_check(_main.interaction.target.get("site", -1) == id, "vor dem schuppen")
	# fast fertig, denn mit software-grafik dauert ein ganzes stück zu lange
	state.progress["mend:%d" % id] = state.catalog.minutes_per_part("vorratsschuppen") - 1.0
	await _mouse(true)
	await _until(func() -> bool: return site.condition > 60.0)
	await _mouse(false)
	_check(site.condition > 60.0, "mit hammer und holz ausgebessert: %.0f, hinweis %s" % [site.condition, _main.interaction._hint(_main.interaction.target)])
	await _tap(KEY_ESCAPE)
	await _click_menu("MENU_TESTAID")
	await _click_menu("TEST_fire")
	await _frames(5)
	_check(state.has_fire(), "feuer über das menü")
	for other: RefCounted in state.burning():
		if other != site:
			other.burning = 0.0
	site.burning = 0.5
	await _frames(20)
	_check(_main.fire_view.count() == 1, "flammen sind zu sehen")
	state.bucket = true
	await _tap(KEY_E)
	_check(not state.bucket, "mit e gelöscht")
	site.burning = 0.0
	await _frames(20)
	_check(_main.fire_view.count() == 0, "das feuer ist aus")


## krankes vieh über die testhilfe, dann im fenster der koppel baden und den kadaver verbrennen lassen.
func _sick_herd() -> void:
	var state: RefCounted = _main.state
	var at: Vector2 = state.home_camp + Vector2(0.0, 420.0)
	var id: int = state.start_site("koppel", at.x, at.y, 0.0)
	state.finish_site(id)
	var herd: Dictionary = state.sites[id].herd
	await _tap(KEY_ESCAPE)
	await _click_menu("MENU_TESTAID")
	await _click_menu("TEST_sick")
	await _frames(5)
	_check(herd.scab > 0.0 and herd.dead > 0, "krankes vieh über das menü")
	for pair: Array in [["baden", "raeudebad"], ["kadaver", "stamm"]]:
		for good: String in state.inventory.counts.keys():
			state.inventory.remove(good, state.inventory.count(good))
		state.inventory.add(pair[1], 1)
		_main.panels.open_station(id)
		await _frames(5)
		await _click_button("recipe:" + pair[0])
		_check(state.recipe(id).job == pair[0], "auftrag per klick: " + pair[0])
		await _click_button("supply")
		_check(state.sites[id].input.count(pair[1]) == 1, "material eingelegt: " + pair[1])
		await _click_back()
		state.produce(id, 1000.0)
	_check(herd.dips == 1, "das erste bad ist fertig")
	_check(herd.dead == 0, "der kadaver ist verbrannt")


## schießstand über das menü, dann mit der maus schießen und mit r laden.
func _guns() -> void:
	var state: RefCounted = _main.state
	for good: String in state.inventory.counts.keys():
		state.inventory.remove(good, state.inventory.count(good))
	state.sync_loadout()
	# weit draußen in der prärie ist nichts im weg
	_main.travel_to(state.home_camp + Vector2(30.0, 900.0))
	await _frames(40)
	state.wildlife.spread_degrees = 0.0
	await _tap(KEY_ESCAPE)
	await _click_menu("MENU_TESTAID")
	await _click_menu("TEST_range")
	await _frames(5)
	var site: RefCounted = state.sites.values().filter(func(s: RefCounted) -> bool: return s.building == "zielscheibe").back()
	var center: Vector3 = _main.shot_view.target_center(site)
	var spot: Vector3 = _main.player.position
	await _stand(spot, center)
	state.loadout.select_item("revolver")
	await _frames(3)
	await _mouse(true)
	await _mouse(false)
	_check(state.loaded.revolver == 5, "mit der maus geschossen")
	_check(state.marks.get(site.id, []).size() == 1, "ein loch in der scheibe, meldung: " + _main.hud.message_text())
	_check(_main.hud.ammo_text().contains("5 / 6"), "munition unten: " + _main.hud.ammo_text())
	await _tap(KEY_R)
	_check(_main.interaction.loading_share() >= 0.0, "r beginnt zu laden")
	_main.interaction.advance_loading(9.5)
	await _until(func() -> bool: return state.loaded.revolver == 6)
	_check(state.loaded.revolver == 6, "wieder voll")
	await _stand(center + Basis(Vector3.UP, site.yaw) * Vector3(0.0, 0.0, 1.8) - Vector3(0.0, 1.3, 0.0), center)
	await _tap(KEY_E)
	_check(not state.marks.has(site.id), "mit e sind die löcher zu")


func _map() -> void:
	var state: RefCounted = _main.state
	state.weather.still = true
	state.weather.kind = "klar"
	state.weather.snow = 0.0
	state.predators.clear()
	state.known_places.forest = state.day
	for key: String in state.needs.values:
		state.needs.values[key] = 100.0
	state.inventory.remove("stamm", state.inventory.count("stamm"))
	state.horse.trust = 60.0
	state.horse.position = Vector2(_main.player.position.x + 4.0, _main.player.position.z)
	await _tap(KEY_M)
	_check(_main.panels.is_open and _cursor_free(), "m öffnet die karte")
	var view: Control = _main.panels.map_view
	await _frames(5)
	var middle: Vector2 = root.get_final_transform() * view.get_global_rect().get_center()
	for i in 6:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.position = middle
		wheel.global_position = middle
		wheel.pressed = true
		Input.parse_input_event(wheel)
		await _frames(2)
	_check(view.zoom == 1.0, "das mausrad zoomt hinaus: %.2f" % view.zoom)
	var goal: Dictionary = {}
	for place: Dictionary in state.landmarks:
		if place.id == "forest":
			goal = place
	await _click(root.get_final_transform() * (view.get_global_rect().position + view.to_screen(goal.at)))
	await _frames(3)
	_check(view.selected == "forest", "ein klick auf der karte wählt den ort")
	await _click_button("travel")
	await _frames(5)
	_check(Vector2(_main.player.position.x, _main.player.position.z).distance_to(goal.at) < 40.0, "angekommen")
	_check(not _main.panels.is_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "danach geht das spiel weiter")


func _click_menu(key: String) -> void:
	await _frames(3)
	for node: Node in _main.menu.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == key and button.is_visible_in_tree():
			await _click(root.get_final_transform() * button.get_global_rect().get_center())
			return
	_check(false, "menüknopf fehlt: " + key)


func _stand(at: Vector3, look_at: Vector3) -> void:
	var player: Node3D = _main.player
	player.position = Vector3(at.x, _main.map.terrain.height_at(at.x, at.z) + 0.05, at.z)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	var towards := (look_at - (player.position + Vector3(0.0, player.eye_height, 0.0))).normalized()
	player.yaw = atan2(-towards.x, -towards.z)
	player.pitch = asin(towards.y)
	for i in 12:
		await physics_frame
	await _frames(2)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	for i in 4:
		await physics_frame
	await _frames(2)


func _tap(code: Key) -> void:
	await _key(code, true)
	await _key(code, false)


func _mouse(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	event.position = Vector2(root.size) / 2.0
	Input.parse_input_event(event)
	for i in 4:
		await physics_frame
	await _frames(2)


func _until(done: Callable) -> void:
	var limit := Time.get_ticks_msec() + 30000
	while not done.call() and Time.get_ticks_msec() < limit:
		await process_frame
