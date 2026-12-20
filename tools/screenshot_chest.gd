extends SceneTree
## bilder von der kiste, vom wagen und vom inventar mit waren. aufruf:
## godot --path . -s res://tools/screenshot_chest.gd -- <zielordner>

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
	var id: int = state.start_site("kiste", p.x + 3.0, p.z + 3.0, 0.4)
	state.finish_site(id)
	state.inventory.add("brett", 3)
	state.inventory.add("verpflegung", 12)
	state.inventory.add("gewehr", 1)
	state.sync_loadout()
	state.chest_of(id).add("stein", 6)
	state.chest_of(id).add("nagelpaket", 25)
	await _shot("chest_0_welt")
	main._on_special({"kind": "building", "site": id})
	await _frames(5)
	await _shot("chest_1_kiste")
	main.panels.close()
	main._on_special({"kind": "wagon"})
	await _frames(5)
	await _shot("chest_2_wagen")
	quit()
