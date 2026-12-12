extends SceneTree
## bildschirmfotos für die kontrolle. aufruf:
## godot --path . -s res://tools/screenshot.gd -- <zielordner>

const PATH := "user://settings_screenshot.cfg"

var _main: Node
var _target := "user://"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_target = args[0]
	var config := ConfigFile.new()
	config.set_value("grafik", "fullscreen", false)
	config.set_value("grafik", "resolution", Vector2i(1280, 720))
	config.save(PATH)
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	_main.settings_path = PATH
	root.add_child(_main)

	await _shot("01_morgen")
	_at(13.0)
	await _shot("02_mittag")
	_main.player.yaw = -2.6
	_main.player.pitch = -0.1
	await _shot("03_wagen")
	_main.player.yaw = -PI / 2.0
	var creek: float = _main.map.terrain.creek_x(10.0)
	_main.player.position = Vector3(creek - 7.0, _main.map.terrain.height_at(creek - 7.0, 10.0) + 0.1, 10.0)
	_main.player.reset_physics_interpolation()
	_main.player.pitch = -0.3
	await _shot("03b_bach", 20)
	_main.player.position = _main.map.spawn_point()
	_main.player.reset_physics_interpolation()
	_main.player.yaw = -PI / 2.0
	_main.player.pitch = 0.0
	_at(19.0 - 0.2)
	await _shot("04_abend")
	_at(23.0)
	await _shot("05_nacht")
	_main.player.yaw = atan2(-_main.sky.moon_direction.x, -_main.sky.moon_direction.z)
	_main.player.pitch = asin(_main.sky.moon_direction.y) - 0.15
	await _shot("05b_mond")
	_main.player.yaw = -PI / 2.0
	_main.player.pitch = 0.0
	_at(13.0)
	_main.perf.visible = true
	_main.player.stamina.value = 40.0
	await _shot("06_anzeigen", 40)
	_main.perf.visible = false
	_main.menu.open()
	await _shot("07_pause")
	_main.menu.show_page("settings")
	await _shot("08_einstellungen")
	_main.menu.show_page("keys")
	await _shot("09_tasten")
	_main.settings.ui_scale = 1.5
	_main._apply_settings()
	_main.menu.show_page("settings")
	await _shot("10_einstellungen_150")
	quit()


func _at(hour: float) -> void:
	_main.clock.total_minutes = hour * 60.0


func _shot(name: String, frames: int = 6) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_target.path_join(name + ".png"))
