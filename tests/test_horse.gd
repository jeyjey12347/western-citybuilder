extends "res://tests/test_case.gd"
## das pferd: gangarten, ausdauer, vertrauen, futter, satteltaschen, rufen, reiten im spiel (design 5.6, 5.7, 9.19).

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const MainScene = preload("res://main.tscn")
const PATH := "user://settings_horse_test.cfg"
const DRY := {"water": false, "grade": 0.0}


func _new() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.disease_on = false
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.predators.clear()
	return state


## reitet `seconds` geradeaus und gibt den weg in metern zurück.
func _ride(state: WorldState, gait: String, seconds: float, ground: Dictionary = DRY) -> float:
	var way := 0.0
	for i in int(seconds * 10.0):
		way += state.horse.ride(0.1, 1.0, 0.0, gait, ground) * 0.1
	return way


func test_gaits_match_the_design() -> void:
	var state := _new()
	near(_ride(state, "gehen", 60.0), 102.0, 2.0, "schritt 1,7 m/s")
	near(_ride(state, "joggen", 60.0), 240.0, 5.0, "trab 4 m/s")
	eq(state.horse.gait, "joggen")
	near(state.horse.stamina.value, 100.0 - 60.0 * 0.15 * state.horse.cost_factor(DRY), 0.5, "trab kostet wenig")


func test_a_gallop_lasts_about_a_minute_then_only_a_walk() -> void:
	var state := _new()
	state.horse.trust = 60.0
	near(state.horse.cost_factor(DRY), 1.0, 0.001, "vertrautes pferd ohne last auf ebenem boden")
	var way := _ride(state, "sprinten", 66.0)
	ok(way > 600.0 and way < 680.0, "rund 650 m: %.0f" % way)
	_ride(state, "sprinten", 4.0)
	ok(state.horse.stamina.exhausted, "erschöpft")
	eq(state.horse.gait, "gehen", "nur noch schritt")
	near(state.horse.trust, 57.0, 0.01, "zuschanden geritten kostet vertrauen, einmal")
	_ride(state, "gehen", 30.0)
	_ride(state, "sprinten", 1.0)
	eq(state.horse.gait, "sprinten", "nach der pause geht es wieder")


func test_it_picks_up_speed_and_brakes_gradually() -> void:
	var state := _new()
	ok(state.horse.ride(0.1, 1.0, 0.0, "sprinten", DRY) < 1.0, "nicht sofort schnell")
	_ride(state, "sprinten", 5.0)
	near(state.horse.speed, 10.0, 0.01)
	state.horse.ride(0.5, 0.0, 0.0, "gehen", DRY)
	near(state.horse.speed, 7.0, 0.01, "bremst mit 6 m/s²")


func test_it_turns_tighter_when_slow_and_backs_up_slowly() -> void:
	var state := _new()
	var start: float = state.horse.yaw
	state.horse.ride(0.1, 0.0, 1.0, "gehen", DRY)
	near(state.horse.yaw - start, 0.16, 0.001, "auf der stelle")
	_ride(state, "sprinten", 5.0)
	start = state.horse.yaw
	state.horse.ride(0.1, 1.0, 1.0, "sprinten", DRY)
	near(state.horse.yaw - start, 0.07, 0.001, "im galopp weite bögen")
	for i in 60:
		state.horse.ride(0.1, -1.0, 0.0, "sprinten", DRY)
	near(state.horse.speed, -0.8, 0.001, "rückwärts nur langsam")


func test_water_slope_and_load_slow_or_tire_it() -> void:
	var state := _new()
	_ride(state, "sprinten", 3.0, {"water": true, "grade": 0.0})
	near(state.horse.speed, 1.7, 0.01, "durchs wasser im schritt")
	var flat: float = state.horse.cost_factor(DRY)
	ok(state.horse.cost_factor({"water": false, "grade": 0.3}) > flat * 1.5, "bergauf")
	near(state.horse.cost_factor({"water": false, "grade": -0.3}), flat, 0.001, "bergab nicht teurer")
	state.horse.bags.add("stein", 4)
	ok(state.horse.cost_factor(DRY) > flat, "beladen")
	state.horse.speed = 0.0
	_ride(state, "gehen", 3.0, {"water": false, "grade": 1.2})
	eq(state.horse.speed, 0.0, "zu steil: es bleibt stehen")


