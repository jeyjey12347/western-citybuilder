extends "res://tests/test_case.gd"

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")


func _flat(_x: float, _z: float) -> float:
	return 0.0


func _new() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = _flat
	state.water_at = func(x: float, _z: float) -> bool: return x > 100.0
	state.trees = [Vector2(10, 0), Vector2(30, 30)]
	state.rocks = [Vector2(-10, 0)]
	state.wagon_position = Vector2(60, 60)
	return state


func _logs(state: WorldState) -> int:
	var total := 0
	for item: Dictionary in state.items.values():
		if item.good == "stamm":
			total += item.count
	return total


func test_start_equipment() -> void:
	var s := _new()
	eq(s.money, 180.0, "geld")
	eq(s.wagon_storage.count("verpflegung"), 60, "verpflegung")
	eq(s.wagon_storage.count("plane"), 1, "plane")
	near(s.tools.axt, 100.0, 0.001, "axt")


func test_felling_takes_25_minutes_and_keeps_progress() -> void:
	var s := _new()
	ok(not s.fell(0, 15.0), "zu früh fertig")
	eq(_logs(s), 0, "noch keine stämme")
	near(s.work_share("tree:0", "faellen"), 0.6, 0.001, "anteil")
	ok(s.fell(0, 10.0), "nicht fertig")
	eq(_logs(s), 2, "stämme")
	ok(s.is_felled(0), "baum steht noch")
	ok(not s.fell(0, 100.0), "gefällten baum nochmal gefällt")
	near(s.tools.axt, 99.8, 0.001, "abnutzung")


func test_broken_tool_cannot_work() -> void:
	var s := _new()
	s.tools.axt = 0.0
	ok(not s.fell(0, 100.0), "mit kaputter axt gefällt")


func test_picking_up_leaves_the_rest() -> void:
	var s := _new()
	var id := s.drop("brett", 6, 0.0, 0.0)
	eq(s.pick_up(id), 3, "genommen")
	eq(s.items[id].count, 3, "rest")
	eq(s.pick_up(id), 0, "volle hände")
	eq(s.items[id].count, 3, "nichts verloren")


func test_sawing_turns_one_log_into_six_boards() -> void:
	var s := _new()
	var id := s.drop("stamm", 1, 0.0, 0.0)
	ok(s.saw(id, 90.0), "nicht gesägt")
	ok(not s.items.has(id), "stamm liegt noch")
	var boards := 0
	for item: Dictionary in s.items.values():
		boards += item.count if item.good == "brett" else 0
	eq(boards, 6, "bretter")


func test_rock_gives_stones_until_empty() -> void:
	var s := _new()
	for i in WorldState.STONES_PER_ROCK:
		ok(s.gather(0, 60.0), "stein %d" % i)
	ok(not s.gather(0, 60.0), "leerer fels gibt noch")


func test_placing_rejects_water_slope_tree_and_overlap() -> void:
	var s := _new()
	eq(s.placement_problem("blockhuette", 0.0, 0.0, 0.0), "", "freier platz")
	eq(s.placement_problem("blockhuette", 120.0, 0.0, 0.0), "PLACE_WATER", "wasser")
	eq(s.placement_problem("blockhuette", 11.0, 0.0, 0.0), "PLACE_TREE", "baum")
	eq(s.placement_problem("blockhuette", 7449.0, 0.0, 0.0), "PLACE_EDGE", "rand")
	s.height_at = func(x: float, _z: float) -> float: return x * 0.2
	eq(s.placement_problem("blockhuette", -30.0, 0.0, 0.0), "PLACE_SLOPE", "hang")
	s.height_at = _flat
	s.start_site("blockhuette", 0.0, 0.0, 0.0)
	eq(s.placement_problem("brunnen", 2.0, 1.0, 0.0), "PLACE_OCCUPIED", "überschneidung")


func test_rotated_footprint_is_checked() -> void:
	var s := _new()
	s.trees = [Vector2(0, 3.0)]
	eq(s.placement_problem("blockhuette", 0.0, 0.0, 0.0), "", "quer passt es")
	eq(s.placement_problem("blockhuette", 0.0, 0.0, PI / 2.0), "PLACE_TREE", "gedreht nicht")


func _build(s: WorldState, site: int, part: int) -> bool:
	var good: String = s.part_good(site, part)
	s.inventory.add(good, 1)
	return s.build(site, part, 1000.0)


func test_cabin_grows_log_by_log_bottom_up() -> void:
	var s := _new()
	var id := s.start_site("blockhuette", 0.0, 0.0, 0.0)
	eq(s.sites[id].available(), [0, 1, 2, 3], "erste lage")
	s.inventory.add("stamm", 1)
	ok(not s.build(id, 4, 100.0), "zweite lage ohne erste")
	eq(s.inventory.count("stamm"), 1, "stamm weg")
	ok(not s.build(id, 0, 5.0), "nach 5 minuten schon fest")
	ok(s.build(id, 0, 2.5), "nach 7,5 minuten nicht fest")
	eq(s.inventory.count("stamm"), 0, "stamm verbraucht")
	ok(not s.sites[id].complete(), "schon fertig")
	for part in range(1, 24):
		ok(_build(s, id, part), "teil %d" % part)
	ok(s.sites[id].complete(), "nicht fertig")
	eq(s.sites[id].available(), [], "nichts mehr offen")


