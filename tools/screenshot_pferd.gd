extends SceneTree
## bilder vom pferd: daneben, im sattel, satteltaschen. aufruf:
## godot --path . -s res://tools/screenshot_pferd.gd -- <zielordner>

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
	await _frames(10)
	root.get_texture().get_image().save_png(out + "/" + name + ".png")


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(20)
	main.settings.tutorial = false
	var state: RefCounted = main.state
	var p: Vector3 = main.player.position
	state.horse.position = Vector2(p.x + 4.0, p.z + 0.5)
	state.horse.yaw = PI / 2.0 + 0.4
	await _frames(20)
	await _shot("pferd_0_daneben")
	main.mount()
	Input.action_press("move_forward")
	Input.action_press("jog")
	await _frames(90)
	await _shot("pferd_1_im_sattel")
	Input.action_release("move_forward")
	Input.action_release("jog")
	state.horse.bags.add("brett", 3)
	state.inventory.add("heu", 1)
	main.open_horse()
	await _frames(5)
	await _shot("pferd_2_satteltaschen")
	quit()
