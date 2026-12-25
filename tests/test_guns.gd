extends "res://tests/test_case.gd"
## waffen in der hand (design 9.28): laden, reichweite, wirkung, hindernisse, zielscheibe.

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Gun = preload("res://sim/gun.gd")

const EYE := Vector3(0.0, 1.6, 0.0)


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wildlife.spread_degrees = 0.0
	state.wildlife.herds = {}
	state.wildlife.animals = {}
	state.predators.clear()
	return state


func _arm(state: WorldState, weapon: String, packs: int = 3) -> void:
	state.inventory.add(weapon, 1)
	state.inventory.add("patronen", packs)
	while state.load_round(weapon) == "":
		pass


## ein tier in dieser entfernung; gibt die schussrichtung zurück.
func _aim(state: WorldState, species: String, far: float) -> Vector3:
	state.wildlife.herds = {}
	state.wildlife.animals = {}
	state.wildlife.add_herd(species, Vector2(far, 0.0), 1)
	var at: Vector2 = state.wildlife.position_of(state.wildlife.animals.keys()[0])
	return (Vector3(at.x, state.wildlife.species[species].height * 0.5, at.y) - EYE).normalized()


# --- laden ---

func test_every_weapon_is_loaded_round_by_round() -> void:
	for entry: Array in [["gewehr", 1], ["revolver", 6], ["repetiergewehr", 16], ["patronenrevolver", 6]]:
		var state := _state()
		eq(state.load_round(entry[0]), "MSG_NO_RIFLE", "ohne waffe")
		state.inventory.add(entry[0], 1)
		eq(state.load_round(entry[0]), "MSG_NO_AMMO", "ohne patronen")
		state.inventory.add("patronen", 1)
		for i in entry[1]:
			eq(state.load_round(entry[0]), "", "%s schuss %d" % [entry[0], i + 1])
		eq(state.loaded[entry[0]], entry[1], entry[0] + " voll")
		eq(state.load_round(entry[0]), "MSG_GUN_FULL", "mehr passt nicht hinein")
		eq(state.rounds, 20 - entry[1], "der rest steckt in der angebrochenen packung")
		eq(state.ammo(), 20 - entry[1], "vorrat ohne das, was im lauf ist")


func test_an_empty_gun_does_not_fire() -> void:
	var state := _state()
	state.inventory.add("revolver", 1)
	eq(state.fire(EYE, Vector3.BACK, 1.0, "revolver").problem, "MSG_NO_AMMO", "gar keine munition")
	state.inventory.add("patronen", 1)
	eq(state.fire(EYE, Vector3.BACK, 1.0, "revolver").problem, "MSG_NOT_LOADED", "nicht geladen")
	state.load_round("revolver")
	ok(state.fire(EYE, Vector3.BACK, 1.0, "revolver").ok, "schuss")
	eq(state.loaded.revolver, 0, "wieder leer")


func test_history_sets_the_rates() -> void:
	var guns: Dictionary = Catalog.load_default().weapons
	near(60.0 / guns.gewehr.load, 3.0, 0.5, "vorderlader: drei schuss je minute")
	ok(guns.revolver.load * 6.0 >= 45.0, "perkussionsrevolver: laden dauert rund eine minute")
	ok(guns.repetiergewehr.rounds == 16 and 60.0 / guns.repetiergewehr.gap > 14.0, "henry: 16 schuss, über 14 je minute")
	ok(guns.revolver.effective >= 45.0 and guns.revolver.effective <= 70.0, "colt 1860: 45 bis 70 m")
	ok(guns.patronenrevolver.load < guns.revolver.load * 0.5, "metallpatronen laden schneller")


# --- wirkung ---

func test_damage_falls_with_distance() -> void:
	var guns: Dictionary = Catalog.load_default().weapons
	eq(Gun.damage(guns.revolver, 20.0), 35.0, "nah")
	eq(Gun.damage(guns.revolver, 60.0), 35.0, "bis zur vollen wirkung")
	ok(Gun.damage(guns.revolver, 110.0) < 25.0, "weit")
	eq(Gun.damage(guns.revolver, 200.0), 0.0, "zu weit")
	eq(Gun.damage(guns.gewehr, 300.0), 60.0, "das gewehr trägt weit")


