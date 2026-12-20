extends "res://tests/test_case.gd"

const Loadout = preload("res://sim/loadout.gd")

const TOOLS := ["axt", "hammer", "saege", "schaufel", "spitzhacke"]


func _new() -> Loadout:
	var loadout := Loadout.new()
	loadout.sync(TOOLS)
	return loadout


func test_the_tools_start_in_the_hotbar_in_order() -> void:
	var loadout := _new()
	eq(loadout.slots.size(), Loadout.HOTBAR + Loadout.BACKPACK, "plätze")
	eq(loadout.slots.slice(0, 5), TOOLS, "werkzeuge in den ersten fünf plätzen")
	eq(loadout.slots[5], "", "sechster platz leer")
	eq(loadout.held(), "axt", "in der hand")
	eq(loadout.selected, 0, "gewählter platz")


func test_a_new_item_takes_the_first_free_hotbar_slot() -> void:
	var loadout := _new()
	loadout.sync(TOOLS + ["gewehr"])
	eq(loadout.slots[5], "gewehr", "gewehr")
	eq(loadout.slot_of("gewehr"), 5, "platz")


func test_an_item_that_is_gone_leaves_its_slot_free() -> void:
	var loadout := _new()
	loadout.sync(TOOLS + ["gewehr"])
	loadout.select(5)
	eq(loadout.held(), "gewehr", "gewehr in der hand")
	loadout.sync(TOOLS)
	eq(loadout.slot_of("gewehr"), -1, "weg")
	eq(loadout.held(), "", "leere hand")


func test_when_the_hotbar_is_full_new_items_go_to_the_backpack() -> void:
	var loadout := Loadout.new()
	var many := ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k"]
	loadout.sync(many)
	eq(loadout.slots.slice(0, 9), many.slice(0, 9), "leiste voll")
	eq(loadout.slots[9], "j", "rucksack")
	eq(loadout.slots[10], "k", "rucksack")


func test_syncing_twice_changes_nothing() -> void:
	var loadout := _new()
	loadout.move(0, 7)
	var before := loadout.slots.duplicate()
	loadout.sync(TOOLS)
	eq(loadout.slots, before, "gleich geblieben")


func test_moving_swaps_two_slots() -> void:
	var loadout := _new()
	loadout.move(0, 3)
	eq(loadout.slots[0], "schaufel", "getauscht")
	eq(loadout.slots[3], "axt", "getauscht")


func test_moving_into_an_empty_slot_and_into_the_backpack() -> void:
	var loadout := _new()
	loadout.move(1, 12)
	eq(loadout.slots[1], "", "frei")
	eq(loadout.slots[12], "hammer", "im rucksack")
	loadout.move(12, 8)
	eq(loadout.slots[8], "hammer", "zurück in die leiste")


func test_moving_to_the_same_or_a_wrong_slot_does_nothing() -> void:
	var loadout := _new()
	var before := loadout.slots.duplicate()
	loadout.move(2, 2)
	loadout.move(-1, 3)
	loadout.move(3, 99)
	eq(loadout.slots, before, "unverändert")


func test_the_selected_slot_keeps_its_place_not_its_item() -> void:
	var loadout := _new()
	loadout.move(0, 3)
	eq(loadout.selected, 0, "platz bleibt")
	eq(loadout.held(), "schaufel", "jetzt die schaufel")


func test_select_and_scroll() -> void:
	var loadout := _new()
	loadout.select(4)
	eq(loadout.held(), "spitzhacke", "vierter")
	loadout.select(20)
	eq(loadout.selected, 4, "außerhalb der leiste bleibt")
	loadout.scroll(1)
	eq(loadout.selected, 5, "weiter")
	loadout.select(8)
	loadout.scroll(1)
	eq(loadout.selected, 0, "umgebrochen")
	loadout.scroll(-1)
	eq(loadout.selected, 8, "zurück umgebrochen")


func test_select_item_picks_its_slot() -> void:
	var loadout := _new()
	ok(loadout.select_item("saege"), "gefunden")
	eq(loadout.held(), "saege", "säge in der hand")
	ok(not loadout.select_item("gewehr"), "nicht vorhanden")
	eq(loadout.held(), "saege", "bleibt")


func test_an_item_in_the_backpack_cannot_be_selected_by_item() -> void:
	var loadout := _new()
	loadout.move(0, 15)
	ok(not loadout.select_item("axt"), "im rucksack nicht in der hand")


func test_round_trip_through_json() -> void:
	var loadout := _new()
	loadout.sync(TOOLS + ["gewehr"])
	loadout.move(2, 14)
	loadout.select(5)
	var copy := Loadout.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(loadout.to_dict())))
	eq(copy.slots, loadout.slots, "plätze")
	eq(copy.selected, 5, "gewählt")


func test_broken_save_data_is_tolerated() -> void:
	var loadout := Loadout.new()
	loadout.from_dict({"slots": ["axt", 5, null], "selected": 99})
	eq(loadout.slots.size(), Loadout.HOTBAR + Loadout.BACKPACK, "größe")
	eq(loadout.slots[0], "axt", "gültiger eintrag")
	eq(loadout.slots[1], "", "falscher typ")
	eq(loadout.selected, 0, "gewählter platz im bereich")
	loadout.from_dict({})
	eq(loadout.slots.size(), Loadout.HOTBAR + Loadout.BACKPACK, "leer")


func test_a_duplicate_in_a_save_is_dropped() -> void:
	var loadout := Loadout.new()
	loadout.from_dict({"slots": ["axt", "axt"], "selected": 0})
	loadout.sync(["axt"])
	eq(loadout.slots.count("axt"), 1, "nur einmal")
