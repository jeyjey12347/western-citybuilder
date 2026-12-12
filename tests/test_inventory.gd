extends "res://tests/test_case.gd"

const Catalog = preload("res://sim/catalog.gd")
const Inventory = preload("res://sim/inventory.gd")


func _new() -> Inventory:
	return Inventory.new(Catalog.load_default())


func test_three_boards_fit_the_fourth_does_not() -> void:
	var inv := _new()
	eq(inv.add("brett", 6), 3, "genommen")
	eq(inv.add("brett", 1), 0, "vierte")
	near(inv.weight(), 24.0, 0.001, "gewicht")


func test_body_limit_is_thirty_kilo() -> void:
	var inv := _new()
	inv.add("stein", 1)
	eq(inv.add("brett", 1), 0, "25 + 8 kg")
	eq(inv.add("nagelpaket", 10), 5, "nur 5 kg frei")


func test_one_log_on_the_shoulder() -> void:
	var inv := _new()
	eq(inv.add("stamm", 2), 1, "nur einer")
	ok(inv.has_heavy_load(), "schulterlast")
	eq(inv.add("brett", 3), 3, "stamm zählt nicht zu den 30 kg")


func test_removing_never_goes_below_zero() -> void:
	var inv := _new()
	inv.add("brett", 2)
	eq(inv.remove("brett", 5), 2, "entfernt")
	eq(inv.count("brett"), 0, "rest")
	eq(inv.remove("stamm", 1), 0, "nichts da")


func test_round_trip() -> void:
	var inv := _new()
	inv.add("stamm", 1)
	inv.add("brett", 2)
	var copy := _new()
	copy.from_dict(inv.to_dict())
	eq([copy.count("stamm"), copy.count("brett")], [1, 2], "inhalt")
