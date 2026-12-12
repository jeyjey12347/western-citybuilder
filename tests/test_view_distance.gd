extends "res://tests/test_case.gd"

const Settings = preload("res://core/settings.gd")
const TestMap = preload("res://world/test_map.gd")
const MainScene = preload("res://main.tscn")


func test_the_setting_is_saved_and_clamped() -> void:
	var path := "user://settings_view_test.cfg"
	var settings := Settings.new()
	eq(settings.view_distance, 1.5, "standard")
	settings.view_distance = 3.0
	settings.save_to(path)
	var again := Settings.new()
	again.load_from(path)
	eq(again.view_distance, 3.0, "gespeichert")
	settings.view_distance = 99.0
	settings.save_to(path)
	again.load_from(path)
	eq(again.view_distance, 4.0, "begrenzt")
	DirAccess.remove_absolute(path)


func test_plants_reach_further_and_never_pop() -> void:
	var map: Node3D = TestMap.new()
	tree.root.add_child(map)
	map.build()
	map.set_view_distance(1.0)
	var normal: float = map.plants.shortest_reach()
	map.set_view_distance(3.0)
	near(map.plants.shortest_reach(), normal * 3.0, 0.1, "dreimal so weit")
	for factor: float in [0.5, 1.5, 4.0]:
		map.set_view_distance(factor)
		# eine kachel darf erst verschwinden, wenn alle pflanzen darin auf null geschrumpft sind
		ok(map.plants.smallest_margin() >= 18.0, "kachel springt bei %.1f: %.1f m" % [factor, map.plants.smallest_margin()])
	map.free()


func test_the_game_applies_the_distance_everywhere() -> void:
	var path := "user://settings_view_main.cfg"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var main: Node = MainScene.instantiate()
	main.settings_path = path
	tree.root.add_child(main)
	await tree.process_frame
	var reach: float = main.map.plants.shortest_reach()
	var shadows: float = main.sky.sun.directional_shadow_max_distance
	var figures: float = main.crowd.range_factor
	main.menu.open()
	main.menu.show_page("settings")
	main.menu.controls.view_distance.value = 3.0
	await tree.process_frame
	ok(main.map.plants.shortest_reach() > reach, "pflanzen")
	ok(main.sky.sun.directional_shadow_max_distance > shadows, "schatten")
	ok(main.crowd.range_factor > figures, "figuren")
	main.menu.close()
	tree.paused = false
	Engine.max_fps = 0
	main.free()
	DirAccess.remove_absolute(path)
