extends SceneTree
## bildschirmfotos von den bewohnern. aufruf: godot --path . -s res://tools/screenshot_dorf.gd -- <zielordner>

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
	_main.clock.total_minutes = 10.0 * 60.0
	var p: Vector3 = _main.player.position
	_main.run_test_aid("residents")
	for i in 5:
		var r: RefCounted = _main.population.add_resident(Vector2(p.x - 2.5 + i * 1.2, p.z - 3.5 - (i % 2)))
		r.clock = _main.population.total_minutes + 100000.0
	_main.player.yaw = 0.0
	_main.player.pitch = -0.08
	await _shot("30_bewohner")
	var target: Dictionary = _main.interaction.target
	var id: int = target.id if target.get("kind") == "person" else _main.population.residents.keys().back()
	_main.population.residents[id].request = {"good": "brett", "amount": 3}
	_main.panels.open_talk(id)
	await _shot("31_gespraech")
	_main.panels.close()
	_main.run_test_aid("load")
	_main.top_view.open(p, 0.0)
	await _shot("32_lasttest_von_oben", 30)
	_main.top_view.close()
	await _shot("33_lasttest", 30)
	_main.menu.open()
	_main.menu.show_page("testaid")
	await _shot("34_testhilfe")
	quit()


func _shot(name: String, frames: int = 8) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_target.path_join(name + ".png"))
