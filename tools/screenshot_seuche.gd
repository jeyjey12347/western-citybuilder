extends SceneTree
## bilder von räude und rauschbrand auf der koppel und vom fenster. aufruf:
## godot --path . -s res://tools/screenshot_seuche.gd -- <zielordner>

var main: Node
var out := "/tmp/shots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _shot(name: String) -> void:
	await _frames(10)
	root.get_texture().get_image().save_png(out + "/" + name + ".png")


func _run() -> void:
	var path := "user://settings_screenshot.cfg"
	var config := ConfigFile.new()
	config.set_value("grafik", "fullscreen", false)
	config.set_value("grafik", "resolution", Vector2i(1280, 720))
	config.save(path)
	main = load("res://main.tscn").instantiate()
	main.settings_path = path
	root.add_child(main)
	await _frames(20)
	main.run_test_aid("skip_tutorial")
	var state: RefCounted = main.state
	state.weather.still = true
	state.weather.force("klar", 15.0)
	main.clock.total_minutes = 11.0 * 60.0
	var p: Vector3 = main.player.position
	var id: int = state.start_site("koppel", p.x, p.z - 34.0, 0.0)
	state.finish_site(id)
	var herd: Dictionary = state.sites[id].herd
	herd.schaf = 30
	herd.rind = 7
	main.player.yaw = 0.0
	main.player.pitch = -0.08
	main.run_test_aid("sick")
	await _frames(3)
	# alles nah vor die figur, damit man die stellen sieht
	var sheep: Array = main.livestock_view._herds[id].schaf
	for i in sheep.size():
		sheep[i].at = Vector2((i % 8 - 3.5) * 1.7, 28.0 - (i / 8) * 2.2)
		sheep[i].wait = 1000.0
		sheep[i].node.rotation.y = 0.4 * (i % 3)
	for i in main.livestock_view._dead[id].size():
		var node: Node3D = main.livestock_view._dead[id][i]
		var x: float = p.x - 5.0 + i * 3.0
		node.position = Vector3(x, main.map.terrain.height_at(x, p.z - 15.0) + 0.35, p.z - 15.0)
	await _shot("60_kranke_herde")
	main.panels.open_station(id)
	await _shot("61_fenster")
	quit()
