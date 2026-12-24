extends SceneTree
## bilder von raubtieren, hund und nachtpferch. aufruf:
## godot --path . -s res://tools/screenshot_raubtiere.gd -- <zielordner>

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
	# ein stand mit raubtieren kurz vor der figur; die szene hält für das bild an
	main._prepare_predators()
	main.player.position = p
	await _frames(20)
	for pack: Dictionary in state.predators.packs.values():
		var near: float = 6.0 if pack.species == "baer" else 9.0
		var at: Vector3 = p + Basis(Vector3.UP, main.player.yaw) * Vector3(-3.0 if pack.species == "baer" else 1.0, 0.0, -near)
		pack.x = at.x
		pack.z = at.z
		pack.mode = "lurk"
		pack.timer = 0.0
	main.set_process(false)
	await _shot("raub_0_tiere")
	main.set_process(true)
	state.predators.packs.clear()
	var id: int = state.start_site("koppel", p.x + 60.0, p.z, 0.0)
	state.finish_site(id)
	state.finish_site(state.start_site("pferch", p.x + 18.0, p.z, PI / 2.0))
	state.money = 500.0
	state.livestock.buy(state, id, "rind", 5)
	state.livestock.buy(state, id, "schaf", 20)
	state.buy_dog(id)
	main.player.yaw = -PI / 2.0
	await _frames(60)
	await _shot("raub_1_pferch")
	main._on_special({"kind": "building", "site": id})
	await _frames(5)
	await _shot("raub_2_fenster")
	quit()
