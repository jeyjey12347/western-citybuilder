extends "res://tests/test_case.gd"

const Models = preload("res://world/models.gd")
const TestMap = preload("res://world/test_map.gd")


func _map() -> Node3D:
	var map: Node3D = TestMap.new()
	tree.root.add_child(map)
	map.build()
	return map


func test_models_stand_on_the_ground_at_real_size() -> void:
	for name: String in ["pine_tree_1", "common_tree_1", "stone_4", "grass_1", "tree_stump_1"]:
		var mesh: ArrayMesh = Models.mesh(name)
		ok(mesh != null and mesh.get_surface_count() > 0, "modell fehlt: " + name)
		var box := mesh.get_aabb()
		ok(box.position.y > -0.8 and box.size.y > 0.3 and box.size.y < 8.0, "%s: höhe %s" % [name, box])


func test_every_asset_file_is_listed() -> void:
	var listed := FileAccess.get_file_as_string("res://assets.md")
	for folder: String in DirAccess.get_directories_at("res://assets"):
		ok("assets/%s" % folder in listed, "ordner fehlt in assets.md: " + folder)
		for file: String in DirAccess.get_files_at("res://assets/" + folder):
			if file.ends_with(".glb"):
				ok(file in listed, "fehlt in assets.md: " + file)


func test_the_forest_has_several_kinds_of_trees() -> void:
	var map := _map()
	ok(map.tree_kinds().size() >= 4, "nur %d baumarten" % map.tree_kinds().size())
	eq(map.tree_positions.size(), 600, "gleich viele bäume wie vorher")
	map.free()


func test_felling_hides_exactly_that_tree() -> void:
	var map := _map()
	var before: int = map.standing_trees()
	map.set_tree_visible(7, false)
	eq(map.standing_trees(), before - 1, "ein baum weniger")
	ok(not map.tree_visible(7) and map.tree_visible(8), "der richtige")
	map.set_tree_visible(7, true)
	eq(map.standing_trees(), before, "wieder da")
	map.free()


func test_a_felled_tree_grows_back_as_a_sapling_that_gets_bigger() -> void:
	var map := _map()
	map.set_tree_growth(7, 0.0)
	near(map.tree_scale(7), 0.0, 0.0001, "gerade gefällt: nur der stumpf")
	ok(not map.tree_visible(7), "stumpf")
	var last := 0.0
	for growth: float in [0.2, 0.4, 0.6, 0.8, 0.95]:
		map.set_tree_growth(7, growth)
		ok(map.tree_scale(7) > last, "wächst bei %.2f nicht: %.3f" % [growth, map.tree_scale(7)])
		ok(not map.tree_visible(7), "noch kein ausgewachsener baum")
		last = map.tree_scale(7)
	map.set_tree_growth(7, 0.2)
	ok(map.tree_scale(7) < 0.35, "setzling ist klein: %.3f" % map.tree_scale(7))
	ok(map.stump_visible(7), "stumpf steht noch neben dem setzling")
	map.set_tree_growth(7, 0.95)
	ok(not map.stump_visible(7), "stumpf ist überwachsen")
	ok(map.tree_collision(7) == 0, "setzling ist kein hindernis")
	map.set_tree_growth(7, 1.0)
	near(map.tree_scale(7), 1.0, 0.0001, "voll")
	ok(map.tree_visible(7) and map.tree_collision(7) != 0, "wieder ein baum")
	map.free()


func test_no_grass_grows_through_a_floor() -> void:
	var map := _map()
	var spot: Vector2 = map.a_grass_spot()
	ok(map.grass_at(spot, 0.5) > 0, "hier wächst nichts")
	map.clear_plants(1, spot, Vector2(5.6, 4.6), 0.4)
	eq(map.grass_at(spot, 0.5), 0, "gras im haus")
	map.restore_plants(1)
	ok(map.grass_at(spot, 0.5) > 0, "nach abriss wächst es wieder")
	map.free()


func test_the_vegetation_stays_affordable() -> void:
	var map := _map()
	var triangles: int = map.plant_triangles()
	print("   pflanzen: %d dreiecke insgesamt" % triangles)
	ok(triangles < 4000000, "zu viele dreiecke: %d" % triangles)
	map.free()
