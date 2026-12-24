extends SceneTree
## bilder von jedem wetter. aufruf:
## godot --path . -s res://tools/screenshot_wetter.gd -- <zielordner> [nur diese bilder ...]

const Terrain = preload("res://world/terrain.gd")

var main: Node
var out := "/tmp/shots"
var only: Array = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
		only = args.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _shot(name: String, at: Vector2, target: Vector2, kind: String, degrees: float, hour: float, day: int, ground: Dictionary = {}, pitch: float = 0.0, flash: float = 0.0) -> void:
	if not only.is_empty() and not name in only:
		return
	main.clock.total_minutes = day * 1440.0 + hour * 60.0
	main._last_minutes = main.clock.total_minutes
	main.state.day = day
	main.population.skip_to(main.clock.total_minutes)
	main._jump_weather()
	main.state.weather.force(kind, degrees)
	for key: String in ["snow", "wet", "ice", "flow"]:
		main.state.weather.set(key, ground.get(key, 0.0))
	main._jump_weather()
	main.travel_to(at)
	var way := target - at
	main.player.yaw = atan2(-way.x, -way.y)
	main.player.pitch = pitch
	root.disable_3d = true
	await process_frame
	while not main.valley.settled():
		await process_frame
	root.disable_3d = false
	for i in 5:
		await process_frame
	main.weather_view.now.flash = flash
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out + "/" + name + ".png")
	print(name, " ", main.hud.clock_line())


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	main.weather_seed = 1865
	root.add_child(main)
	for i in 20:
		await process_frame
	main.settings.tutorial = false
	var start := Vector2(-6, 10)
	var creek := Vector2(100, 10)
	await _shot("wetter_0_klar", start, creek, "klar", 14.0, 11.0, 6, {}, 0.12)
	await _shot("wetter_1_bewoelkt", start, creek, "bewoelkt", 10.0, 11.0, 6, {}, 0.12)
	await _shot("wetter_2_regen", start, creek, "regen", 8.0, 12.0, 6, {"wet": 1.0})
	await _shot("wetter_3_gewitter", Vector2(2500, -600), Vector2(6500, 0), "gewitter", 22.0, 17.0, 20, {"wet": 0.6}, 0.05, 0.8)
	await _shot("wetter_4_nebel", start, creek, "nebel", 2.0, 8.5, 35, {"wet": 0.3})
	await _shot("wetter_5_erster_schnee", start, creek, "schneefall", -2.0, 12.0, 42, {"snow": 4.0})
	await _shot("wetter_6_schneefall", start, creek, "schneefall", -5.0, 11.0, 50, {"snow": 18.0, "ice": 0.6})
	await _shot("wetter_7_schneesturm", start, creek, "schneesturm", -18.0, 13.0, 52, {"snow": 45.0, "ice": 1.0})
	await _shot("wetter_8_winter_klar", Vector2(2500, -600), Vector2(6500, 0), "klar", -14.0, 11.0, 53, {"snow": 25.0, "ice": 1.0})
	await _shot("wetter_9_winter_wald", Vector2(5200, 100), Vector2(0, 0), "klar", -14.0, 12.0, 53, {"snow": 25.0, "ice": 1.0})
	await _shot("wetter_10_eis", Vector2(Terrain.creek_x(-40.0) + 5.0, -40), Vector2(Terrain.creek_x(-48.0), -48), "klar", -14.0, 11.0, 53, {"snow": 14.0, "ice": 1.0}, -0.35)
	await _shot("wetter_11_nacht", start, creek, "schneefall", -8.0, 21.0, 50, {"snow": 18.0, "ice": 0.6})
	await _shot("wetter_13_hochwasser", start, creek, "regen", 9.0, 12.0, 12, {"wet": 1.0, "flow": 2.1})
	await _shot("wetter_14_hochwasser_nah", Vector2(Terrain.creek_x(-40.0) + 9.0, -40), Vector2(Terrain.creek_x(-52.0), -52), "bewoelkt", 9.0, 12.0, 12, {"wet": 1.0, "flow": 2.1}, -0.2)
	var state: RefCounted = main.state
	if only.is_empty() or "fenster" in only:
		var field: int = state.start_site("feld", Terrain.creek_x(30.0) + 25.0, 30.0, 0.0)
		state.sites[field].field = {"crop": "getreide", "stage": "gesaet", "care": true, "water": 0.2, "dry": 2}
		for i in 3:
			main.population.add_resident(Vector2(0, i))
		main.panels.open_field(field)
		for i in 4:
			await process_frame
		root.get_texture().get_image().save_png(out + "/wetter_15_feld.png")
		main.state.weather.yesterday.mean = -6.0
		state.finish_site(state.start_site("blockhuette", -20.0, 24.0, 0.0))
		main.population.assign_homes()
		main.panels.open_overview()
		for i in 4:
			await process_frame
		root.get_texture().get_image().save_png(out + "/wetter_16_uebersicht.png")
		main.panels.close()
	var id: int = state.start_site("blockhuette", -6.0, 10.0, 0.0)
	state.finish_site(id)
	await _shot("wetter_12_unterm_dach", start, creek, "regen", 8.0, 12.0, 6, {"wet": 1.0})
	quit()