func test_a_revolver_only_wounds_an_elk() -> void:
	var state := _state()
	_arm(state, "revolver")
	var shot := state.fire(EYE, _aim(state, "wapiti", 25.0), 1.0, "revolver")
	ok(shot.hit and shot.wounded, "angeschossen")
	eq(state.carcasses.size(), 0, "es lebt")
	near(shot.distance, 25.0, 3.0, "entfernung")
	var id: int = state.wildlife.animals.keys()[0]
	var at: Vector2 = state.wildlife.position_of(id)
	shot = state.fire(EYE, (Vector3(at.x, 0.8, at.y) - EYE).normalized(), 1.0, "revolver")
	ok(shot.hit and not shot.get("wounded", false), "der zweite schuss tötet")
	eq(state.carcasses.size(), 1, "kadaver")
	var rifle := _state()
	_arm(rifle, "gewehr")
	rifle.fire(EYE, _aim(rifle, "wapiti", 25.0), 1.0, "gewehr")
	eq(rifle.carcasses.size(), 1, "dem gewehr reicht einer")


func test_a_revolver_does_not_reach_as_far_as_a_rifle() -> void:
	var state := _state()
	_arm(state, "revolver")
	ok(not state.fire(EYE, _aim(state, "wapiti", 220.0), 1.0, "revolver").hit, "220 m sind zu weit")
	_arm(state, "gewehr")
	ok(state.fire(EYE, _aim(state, "wapiti", 220.0), 1.0, "gewehr").hit, "nicht für das gewehr")


func test_a_wall_stops_the_bullet() -> void:
	var state := _state()
	_arm(state, "gewehr")
	var aim := _aim(state, "wapiti", 60.0)
	var wall := func(_aim_now: Vector3) -> Dictionary: return {"along": 20.0, "target": {"kind": "building", "site": 7}}
	var shot := state.fire(EYE, aim, 1.0, "gewehr", wall)
	ok(shot.ok and not shot.hit, "das wapiti lebt")
	eq(shot.stopped.target.site, 7, "die wand ist getroffen")
	state.load_round("gewehr")
	var hill := func(_aim_now: Vector3) -> Dictionary: return {"along": 200.0, "target": {}}
	aim = _aim(state, "wapiti", 60.0)
	ok(state.fire(EYE, aim, 1.0, "gewehr", hill).hit, "der hang dahinter stört nicht")


func test_a_bear_takes_two_rifle_balls_or_three_from_the_henry() -> void:
	for entry: Array in [["gewehr", 2], ["repetiergewehr", 3], ["revolver", 3]]:
		var state := _state()
		var id: int = state.predators.add_pack("baer", Vector2(20.0, 0.0), 1, 99)
		var shots := 0
		while not state.predators.packs.is_empty() and shots < 9:
			state.predators.strike(id, 0, state, Gun.damage(state.catalog.weapons[entry[0]], 20.0))
			shots += 1
		eq(shots, entry[1], entry[0])


# --- handel ---

func test_goods_prices_and_years() -> void:
	var state := _state()
	near(state.buy_price("repetiergewehr"), 42.0 * state.buy_price("gewehr") / 20.0, 0.1, "henry 42 $, vorderlader 20 $")
	ok(state.available("repetiergewehr"), "das henry gibt es seit 1862")
	ok(not state.available("patronenrevolver"), "den colt 1873 noch nicht")
	eq(state.trade({}, {"patronenrevolver": 1}), "TRADE_NOT_SOLD", "nicht zu kaufen")
	state.day = (1873 - 1865) * 60
	ok(state.available("patronenrevolver"), "ab 1873")
	near(state.price("patronenrevolver") if state.prices.has("patronenrevolver") else preload("res://sim/economy.gd").base(state, "patronenrevolver"), 17.0, 0.3, "17 $ im geld von 1873")


# --- zielscheibe ---

func test_rings_count_from_the_middle() -> void:
	eq(Gun.ring(Vector2(0.0, 0.0)), 10, "mitte")
	eq(Gun.ring(Vector2(0.06, 0.0)), 9, "knapp daneben")
	eq(Gun.ring(Vector2(0.0, -0.48)), 1, "rand")
	eq(Gun.ring(Vector2(0.4, 0.4)), 0, "vorbei")


func test_saving_keeps_the_loaded_rounds() -> void:
	var state := _state()
	_arm(state, "revolver", 1)
	state.fire(EYE, Vector3.BACK, 1.0, "revolver")
	var copy := _state()
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	copy.from_dict(data)
	eq(copy.loaded, {"revolver": 5}, "fünf im revolver")
	eq(copy.rounds, 14, "vierzehn lose")
	data.erase("loaded")
	copy.from_dict(data)
	eq(copy.loaded, {}, "alter spielstand: ungeladen")


# --- im spiel ---

func _main() -> Node:
	var main: Node = preload("res://main.tscn").instantiate()
	main.settings_path = "user://settings_guns_test.cfg"
	main.save_folder = "user://saves_guns_test"
	tree.root.add_child(main)
	await _frames(10)
	main.state.weather.still = true
	main.state.wildlife.spread_degrees = 0.0
	return main


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame
	await tree.process_frame


