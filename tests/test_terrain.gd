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


# --- das ganze tal (6.1) ---

## höhen der mitte, bevor es das große tal gab: häuser, bäume und spielstände stehen darauf.
const HOME := [[0.0,64.5,-0.7821],[-49.0,-78.0,-0.1041],[104.5,-18.5,2.4074],[143.5,-7.0,16.0778],[57.0,134.0,-0.4571],[-140.5,-42.5,12.8131],[128.5,-2.0,10.0508],[59.5,-123.0,-0.0593],[-98.5,145.0,2.0645],[-92.5,-6.0,1.7713],[-45.0,-97.5,-0.0649],[19.0,50.0,-0.2783],[-37.5,-47.5,0.002],[26.5,41.5,-0.719],[19.0,82.0,-0.3479],[-68.5,-58.5,-1.0169],[-89.5,-128.5,1.05],[129.5,86.5,9.0518],[-97.5,11.5,2.2153],[34.5,-149.0,0.8476],[-6.0,138.5,-0.4418],[-144.0,-8.0,14.4996],[1.5,124.0,0.2197],[-18.0,21.0,-0.0563],[112.0,-29.0,3.5804],[-53.5,-128.5,0.3177],[129.0,117.0,8.5202],[60.0,115.0,-0.5619],[11.0,-46.0,0.2035],[-50.0,-97.0,-0.2398],[149.5,-86.0,17.1923],[-34.0,-70.0,-0.0044],[121.5,145.0,7.0878],[-74.0,92.0,1.4144],[-66.0,131.5,0.4458],[-121.5,-66.0,7.7882],[37.5,5.5,1.4058],[125.0,114.0,6.8463],[34.5,-36.0,1.2285],[130.0,-101.5,9.4382],[150.0,150.0,18.4171],[-150.0,-150.0,17.5777]]


func test_the_home_ground_is_exactly_as_before() -> void:
	var t := Terrain.new()
	for spot: Array in HOME:
		near(t.height_at(spot[0], spot[1]), spot[2], 0.001, "bei %s, %s" % [spot[0], spot[1]])


func test_there_is_no_step_at_the_old_edge() -> void:
	var t := Terrain.new()
	for i in range(-150, 151, 10):
		for side: Array in [[Vector2(150.0, i), Vector2(1, 0)], [Vector2(-150.0, i), Vector2(-1, 0)], [Vector2(i, 150.0), Vector2(0, 1)], [Vector2(i, -150.0), Vector2(0, -1)]]:
			var at: Vector2 = side[0]
			var on: Vector2 = at + side[1] * 0.5
			ok(absf(t.height_at(at.x, at.y) - t.height_at(on.x, on.y)) < 0.6, "stufe bei %s" % at)


func test_the_creek_runs_through_the_whole_valley() -> void:
	var t := Terrain.new()
	var last := Terrain.creek_x(-Terrain.WORLD_HALF)
	for z in range(int(-Terrain.WORLD_HALF), int(Terrain.WORLD_HALF), 20):
		var x := Terrain.creek_x(z)
		ok(absf(x - last) < 30.0, "der bach springt bei z=%d" % z)
		last = x
		near(t.height_at(x, z), -Terrain.CREEK_DEPTH, 0.2, "bett bei z=%d" % z)
		ok(t.height_at(x + 9.0, z) > Terrain.WATER_LEVEL and t.height_at(x - 9.0, z) > Terrain.WATER_LEVEL, "ufer bei z=%d" % z)


func test_prairie_in_the_middle_mountains_at_the_sides() -> void:
	var t := Terrain.new()
	var prairie := 0
	for z in range(-6000, 4001, 500):
		if t.height_at(1200.0, z) < 110.0:
			prairie += 1
		var west := -INF
		var east := -INF
		for x in range(5200, 7500, 100):
			east = maxf(east, t.height_at(x, z))
			west = maxf(west, t.height_at(-x, z))
		ok(west > 350.0 and east > 350.0, "berge bei z=%d: %.0f und %.0f m" % [z, west, east])
	ok(prairie >= 19, "talboden flach: %d von 21" % prairie)


func test_the_canyon_is_a_narrow_cut_you_can_walk_through() -> void:
	var t := Terrain.new()
	var deep := 0
	for i in range(1, 17):
		var p := Terrain.canyon_point(i / 20.0)
		var q := Terrain.canyon_point(i / 20.0 + 0.002)
		var along := (q - p).normalized()
		var across := Vector2(-along.y, along.x)
		var floor_height := t.height_at(p.x, p.y)
		var walls := minf(t.height_at(p.x + across.x * 70.0, p.y + across.y * 70.0), t.height_at(p.x - across.x * 70.0, p.y - across.y * 70.0))
		if walls - floor_height > 30.0:
			deep += 1
		ok(absf(t.height_at(q.x, q.y) - floor_height) / p.distance_to(q) < 0.95, "begehbar bei %.2f" % (i / 20.0))
	ok(deep >= 12, "steile wände auf %d von 16 stellen" % deep)


func test_forest_grows_on_the_slopes_and_not_in_creek_or_on_peaks() -> void:
	var t := Terrain.new()
	eq(t.forest_at(Terrain.creek_x(3000.0), 3000.0), 0.0, "im bach")
	var sums := {"prärie": 0.0, "hang": 0.0, "gipfel": 0.0}
	var counts := {"prärie": 0, "hang": 0, "gipfel": 0}
	for x in range(-7400, 7401, 200):
		for z in range(-7000, 7001, 400):
			var h := t.height_at(x, z)
			var zone := "gipfel" if h > 950.0 else ("hang" if h > 180.0 and h < 650.0 else ("prärie" if h < 60.0 else ""))
			if zone != "":
				sums[zone] += t.forest_at(x, z)
				counts[zone] += 1
	ok(counts.hang > 100 and counts["prärie"] > 100 and counts.gipfel > 3, "genug stellen: %s" % counts)
	ok(sums.hang / counts.hang > 0.4, "hangwald %.2f" % (sums.hang / counts.hang))
	ok(sums["prärie"] / counts["prärie"] < 0.15, "offene prärie %.2f" % (sums["prärie"] / counts["prärie"]))
	ok(sums.gipfel / counts.gipfel < 0.1, "kahle gipfel")
