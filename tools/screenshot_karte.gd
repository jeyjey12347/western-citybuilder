extends SceneTree
## bilder der karte: am anfang, nach reisen, gezoomt, ganz erkundet. aufruf:
## godot --path . -s res://tools/screenshot_karte.gd -- <zielordner>

const Terrain = preload("res://world/terrain.gd")

var main: Node
var out := "/tmp/shots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png(out + "/" + name + ".png")


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	main.weather_seed = 1865
	root.add_child(main)
	for i in 10:
		await process_frame
	root.disable_3d = true
	main.settings.tutorial = false
	var state: RefCounted = main.state
	main.panels.open_map()
	await _shot("karte_0_anfang")
	main.panels.close()
	for i in 200:
		state.survey.walk(Vector2(0, 0).lerp(Vector2(5200, 100), i / 200.0))
		state.survey.walk(Vector2(0, 0).lerp(Vector2(-3300, 1900), i / 200.0))
		state.survey.walk(Vector2(-3300, 1900).lerp(Terrain.canyon_point(0.4), i / 200.0))
		state.survey.walk(Vector2(Terrain.creek_x(i * 20.0), i * 20.0))
	for id: String in ["canyon", "forest", "meadows"]:
		state.known_places[id] = 1
	state.finish_site(state.start_site("blockhuette", 2500.0, -300.0, 0.3))
	state.inventory.add("verpflegung", 6)
	state.horse.position = Vector2(-20.0, 10.0)
	main.panels.open_map()
	main.panels.map_view.choose("canyon")
	await _shot("karte_1_unterwegs")
	main.population.fill_village(20)
	var spots := [Vector2(-30, 20), Vector2(-20, 32), Vector2(-42, 30), Vector2(-28, 44), Vector2(-52, 16)]
	for i in spots.size():
		state.finish_site(state.start_site(["blockhuette", "blockhuette", "laden", "saegemuehle", "vorratsschuppen"][i], spots[i].x, spots[i].y, i * 0.2))
	state.finish_site(state.start_site("feld", -60.0, -20.0, 0.0))
	main.panels.map_view.look_at_world(Vector2(-10, 10), 12.0)
	await _shot("karte_2_siedlung")
	state.survey.seen.fill(1)
	state.survey.version += 1
	for place: Dictionary in state.landmarks:
		state.known_places[place.id] = 1
	main.panels.map_view.look_at_world(Vector2.ZERO, 1.0)
	main.panels._refresh()
	await _shot("karte_3_ganz")
	quit()
