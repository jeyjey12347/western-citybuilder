extends SceneTree
## ein gefällter baum in verschiedenen wachstumsstufen: stumpf, setzling, halb, fast, fertig.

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


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(20)
	main.clock.total_minutes = 11.0 * 60.0
	var best := -1
	var best_gap := 1.0e9
	var start: Vector3 = main.player.position
	for i in main.map.tree_positions.size():
		var gap := Vector2(start.x, start.z).distance_to(Vector2(main.state.trees[i].x, main.state.trees[i].y))
		if gap > 12.0 and gap < best_gap:
			best = i
			best_gap = gap
	var at: Vector3 = main.map.tree_positions[best]
	var from := Vector3(at.x + 7.0, at.y, at.z + 7.0)
	main.player.position = Vector3(from.x, main.map.terrain.height_at(from.x, from.z) + 1.0, from.z)
	main.player.yaw = atan2(-(at.x - from.x), -(at.z - from.z))
	main.player.pitch = 0.05
	for stage: Array in [["0_stumpf", 0.0], ["1_setzling", 0.25], ["2_halb", 0.5], ["3_fast", 0.8], ["4_fertig", 1.0]]:
		main.map.set_tree_growth(best, stage[1])
		await _frames(12)
		root.get_texture().get_image().save_png("%s/baum_%s.png" % [out, stage[0]])
	quit()