func test_building_needs_the_material_in_hand() -> void:
	var s := _new()
	var id := s.start_site("blockhuette", 0.0, 0.0, 0.0)
	ok(not s.build(id, 0, 100.0), "ohne stamm gebaut")


func test_only_the_top_layer_can_be_taken_down() -> void:
	var s := _new()
	var id := s.start_site("blockhuette", 0.0, 0.0, 0.0)
	for part in 5:
		_build(s, id, part)
	eq(s.sites[id].removable(), [4], "nur die oberste lage")
	ok(not s.take_down(id, 0), "unteres teil abgenommen")
	ok(s.take_down(id, 4), "oberes nicht abgenommen")
	eq(s.inventory.count("stamm"), 1, "ohne verlust zurück")


func test_finished_building_cannot_be_taken_apart() -> void:
	var s := _new()
	var id := s.start_site("lagerfeuer", 0.0, 0.0, 0.0)
	_build(s, id, 0)
	_build(s, id, 1)
	eq(s.sites[id].removable(), [], "fertiges gebäude")


func test_pile_takes_only_needed_material() -> void:
	var s := _new()
	var id := s.start_site("lagerfeuer", 0.0, 0.0, 0.0)
	s.inventory.add("brett", 2)
	eq(s.deliver(id), 0, "bretter braucht das feuer nicht")
	s.inventory.add("stamm", 1)
	eq(s.deliver(id), 1, "stamm geliefert")
	eq(s.sites[id].pile, {"stamm": 1}, "stapel")
	eq(s.take_from_pile(id, "stamm"), 1, "zurück")
	eq(s.sites[id].pile, {}, "stapel leer")


func test_abandoning_an_empty_site() -> void:
	var s := _new()
	var id := s.start_site("lagerfeuer", 0.0, 0.0, 0.0)
	_build(s, id, 0)
	ok(not s.abandon(id), "mit teilen aufgegeben")
	s.take_down(id, 0)
	ok(s.abandon(id), "leerer platz bleibt")
	ok(not s.sites.has(id), "noch da")


func test_storage_in_wagon_and_shed() -> void:
	var s := _new()
	s.inventory.add("brett", 3)
	eq(s.store(s.wagon_storage, "brett", 3), 3, "eingeladen")
	eq(s.inventory.count("brett"), 0, "hände leer")
	eq(s.withdraw(s.wagon_storage, "brett", 10), 3, "ausgeladen")
	var id := s.start_site("vorratsschuppen", 0.0, 0.0, 0.0)
	eq(s.storage_of(id), null, "unfertiger schuppen lagert nichts")
	for part in s.catalog.buildings.vorratsschuppen.parts.size():
		_build(s, id, part)
	near(s.storage_of(id).capacity_kg, 2000.0, 0.001, "platz")


func test_tree_grows_back_after_four_seasons() -> void:
	var s := _new()
	eq(s.regrow_days(), 4 * s.catalog.days_per_season, "vier jahreszeiten")
	s.fell(0, 40.0)
	s.new_day(59)
	ok(s.is_felled(0), "zu früh nachgewachsen")
	s.new_day(60)
	ok(not s.is_felled(0), "nicht nachgewachsen")


func test_regrowth_is_a_fraction_that_rises_with_the_days() -> void:
	var s := _new()
	near(s.regrowth(0), 1.0, 0.0001, "stehender baum ist ausgewachsen")
	s.fell(0, 40.0)
	near(s.regrowth(0), 0.0, 0.0001, "gerade gefällt")
	s.new_day(30)
	near(s.regrowth(0), 0.5, 0.0001, "halbe zeit")
	near(s.regrowth(0, 0.3), 30.3 / 60.0, 0.0001, "angefangener tag zählt mit")
	s.new_day(60)
	near(s.regrowth(0), 1.0, 0.0001, "wieder ein baum")


func test_a_tree_under_a_building_does_not_grow() -> void:
	var s := _new()
	s.fell(0, 40.0)
	s.start_site("blockhuette", 10.0, 0.0, 0.0)
	s.new_day(40)
	near(s.regrowth(0), 0.0, 0.0001, "setzling mitten in der hütte")


func test_no_regrowth_inside_a_building() -> void:
	var s := _new()
	s.fell(0, 40.0)
	s.start_site("blockhuette", 10.0, 0.0, 0.0)
	s.new_day(100)
	ok(s.is_felled(0), "baum wächst durch die hütte")


func test_state_survives_a_round_trip_through_json() -> void:
	var s := _new()
	s.fell(0, 40.0)
	s.fell(1, 10.0)
	s.gather(0, 60.0)
	s.inventory.add("brett", 2)
	s.wagon_position = Vector2(3, 4)
	s.wagon_yaw = 1.5
	var id := s.start_site("lagerfeuer", 0.0, 0.0, 0.5)
	_build(s, id, 0)
	s.inventory.add("stamm", 1)
	s.deliver(id)
	var copy := _new()
	copy.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	eq(copy.to_dict(), s.to_dict(), "gleicher zustand")
	ok(copy.is_felled(0), "baum")
	near(copy.work_share("tree:1", "faellen"), 0.4, 0.001, "fortschritt")
	ok(copy.sites[id].placed.has(0), "gebautes teil")
	ok(copy.build(id, 1, 0.1) == false, "weiterbauen braucht material")


func test_wagon_blocks_building() -> void:
	var s := _new()
	s.wagon_position = Vector2.ZERO
	eq(s.placement_problem("blockhuette", 1.0, 0.0, 0.0), "PLACE_OCCUPIED", "wagen")
