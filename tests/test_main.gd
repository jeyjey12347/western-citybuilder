extends "res://tests/test_case.gd"

const MainScene = preload("res://main.tscn")
const PerfOverlay = preload("res://ui/perf_overlay.gd")
const Settings = preload("res://core/settings.gd")
const PATH := "user://settings_main_test.cfg"


func _setup() -> Node:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var main: Node = MainScene.instantiate()
	main.settings_path = PATH
	tree.root.add_child(main)
	await _frames(30)
	return main


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame
	await tree.process_frame


func _done(main: Node) -> void:
	Input.action_release("move_forward")
	tree.paused = false
	Engine.max_fps = 0
	main.free()


func _press(main: Node, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = true
	main.menu._input(event)


func test_game_starts_and_the_clock_runs() -> void:
	var main := await _setup()
	eq(main.errors.size(), 0, "ladefehler")
	ok(main.player.is_on_floor(), "figur steht nicht")
	var before: float = main.clock.total_minutes
	await _frames(60)
	ok(main.clock.total_minutes > before + 0.5, "uhr steht")
	_done(main)


func test_pause_stops_clock_and_player_and_resume_continues() -> void:
	var main := await _setup()
	_press(main, KEY_ESCAPE)
	ok(tree.paused and main.menu.is_open, "nicht pausiert")
	var time: float = main.clock.total_minutes
	var place: Vector3 = main.player.position
	Input.action_press("move_forward")
	await _frames(40)
	eq(main.clock.total_minutes, time, "uhr lief in der pause")
	eq(main.player.position, place, "figur lief in der pause")
	_press(main, KEY_ESCAPE)
	ok(not tree.paused and not main.menu.is_open, "nicht fortgesetzt")
	await _frames(40)
	ok(main.clock.total_minutes > time, "uhr steht nach der pause")
	_done(main)


func test_escape_goes_back_one_page_first() -> void:
	var main := await _setup()
	_press(main, KEY_ESCAPE)
	main.menu.show_page("settings")
	_press(main, KEY_ESCAPE)
	ok(main.menu.is_open and main.menu.page == "main", "nicht zurück zur hauptseite")
	_done(main)


func test_changing_settings_in_the_menu_applies_and_saves() -> void:
	var main := await _setup()
	_press(main, KEY_ESCAPE)
	main.menu.show_page("settings")
	var fps: OptionButton = main.menu.controls.fps_limit
	var index := Settings.FPS_LIMITS.find(75)
	fps.select(index)
	fps.item_selected.emit(index)
	(main.menu.controls.day_length as HSlider).value = 48
	eq(Engine.max_fps, 75, "fps-grenze")
	eq(main.clock.real_minutes_per_day, 48.0, "tageslänge")
	var stored := Settings.new()
	stored.load_from(PATH)
	eq([stored.fps_limit, stored.day_length], [75, 48], "gespeichert")
	_done(main)


func test_rebinding_a_key_in_the_menu() -> void:
	var main := await _setup()
	_press(main, KEY_ESCAPE)
	main.menu.show_page("keys")
	main.menu.start_capture("jump")
	_press(main, KEY_F)
	eq(main.settings.bindings.get_code("jump"), "key:%d" % KEY_F, "belegung")
	ok(InputMap.action_get_events("jump")[0].physical_keycode == KEY_F, "nicht angewendet")
	main.menu.start_capture("jump")
	_press(main, KEY_ESCAPE)
	eq(main.settings.bindings.get_code("jump"), "key:%d" % KEY_F, "abbruch ändert nichts")
	ok(main.menu.is_open and main.menu.page == "keys", "esc beim warten schliesst das menü")
	main.menu.reset_defaults()
	eq(main.settings.bindings.get_code("jump"), "key:%d" % KEY_SPACE, "standard")
	_done(main)


func test_settings_survive_a_restart() -> void:
	var main := await _setup()
	main.settings.fps_limit = 60
	main.settings.save_to(PATH)
	_done(main)
	var again: Node = MainScene.instantiate()
	again.settings_path = PATH
	tree.root.add_child(again)
	await _frames(2)
	eq(again.settings.fps_limit, 60, "nach neustart")
	eq(Engine.max_fps, 60, "angewendet")
	_done(again)


func test_worst_frames_are_averaged() -> void:
	var times := PackedFloat32Array()
	for i in 198:
		times.append(8.0)
	times.append(20.0)
	times.append(30.0)
	near(PerfOverlay.worst_ms(times), 25.0, 0.001, "schlechteste 1 %")
	near(PerfOverlay.worst_ms(PackedFloat32Array()), 0.0, 0.001, "leer")


func test_menu_buttons_stay_on_screen_at_every_ui_size() -> void:
	var main := await _setup()
	for scale: float in [0.75, 1.0, 1.5]:
		main.settings.ui_scale = scale
		main._apply_settings()
		# ohne fenster ist das bild 64×64, deshalb eine echte grösse setzen
		main.get_window().size = Vector2i(1280, 720)
		_press(main, KEY_ESCAPE)
		for page: String in ["settings", "keys"]:
			main.menu.show_page(page)
			await _frames(3)
			var screen: Rect2 = main.menu.get_viewport().get_visible_rect()
			var back: Button = main.menu.back_buttons[page]
			ok(screen.encloses(back.get_global_rect()), "%s bei %d %%: zurück liegt bei %s, bild %s" % [page, scale * 100, str(back.get_global_rect()), str(screen.size)])
		main.menu.close()
	main.get_window().content_scale_factor = 1.0
	_done(main)


func test_defaults_button_only_resets_its_own_page() -> void:
	var main := await _setup()
	_press(main, KEY_ESCAPE)
	main.settings.fps_limit = 60
	main.settings.bindings.rebind("jump", "key:%d" % KEY_F)
	main.menu.show_page("keys")
	main.menu.reset_defaults()
	eq([main.settings.fps_limit, main.settings.bindings.get_code("jump")], [60, "key:%d" % KEY_SPACE], "tastenseite")
	main.settings.bindings.rebind("jump", "key:%d" % KEY_F)
	main.menu.show_page("settings")
	main.menu.reset_defaults()
	eq([main.settings.fps_limit, main.settings.bindings.get_code("jump")], [120, "key:%d" % KEY_F], "einstellungsseite")
	_done(main)
