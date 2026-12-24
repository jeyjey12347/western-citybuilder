extends SceneTree
## bilder vom leben draußen im tal: gefällte bäume, hütte, wagen, wild. aufruf:
## godot --path . -s res://tools/screenshot_draussen.gd -- <zielordner>

var main: Node
var out := "/tmp/shots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _go(at: Vector2, target: Vector2, pitch: float = 0.0) -> void:
	main.travel_to(at)
	var way := target - at
	main.player.yaw = atan2(-way.x, -way.y)
	main.player.pitch = pitch
	root.disable_3d = true
	await process_frame
	while not main.valley.settled():
		await process_frame
	root.disable_3d = false


func _shot(name: String) -> void:
	for i in 8:
		await process_frame
	root.get_texture().get_image().save_png(out + "/" + name + ".png")


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 20:
		await process_frame
	main.settings.tutorial = false
	main.clock.total_minutes = 10.0 * 60.0
	var state: RefCounted = main.state
	var camp := Vector2(5200, 100)
	await _go(camp, camp + Vector2(-20, -8), -0.12)
	for tree_data: Dictionary in main.valley.near.trees_near(camp + Vector2(-14, -5), 13.0):
		state.fell_wild(tree_data.key, tree_data.at, 10000.0)
	for i in 80:
		var at := camp + Vector2(-14, -5) + Vector2.from_angle(i * 2.4) * (i * 0.15)
		if state.placement_problem("blockhuette", at.x, at.y, 0.4) == "":
			state.finish_site(state.start_site("blockhuette", at.x, at.y, 0.4))
			print("hütte bei ", at)
			break
	while not main.valley.settled():
		await process_frame
	await _shot("draussen_0_rodung")
	var meadow := Vector2(2500, -600)
	await _go(meadow, meadow + Vector2(0, -10))
	state.wagon_position = meadow + Vector2(-5, -8)
	main._place_wagon()
	state.wildlife.follow(meadow)
	print("herden: ", state.wildlife.herds.values().map(func(h: Dictionary) -> String: return "%s %d m" % [h.species, Vector2(h.x, h.z).distance_to(meadow)]))
	state.wildlife.add_herd("wapiti", meadow + Vector2(6, -38), 6)
	await _shot("draussen_1_praerie")
	quit()
