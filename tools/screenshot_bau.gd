extends SceneTree
## bildschirmfotos vom bauen. aufruf: godot --path . -s res://tools/screenshot_bau.gd -- <zielordner>

var _main: Node
var _target := "user://"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_target = args[0]
	var path := "user://settings_screenshot.cfg"
	var config := ConfigFile.new()
	config.set_value("grafik", "fullscreen", false)
	config.set_value("grafik", "resolution", Vector2i(1280, 720))
	config.save(path)
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	_main.settings_path = path
	root.add_child(_main)
	for i in 10:
		await process_frame
	var state: RefCounted = _main.state
	var p: Vector3 = _main.player.position
	var site: int = state.start_site("blockhuette", p.x - 9.0, p.z - 2.0, -PI / 2.0)
	for part in 13:
		state.inventory.add("stamm", 1)
		state.build(site, part, 1000.0)
	state.inventory.add("stamm", 1)
	state.deliver(site)
	state.inventory.add("stamm", 1)
	state.drop("stamm", 1, p.x - 4.0, p.z + 1.5)
	state.drop("brett", 6, p.x - 4.0, p.z - 0.5)
	_main.player.yaw = PI / 2.0
	_main.player.pitch = -0.12
	await _shot("20_bau")
	for part in range(13, 24):
		state.inventory.remove("stamm", 1)
		state.inventory.add("stamm", 1)
		state.build(site, part, 1000.0)
	await _shot("21_huette")
	_main.player.position = Vector3(p.x - 9.0, _main.map.terrain.height_at(p.x - 9.0, p.z - 2.0) + 0.1, p.z - 2.0)
	_main.player.reset_physics_interpolation()
	_main.player.pitch = 0.0
	await _shot("22_innen", 20)
	_main.panels.open_build()
	await _shot("23_baumenue")
	_main.panels.close()
	_main.player.position = p
	_main.player.reset_physics_interpolation()
	_main.top_view.open(p, 0.0)
	_main.interaction.begin_placement("blockhuette")
	_main.top_view.focus = p + Vector3(6.0, 0.0, -6.0)
	await _shot("24_von_oben", 20)
	_main.top_view.close()
	for key: String in ["food", "water", "rest"]:
		state.needs.values[key] = 12.0
	await _shot("25_zustand")
	_main.panels.open_inventory()
	await _shot("26_inventar")
	quit()


func _shot(name: String, frames: int = 8) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_target.path_join(name + ".png"))