func test_trust_grows_with_care_once_a_day() -> void:
	var state := _new()
	near(state.horse.trust, 50.0, 0.001)
	ok(not state.groom(5.0), "halb gestriegelt")
	ok(state.groom(5.0), "fertig")
	near(state.horse.trust, 54.0, 0.001)
	ok(not state.can_groom(), "heute schon gestriegelt")
	state.inventory.add("heu", 1)
	ok(state.feed_horse(), "heu aus der hand")
	near(state.horse.trust, 56.0, 0.001)
	eq(state.inventory.count("heu"), 0)
	state.inventory.add("heu", 1)
	state.horse.food = 50.0
	ok(state.feed_horse(), "fressen darf es öfter")
	near(state.horse.trust, 56.0, 0.001, "vertrauen nur einmal am tag")
	state.new_day(1)
	ok(state.can_groom(), "am nächsten tag wieder")


func test_a_full_horse_does_not_eat_twice() -> void:
	var state := _new()
	state.inventory.add("heu", 1)
	ok(state.feed_horse(), "gefüttert")
	state.inventory.add("heu", 1)
	ok(not state.feed_horse(), "satt und heute schon gefüttert")
	eq(state.inventory.count("heu"), 1, "heu bleibt")


func test_in_winter_it_needs_hay_and_grazes_otherwise() -> void:
	var state := _new()
	state.new_day(30)
	near(state.horse.food, 100.0, 0.001, "bis zum herbst findet es gras")
	state.horse.bags.add("heu", 2)
	state.new_day(47)
	eq(state.horse.bags.count("heu"), 0, "heu aus den satteltaschen gefressen")
	near(state.horse.food, 75.0, 0.001, "am dritten wintertag ohne heu")
	state.new_day(50)
	near(state.horse.food, 0.0, 0.001, "leer")
	near(state.horse.max_stamina(), 50.0, 0.001, "hungrig nur halbe ausdauer")
	ok(state.horse.trust < 50.0, "es nimmt es dir übel")
	state.new_day(62)
	near(state.horse.food, 100.0, 0.001, "im frühling erholt es sich")


func test_it_eats_from_a_nearby_paddock_of_yours() -> void:
	var state := _new()
	var id := state.start_site("koppel", state.horse.position.x + 40.0, state.horse.position.y, 0.0)
	state.finish_site(id)
	state.sites[id].output.add("heu", 50)
	state.new_day(55)
	near(state.horse.food, 100.0, 0.001, "satt")
	eq(state.sites[id].output.count("heu"), 39, "elf wintertage, elf einheiten")


func test_it_comes_when_called_if_it_trusts_you() -> void:
	var state := _new()
	var at: Vector2 = state.horse.position
	eq(state.horse.call_to(at + Vector2(50, 0)), "", "es kommt")
	ok(state.horse.coming, "unterwegs")
	eq(state.horse.call_to(at + Vector2(400, 0)), "MSG_HORSE_TOO_FAR")
	state.horse.trust = 20.0
	eq(state.horse.call_to(at + Vector2(50, 0)), "MSG_HORSE_IGNORES")


func test_a_shy_horse_bolts_from_a_shot_a_trusting_one_does_not() -> void:
	var state := _new()
	var at: Vector2 = state.horse.position
	state.horse.hear_shot(at + Vector2(10, 0))
	near(state.horse.bolting, 0.0, 0.001, "vertraut: bleibt stehen")
	state.horse.trust = 20.0
	state.horse.hear_shot(at + Vector2(100, 0))
	near(state.horse.bolting, 0.0, 0.001, "weit weg")
	state.horse.hear_shot(at + Vector2(10, 0))
	ok(state.horse.bolting > 0.0, "scheut")
	for i in 80:
		state.horse.wander(0.1)
	ok(state.horse.position.distance_to(at) > 20.0, "davongelaufen")
	near(state.horse.bolting, 0.0, 0.001, "beruhigt sich")


func test_bags_hold_forty_kilos_and_goods_in_them_spoil() -> void:
	var state := _new()
	eq(state.horse.bags.add("brett", 20), 5, "fünf bretter zu 8 kg")
	eq(state.goods_overview().brett.satteltaschen, 5, "in der übersicht")
	state.horse.bags.remove("brett", 5)
	state.horse.bags.add("frischfleisch", 2)
	state.new_day(3)
	eq(state.horse.bags.count("frischfleisch"), 0, "verdirbt wie überall")


