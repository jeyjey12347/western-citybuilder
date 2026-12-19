extends "res://tests/test_case.gd"

const Settings = preload("res://core/settings.gd")
const Display = preload("res://core/display.gd")
const PATH := "user://settings_test.cfg"


func _write(text: String) -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_defaults() -> void:
	var s := Settings.new()
	eq([s.resolution, s.fps_limit, s.fullscreen, s.vsync, s.day_length], [Vector2i(1920, 1080), 120, true, false, 24], "standard")


func test_resolutions_and_fps_limits_offered() -> void:
	eq(Settings.RESOLUTIONS, [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)], "auflösungen")
	eq(Settings.FPS_LIMITS, [60, 75, 100, 120, 0], "fps")


func test_saved_values_come_back() -> void:
	var s := Settings.new()
	s.resolution = Vector2i(2560, 1440)
	s.fps_limit = 0
	s.fullscreen = false
	s.ui_scale = 1.25
	s.invert_y = true
	s.bindings.rebind("jog", "key:%d" % KEY_F)
	eq(s.save_to(PATH), OK, "speichern")
	var t := Settings.new()
	t.load_from(PATH)
	eq([t.resolution, t.fps_limit, t.fullscreen, t.ui_scale, t.invert_y], [Vector2i(2560, 1440), 0, false, 1.25, true], "werte")
	eq(t.bindings.get_code("jog"), "key:%d" % KEY_F, "taste")


func test_the_tutorial_is_on_by_default_and_can_be_switched_off() -> void:
	var s := Settings.new()
	ok(s.tutorial, "neu: an")
	s.tutorial = false
	eq(s.save_to(PATH), OK, "speichern")
	var t := Settings.new()
	t.load_from(PATH)
	ok(not t.tutorial, "aus bleibt aus")
	t.reset_values()
	ok(t.tutorial, "standardwerte schalten es wieder ein")


func test_missing_file_keeps_defaults() -> void:
	var s := Settings.new()
	s.load_from("user://fehlt_ganz.cfg")
	eq(s.fps_limit, 120, "standard")


func test_broken_file_keeps_defaults() -> void:
	_write("[grafik\nfps_limit=???")
	var s := Settings.new()
	Engine.print_error_messages = false
	s.load_from(PATH)
	Engine.print_error_messages = true
	eq(s.fps_limit, 120, "standard")


func test_invalid_values_are_ignored() -> void:
	_write('[grafik]\nresolution=Vector2i(5, 5)\nfps_limit=33\nrender_scale=9.0\nui_scale="riesig"\nfullscreen=3\n[spiel]\nday_length=1000\n')
	var s := Settings.new()
	s.load_from(PATH)
	eq([s.resolution, s.fps_limit, s.render_scale, s.ui_scale, s.fullscreen], [Vector2i(1920, 1080), 120, 1.0, 1.0, true], "grafik")
	eq(s.day_length, 60, "tageslänge auf höchstwert begrenzt")


func test_fullscreen_uses_screen_and_scales_3d() -> void:
	var r := Display.compute(Vector2i(1280, 720), true, Vector2i(2560, 1440), 1.0)
	eq(r.window, Vector2i(2560, 1440), "fenster")
	near(r.scale_3d, 0.5, 0.001, "3d")


func test_window_that_fits_keeps_its_size() -> void:
	var r := Display.compute(Vector2i(1920, 1080), false, Vector2i(2560, 1440), 0.75)
	eq(r.window, Vector2i(1920, 1080), "fenster")
	near(r.scale_3d, 0.75, 0.001, "3d")


func test_resolution_larger_than_screen_renders_internally() -> void:
	var r := Display.compute(Vector2i(3840, 2160), false, Vector2i(1920, 1080), 1.0)
	eq(r.window, Vector2i(1920, 1080), "fenster")
	near(r.scale_3d, 2.0, 0.001, "3d")


func test_scale_stays_within_limits() -> void:
	near(Display.compute(Vector2i(3840, 2160), true, Vector2i(1280, 720), 1.0).scale_3d, 2.0, 0.001, "oben")
	near(Display.compute(Vector2i(1280, 720), true, Vector2i(7680, 4320), 0.5).scale_3d, 0.25, 0.001, "unten")


func test_unknown_screen_size_does_not_divide_by_zero() -> void:
	var r := Display.compute(Vector2i(1920, 1080), true, Vector2i.ZERO, 1.0)
	eq(r.window, Vector2i(1920, 1080), "fenster")
	near(r.scale_3d, 1.0, 0.001, "3d")


func test_first_run_takes_the_screen_resolution_up_to_1440p() -> void:
	eq(Settings.first_run_resolution(Vector2i(2560, 1440)), Vector2i(2560, 1440), "1440p")
	eq(Settings.first_run_resolution(Vector2i(1366, 768)), Vector2i(1280, 720), "kleiner laptop")
	eq(Settings.first_run_resolution(Vector2i(3440, 1440)), Vector2i(2560, 1440), "breitbild")
	eq(Settings.first_run_resolution(Vector2i(3840, 2160)), Vector2i(2560, 1440), "4k")
	eq(Settings.first_run_resolution(Vector2i.ZERO), Vector2i(1920, 1080), "unbekannt")
