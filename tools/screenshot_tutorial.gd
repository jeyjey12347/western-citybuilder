extends SceneTree
## bilder vom tutorial: erstes ziel, mittendrin und die goldwäsche im fund. aufruf:
## godot --path . -s res://tools/screenshot_tutorial.gd -- <zielordner>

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


func _shot(name: String) -> void:
	await _frames(8)
	root.get_texture().get_image().save_png(out + "/" + name + ".png")


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(20)
	await _shot("tutorial_1_start")
	main.tutorial.index = 7
	main.tutorial.progress = {"walked": 30.0}
	await _frames(5)
	await _shot("tutorial_2_feuer")
	main.tutorial.index = 13
	await _frames(5)
	await _shot("tutorial_3_ende")
	quit()