func test_the_horse_survives_saving_and_old_saves_get_one() -> void:
	var state := _new()
	state.horse.position = Vector2(12, 34)
	state.horse.yaw = 1.5
	state.horse.trust = 77.0
	state.horse.food = 60.0
	state.horse.stamina.value = 42.0
	state.horse.bags.add("brett", 2)
	state.groom(10.0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	var copy := _new()
	copy.from_dict(saved)
	eq(copy.horse.position, Vector2(12, 34))
	near(copy.horse.trust, 81.0, 0.001)
	near(copy.horse.food, 60.0, 0.001)
	near(copy.horse.stamina.value, 42.0, 0.01)
	eq(copy.horse.bags.count("brett"), 2)
	ok(not copy.can_groom(), "heute schon gestriegelt")
	saved.erase("horse")
	saved.wagon_x = 50.0
	copy.from_dict(saved)
	ok(copy.horse.position.distance_to(copy.wagon_position) < 10.0, "steht beim wagen")
	near(copy.horse.trust, 50.0, 0.001)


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
	main.save_folder = "user://saves_horse_test"
	tree.root.add_child(main)
	await _frames(30)
	main.state.predators.clear()
	return main


func _done(main: Node) -> void:
	for action: String in ["move_forward", "jog", "move_left"]:
		Input.action_release(action)
	tree.paused = false
	Engine.max_fps = 0
	main.free()


func test_mount_ride_and_dismount() -> void:
	var main := await _setup()
	var from: Vector2 = main.state.horse.position
	main._on_special({"kind": "horse"})
	ok(main.riding, "aufgesessen")
	Input.action_press("move_forward")
	await _frames(120)
	ok(main.state.horse.position.distance_to(from) > 1.5, "es geht vorwärts")
	near(Vector2(main.player.position.x, main.player.position.z).distance_to(main.state.horse.position), 0.0, 0.5, "die figur sitzt oben")
	ok(main.player.position.y + main.player.eye_height > main.map.terrain.height_at(main.player.position.x, main.player.position.z) + 2.0, "blick von oben")
	Input.action_release("move_forward")
	await _frames(60)
	main.dismount()
	ok(not main.riding, "abgesessen")
	var gap: float = Vector2(main.player.position.x, main.player.position.z).distance_to(main.state.horse.position)
	ok(gap > 0.8 and gap < 3.0, "daneben: %.1f m" % gap)
	ok(main.player.input_enabled and not main.player.seated, "wieder zu fuß")
	_done(main)


func test_no_jumping_off_at_speed_and_no_log_on_the_shoulder() -> void:
	var main := await _setup()
	main.state.inventory.add("stamm", 1)
	main.mount()
	ok(not main.riding, "nicht mit einem stamm")
	main.state.inventory.counts.clear()
	main.mount()
	main.state.horse.speed = 8.0
	main.dismount()
	ok(main.riding, "erst langsamer werden")
	main.state.horse.speed = 0.0
	main.dismount()
	ok(not main.riding, "abgesessen")
	_done(main)


func test_the_called_horse_walks_up_to_you() -> void:
	var main := await _setup()
	var here := Vector2(main.player.position.x, main.player.position.z)
	main.state.horse.position = here + Vector2(-20.0, 6.0)
	main.call_horse()
	ok(main.state.horse.coming, "gerufen")
	await _frames(500)
	ok(main.state.horse.position.distance_to(here) < 4.5, "da: %.1f m" % main.state.horse.position.distance_to(here))
	ok(not main.state.horse.coming, "bleibt stehen")
	_done(main)


func test_saving_on_horseback_loads_beside_the_horse() -> void:
	var main := await _setup()
	main.mount()
	eq(main.save_to_slot("quick"), "")
	main.dismount(true)
	main.state.horse.position += Vector2(10, 0)
	main.mount()
	eq(main.load_slot("quick"), "")
	ok(not main.riding, "nach dem laden zu fuß")
	ok(Vector2(main.player.position.x, main.player.position.z).distance_to(main.state.horse.position) < 3.0, "neben dem pferd")
	_done(main)


func test_the_window_shows_the_bags_and_feeds() -> void:
	var main := await _setup()
	main.state.inventory.add("heu", 1)
	main.open_horse()
	await _frames(3)
	ok(main.panels.is_open, "offen")
	eq(main.panels.other_slot_count(), 9, "neun plätze")
	ok(main.panels._buttons.has("feed"), "füttern")
	main.panels._buttons["feed"].pressed.emit()
	await _frames(3)
	eq(main.state.inventory.count("heu"), 0, "gefressen")
	_done(main)
