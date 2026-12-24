extends "res://tests/test_case.gd"

const SkyScene = preload("res://world/sky.gd")
const Hud = preload("res://ui/hud.gd")
const GameClock = preload("res://sim/game_clock.gd")
const Texts = preload("res://core/texts.gd")


func test_sky_is_brighter_at_noon_than_at_midnight() -> void:
	var sky := SkyScene.new()
	tree.root.add_child(sky)
	var summer: Dictionary = GameClock.load_default().data.seasons[1]
	sky.update(13.0, summer)
	var noon_sun := sky.sun.light_energy
	var noon_ambient := sky.environment.ambient_light_energy
	ok(sky.sun.global_transform.basis.z.y > 0.8, "sonne steht mittags nicht hoch")
	sky.update(1.0, summer)
	ok(sky.sun.light_energy < noon_sun * 0.3, "nachts zu hell")
	ok(sky.environment.ambient_light_energy < noon_ambient, "umgebungslicht nachts zu hell")
	ok(sky.environment.ambient_light_energy > 0.05, "nachts ganz schwarz")
	sky.free()


func test_morning_sun_is_in_the_east_evening_sun_in_the_west() -> void:
	var sky := SkyScene.new()
	tree.root.add_child(sky)
	var summer: Dictionary = GameClock.load_default().data.seasons[1]
	sky.update(7.0, summer)
	ok(sky.sun.global_transform.basis.z.x > 0.5, "morgens nicht im osten")
	sky.update(19.0, summer)
	ok(sky.sun.global_transform.basis.z.x < -0.5, "abends nicht im westen")
	sky.free()


func test_clock_line() -> void:
	Texts.install("res://data/texte_de.json", "de")
	var clock := GameClock.new(GameClock.load_default().data)
	clock.advance(65.0)
	eq(Hud.clock_text(clock), "Frühling, Tag 1 · 1865 · 08:05", "uhrzeile")


func test_stamina_bar_only_when_not_full() -> void:
	Texts.install("res://data/texte_de.json", "de")
	var hud := Hud.new()
	tree.root.add_child(hud)
	hud.show_stamina(100.0, 100.0, false)
	ok(not hud.stamina_bar.visible, "bei voll sichtbar")
	hud.show_stamina(60.0, 100.0, false)
	ok(hud.stamina_bar.visible, "bei 60 unsichtbar")
	near(hud.stamina_bar.value, 60.0, 0.01, "wert")
	hud.free()


func _moon_at(hour: float, season_index: int = 1) -> Array:
	var sky := SkyScene.new()
	tree.root.add_child(sky)
	sky.update(hour, GameClock.load_default().data.seasons[season_index])
	return [sky, sky.moon_direction]


func test_moon_is_hidden_at_noon() -> void:
	var m := _moon_at(13.0)
	ok(not m[0].moon_disk.visible, "mond mittags sichtbar")
	m[0].free()


func test_moon_rises_east_stands_south_sets_west() -> void:
	# sommer: nacht von 21 bis 5 uhr
	var evening := _moon_at(21.7)
	ok(evening[0].moon_disk.visible, "abends kein mond")
	ok(evening[1].x > 0.8 and evening[1].y > 0.0, "nicht im osten: %s" % str(evening[1]))
	evening[0].free()
	var midnight := _moon_at(1.0)
	ok(midnight[1].z > 0.7 and midnight[1].y > 0.45, "nicht hoch im süden: %s" % str(midnight[1]))
	midnight[0].free()
	var dawn := _moon_at(4.2)
	ok(dawn[1].x < -0.8, "nicht im westen: %s" % str(dawn[1]))
	dawn[0].free()


func test_moonlight_comes_from_the_visible_moon() -> void:
	var m := _moon_at(1.0)
	var light: DirectionalLight3D = m[0].moon
	ok(light.global_transform.basis.z.dot(m[1]) > 0.98, "licht und scheibe passen nicht")
	m[0].free()


func test_moon_stays_at_its_distance_from_the_camera() -> void:
	var camera := Camera3D.new()
	tree.root.add_child(camera)
	camera.global_position = Vector3(40.0, 5.0, -30.0)
	camera.make_current()
	var m := _moon_at(1.0)
	await tree.process_frame
	await tree.process_frame
	var offset: Vector3 = m[0].moon_disk.global_position - camera.global_position
	near(offset.length(), 11000.0, 1.0, "abstand")
	ok(offset.normalized().dot(m[1]) > 0.999, "richtung")
	m[0].free()
	camera.free()
