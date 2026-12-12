extends "res://tests/test_case.gd"

const Terrain = preload("res://world/terrain.gd")


func test_same_input_same_height() -> void:
	near(Terrain.new().height_at(37.0, -12.0), Terrain.new().height_at(37.0, -12.0), 0.0001, "gleich")


func test_creek_bed_is_below_the_bank() -> void:
	var t := Terrain.new()
	for z: float in [-120.0, -40.0, 0.0, 65.0, 130.0]:
		var bed := t.height_at(Terrain.creek_x(z), z)
		var bank := t.height_at(Terrain.creek_x(z) + 8.0, z)
		near(bed, -Terrain.CREEK_DEPTH, 0.15, "bachbett bei z=%d" % z)
		ok(bank > Terrain.WATER_LEVEL, "ufer unter wasser bei z=%d" % z)


func test_edges_are_higher_than_the_valley() -> void:
	var t := Terrain.new()
	ok(t.height_at(148.0, 0.0) > t.height_at(20.0, 0.0) + 8.0, "ostrand nicht höher")
	ok(t.height_at(-148.0, 0.0) > t.height_at(-20.0, 0.0) + 8.0, "westrand nicht höher")


func test_no_step_steeper_than_walkable() -> void:
	var t := Terrain.new()
	var steepest := 0.0
	for z in range(-149, 149, 3):
		for x in range(-149, 149, 3):
			steepest = maxf(steepest, absf(t.height_at(x + 1.0, z) - t.height_at(x, z)))
	ok(steepest < 0.8, "steilste stufe je meter: %.2f" % steepest)
