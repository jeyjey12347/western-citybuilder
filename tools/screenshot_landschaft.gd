extends SceneTree
## bildschirmfotos der landschaft. aufruf: godot --path . -s res://tools/screenshot_landschaft.gd -- <zielordner>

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
	await _look("start", _main.player.position, -PI / 2.0, -0.08)
	await _look("tal", Vector3(-5.0, 0.0, 30.0), 0.35, -0.02)
	await _look("bach", Vector3(-8.0, 0.0, 10.0), -1.25, -0.2)
	await _look("wald", Vector3(-75.0, 0.0, -20.0), 1.4, 0.05)
	_main.clock.total_minutes = 19.2 * 60.0
	await _look("abend", Vector3(-5.0, 0.0, 30.0), 1.6, 0.05)
	_main.clock.total_minutes = 10.0 * 60.0
	_main.top_view.open(_main.player.position, 0.0)
	await _shot("oben", 20)
	quit()


func _look(name: String, at: Vector3, yaw: float, pitch: float) -> void:
	_main.player.position = Vector3(at.x, _main.map.terrain.height_at(at.x, at.z) + 0.1, at.z)
	_main.player.velocity = Vector3.ZERO
	_main.player.reset_physics_interpolation()
	_main.player.yaw = yaw
	_main.player.pitch = pitch
	await _shot(name, 20)


func _shot(name: String, frames: int = 8) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_target.path_join(name + ".png"))
	print(name, " dreiecke ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " aufrufe ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
