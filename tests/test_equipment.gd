extends "res://tests/test_case.gd"

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")


func _state() -> WorldState:
	return WorldState.new(Catalog.load_default())


func test_a_new_game_holds_the_axe() -> void:
	var s := _state()
	eq(s.loadout.held(), "axt", "in der hand")
	ok(s.holding("axt"), "axt in der hand")
	ok(not s.holding("hammer"), "hammer liegt in der leiste")
	ok(s.holding(""), "ohne werkzeug geht immer")
	eq(s.loadout.slots.slice(0, 5), ["axt", "hammer", "saege", "schaufel", "spitzhacke"], "leiste")


func test_picking_up_the_rifle_puts_it_on_the_bar() -> void:
	var s := _state()
	eq(s.loadout.slot_of("gewehr"), -1, "noch kein gewehr")
	s.inventory.add("gewehr", 1)
	s.sync_loadout()
	eq(s.loadout.slot_of("gewehr"), 5, "gewehr in der leiste")
	s.inventory.remove("gewehr", 1)
	s.sync_loadout()
	eq(s.loadout.slot_of("gewehr"), -1, "weg, wenn nicht mehr getragen")


func test_a_tool_in_the_backpack_is_not_in_hand() -> void:
	var s := _state()
	s.loadout.move(0, 12)
	ok(not s.holding("axt"), "axt im rucksack")
	s.loadout.move(12, 0)
	ok(s.holding("axt"), "axt wieder in der hand")


func test_the_loadout_survives_a_save() -> void:
	var s := _state()
	s.inventory.add("gewehr", 1)
	s.sync_loadout()
	s.loadout.move(1, 13)
	s.loadout.select(5)
	var copy := _state()
	copy.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	eq(copy.loadout.slots, s.loadout.slots, "plätze")
	eq(copy.loadout.held(), "gewehr", "in der hand")


func test_an_old_save_without_a_loadout_gets_the_default() -> void:
	var s := _state()
	var data: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	data.erase("loadout")
	var copy := _state()
	copy.loadout.move(0, 14)
	copy.from_dict(data)
	eq(copy.loadout.slots.slice(0, 5), ["axt", "hammer", "saege", "schaufel", "spitzhacke"], "grundordnung")
	eq(copy.loadout.held(), "axt", "axt")
