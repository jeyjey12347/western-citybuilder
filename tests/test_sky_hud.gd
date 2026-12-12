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
	eq(Hud.clock_text(clock), "frühling, tag 1 · 1865 · 08:05", "uhrzeile")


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
