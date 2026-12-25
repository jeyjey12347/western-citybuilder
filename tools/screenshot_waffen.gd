extends SceneTree
## bilder der waffen in der hand, beim zielen und nach dem schuss. aufruf:
## godot --path . -s res://tools/screenshot_waffen.gd -- <zielordner>

var main: Node
var out := "/tmp/waffen"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _shot(name: String, frames: int = 10) -> void:
	await _frames(frames)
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
	main.player.yaw = 0.0
	main.player.pitch = 0.0
	main.run_test_aid("range")
	var site: RefCounted = state.sites.values().back()
	await _frames(5)
	var way: Vector3 = main.shot_view.target_center(site) - (main.player.position + Vector3(0.0, main.player.eye_height, 0.0))
	var pitch := asin(way.normalized().y)
	var nr := 70
	for weapon: String in ["revolver", "patronenrevolver", "repetiergewehr", "gewehr"]:
		state.loadout.select_item(weapon)
		main.player.pitch = pitch
		await _shot("%d_%s" % [nr, weapon], 12)
		Input.action_press("aim")
		await _shot("%d_%s_zielen" % [nr + 1, weapon], 45)
		if weapon != "gewehr":
			for i in 4:
				main.interaction._gap = 0.0
				main.player.pitch = pitch
				main.interaction.shoot()
				await _frames(2)
			await _shot("%d_%s_schuss" % [nr + 2, weapon], 3)
		Input.action_release("aim")
		await _frames(30)
		nr += 3
	quit()
