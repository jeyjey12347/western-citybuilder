extends "res://tests/test_case.gd"
## kisten und lager mit plätzen: bauen, füllen, ziehen im fenster, speichern.

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const MainScene = preload("res://main.tscn")
const PATH := "user://settings_chest_test.cfg"


func _new() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.wagon_position = Vector2(60, 60)
	return state


func _chest(state: WorldState) -> int:
	var id := state.start_site("kiste", 0.0, 0.0, 0.0)
	state.finish_site(id)
	return id


func test_the_chest_costs_boards_and_nails() -> void:
	var catalog := Catalog.load_default()
	eq(catalog.materials("kiste"), {"brett": 6, "nagelpaket": 1}, "material")
	ok(catalog.buildings.has("kiste"), "gebäude")


func test_a_finished_chest_has_its_own_slots() -> void:
	var state := _new()
	var id := _chest(state)
	var chest := state.chest_of(id)
	ok(chest != null, "kiste hat plätze")
	eq(chest.slot_count, 18, "18 plätze")
	ok(state.storage_of(id) == null, "kein lager für träger und händler")
	eq(state.chest_of(999), null, "unbekannte nummer")


func test_a_chest_under_construction_has_no_slots() -> void:
	var state := _new()
	var id := state.start_site("kiste", 0.0, 0.0, 0.0)
	ok(state.chest_of(id) == null, "noch nicht fertig")


func test_goods_move_between_body_and_chest() -> void:
	var state := _new()
	var chest := state.chest_of(_chest(state))
	state.inventory.add("brett", 3)
	state.sync_loadout()
	var from: int = state.inventory.layout.slots.find("brett")
	eq(state.inventory.move_stack(from, chest, 4), 3, "drei bretter umgezogen")
	eq(chest.layout.slots[4], "brett", "auf dem gewählten platz")
	eq(chest.count("brett"), 3, "in der kiste")
	eq(state.inventory.count("brett"), 0, "nicht mehr am körper")
	eq(state.inventory.layout.slots.find("brett"), -1, "platz am körper frei")


func test_the_chest_has_a_weight_limit() -> void:
	var state := _new()
	var chest := state.chest_of(_chest(state))
	eq(chest.add("brett", 100), 18, "150 kg tragen 18 bretter (8 kg), nicht mehr")
	eq(chest.weight(), 144.0, "gewicht")


func test_chest_goods_do_not_count_as_village_stock() -> void:
	var state := _new()
	var chest := state.chest_of(_chest(state))
	chest.add("brett", 5)
	eq(state.stock("brett"), 0, "träger kommen nicht heran")
	eq(state.goods_overview().get("brett", {}).get("kiste", 0), 5, "übersicht zeigt kisten")


func test_chest_survives_saving() -> void:
	var state := _new()
	var id := _chest(state)
	var chest := state.chest_of(id)
	chest.add("brett", 7)
	chest.add("verpflegung", 5)
	chest.sync_slots()
	chest.layout.move(chest.layout.slots.find("verpflegung"), 10)
	var copy := _new()
	copy.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	var again := copy.chest_of(id)
	eq(again.count("brett"), 7, "bretter")
	eq(again.layout.slots[10], "verpflegung", "platz gemerkt")


func test_wagon_and_shed_have_slots() -> void:
	var state := _new()
	eq(state.wagon_storage.slot_count, 63, "wagen")
	var shed := state.start_site("vorratsschuppen", 0.0, 0.0, 0.0)
	state.finish_site(shed)
	eq(state.storage_of(shed).slot_count, 72, "schuppen")
	var laden := state.start_site("laden", 20.0, 0.0, 0.0)
	state.finish_site(laden)
	eq(state.storage_of(laden).slot_count, 0, "laden bleibt eine liste")


func test_wagon_layout_survives_saving() -> void:
	var state := _new()
	state.wagon_storage.sync_slots()
	var from: int = state.wagon_storage.layout.slots.find("verpflegung")
	state.wagon_storage.layout.move(from, 40)
	var copy := _new()
	copy.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	eq(copy.wagon_storage.layout.slots[40], "verpflegung", "platz im wagen gemerkt")


# --- fenster ---

func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame
	await tree.process_frame


func _setup() -> Node:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var main: Node = MainScene.instantiate()
	main.settings_path = PATH
	main.save_folder = "user://saves_chest_test"
	tree.root.add_child(main)
	await _frames(30)
	return main


func _done(main: Node) -> void:
	tree.paused = false
	Engine.max_fps = 0
	main.free()


func test_chest_window_moves_stacks() -> void:
	var main := await _setup()
	var id := _chest(main.state)
	main.state.inventory.add("brett", 3)
	main._on_special({"kind": "building", "site": id})
	await _frames(3)
	ok(main.panels.is_open, "fenster offen")
	eq(main.panels.other_slot_count(), 18, "18 kistenplätze")
	eq(main.panels.slot_count(), 27, "27 plätze am körper")
	main.state.sync_loadout()
	var from: int = main.state.inventory.layout.slots.find("brett")
	main.panels.slot_drop(from, 2, "player", "other")
	await _frames(3)
	eq(main.state.chest_of(id).count("brett"), 3, "bretter in der kiste")
	eq(main.state.chest_of(id).layout.slots[2], "brett", "auf platz 3")
	main.panels.slot_quick("other", 2)
	await _frames(3)
	eq(main.state.inventory.count("brett"), 3, "doppelklick holt sie zurück")
	_done(main)


func test_tools_stay_with_the_player() -> void:
	var main := await _setup()
	var id := _chest(main.state)
	main._on_special({"kind": "building", "site": id})
	await _frames(3)
	main.panels.slot_drop(0, 0, "player", "other")
	eq(main.state.chest_of(id).stacks(), 0, "nichts in der kiste")
	eq(main.state.loadout.slots[0], "axt", "werkzeug am platz")
	_done(main)


func test_a_good_can_be_held_with_an_empty_hand() -> void:
	var main := await _setup()
	main.state.inventory.add("brett", 3)
	main.state.sync_loadout()
	var slot: int = main.state.inventory.layout.slots.find("brett")
	main.state.loadout.select(slot)
	await _frames(5)
	eq(main.state.loadout.held(), "brett", "ware gewählt")
	ok(not main.state.holding("axt"), "kein werkzeug in der hand")
	main.state.loadout.select(0)
	_done(main)