func _hold(main: Node, weapon: String, packs: int = 2) -> void:
	main.state.inventory.add(weapon, 1)
	main.state.inventory.add("patronen", packs)
	main.state.sync_loadout()
	main.state.loadout.select_item(weapon)


func test_loading_takes_its_time_and_stops_when_you_run() -> void:
	var main := await _main()
	_hold(main, "gewehr")
	main.interaction.reload()
	main.interaction.advance_loading(10.0)
	eq(main.state.loaded.get("gewehr", 0), 0, "nach zehn sekunden noch nicht")
	near(main.interaction.loading_share(), 0.5, 0.05, "halb geladen")
	main.player.velocity = Vector3(5.0, 0.0, 0.0)
	main.interaction.advance_loading(10.0)
	eq(main.state.loaded.get("gewehr", 0), 0, "beim rennen lädt man nicht")
	main.player.velocity = Vector3.ZERO
	main.interaction.advance_loading(10.1)
	eq(main.state.loaded.gewehr, 1, "geladen")
	ok(main.interaction.loading_share() < 0.0, "fertig")
	main.free()


func test_the_revolver_can_shoot_before_it_is_full() -> void:
	var main := await _main()
	_hold(main, "revolver")
	main.interaction.shoot()
	eq(main.state.loaded.get("revolver", 0), 0, "leer: statt zu schießen wird geladen")
	ok(main.interaction.loading_share() >= 0.0, "lädt")
	main.interaction.advance_loading(20.5)
	eq(main.state.loaded.revolver, 2, "zwei kammern")
	main.interaction.shoot()
	eq(main.state.loaded.revolver, 1, "geschossen")
	ok(main.interaction.loading_share() < 0.0, "das laden ist abgebrochen")
	main.interaction.shoot()
	eq(main.state.loaded.revolver, 1, "der hahn muss erst wieder gespannt werden")
	ok(main.hud.ammo_text().contains("1 / 6"), "anzeige: " + main.hud.ammo_text())
	main.free()


func test_target_practice_shows_rings_smoke_and_a_mark() -> void:
	var main := await _main()
	main.run_test_aid("range")
	await _frames(3)
	var site: RefCounted = null
	for other: RefCounted in main.state.sites.values():
		if other.building == "zielscheibe":
			site = other
	ok(site != null, "die scheibe steht")
	for weapon: String in ["gewehr", "revolver", "repetiergewehr", "patronenrevolver"]:
		ok(main.state.inventory.count(weapon) == 1, weapon + " in den taschen")
		ok(main.state.loaded.get(weapon, 0) > 0, weapon + " ist geladen")
		ok(main.state.loadout.slot_of(weapon) < 9, weapon + " liegt in der leiste")
	var center: Vector3 = main.shot_view.target_center(site)
	var way: Vector3 = center - (main.player.position + Vector3(0.0, main.player.eye_height, 0.0))
	main.player.yaw = atan2(-way.x, -way.z)
	main.player.pitch = asin(way.normalized().y)
	main.state.loadout.select_item("gewehr")
	await _frames(1)
	main.interaction.shoot()
	eq(main.state.marks[site.id].size(), 1, "ein loch")
	ok(main.hud.message_text().contains("Ring"), "meldung: " + main.hud.message_text())
	ok(main.hud.marker_visible(), "treffermarke")
	ok(main.shot_view.puffs() > 0, "pulverrauch")
	main.free()


func test_nobody_shoots_at_the_neighbours() -> void:
	var main := await _main()
	_hold(main, "revolver")
	main.state.load_round("revolver")
	main.player.yaw = 0.0
	main.player.pitch = 0.0
	var at: Vector3 = main.player.position + Vector3(0.0, 0.0, -8.0)
	main.population.add_resident(Vector2(at.x, at.z))
	await _frames(3)
	main.interaction.shoot()
	eq(main.state.loaded.revolver, 1, "der finger bleibt gerade")
	ok(main.hud.message_text().contains("Schusslinie"), "meldung: " + main.hud.message_text())
	main.free()


func test_the_sights_of_every_gun_meet_in_the_middle() -> void:
	for weapon: String in ["revolver", "repetiergewehr", "patronenrevolver"]:
		var model: Node3D = preload("res://world/held_models.gd").build(weapon)
		ok(model != null, weapon + " hat ein modell")
		if model == null:
			continue
		var highest := -INF
		for part: Node in model.get_children():
			if part.name.begins_with("Korn"):
				highest = maxf(highest, part.position.y + part.mesh.size.y / 2.0)
		near(highest, 0.0, 0.002, weapon + ": spitze des korns auf der visierlinie")
		model.free()
