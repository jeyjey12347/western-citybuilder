extends SceneTree
## bilder vom koppel mit vieh und vom fenster. aufruf:
## godot --path . -s res://tools/screenshot_koppel.gd -- <zielordner>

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
	var id: int = state.start_site("koppel", p.x + 40.0, p.z, 0.0)
	state.finish_site(id)
	state.money = 500.0
	state.new_day(10)
	state.livestock.buy(state, id, "rind", 5)
	state.livestock.buy(state, id, "schaf", 20)
	state.sites[id].output.add("heu", 30)
	state.sites[id].herd.wool = 3.0
	main.player.position = Vector3(p.x + 40.0 - 40.0, p.y, p.z)
	main.player.rotation.y = -PI / 2.0
	await _frames(60)
	await _shot("koppel_0_welt")
	main._on_special({"kind": "building", "site": id})
	await _frames(5)
	await _shot("koppel_1_fenster")
	quit()
