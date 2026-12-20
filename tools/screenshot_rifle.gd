extends SceneTree
## bilder von leiste, gewehr in der hüfte, über kimme und korn und vom inventar. aufruf:
## godot --path . -s res://tools/screenshot_rifle.gd -- <zielordner>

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
	var start: Vector3 = main.player.position
	state.wildlife.herds = {}
	state.wildlife.animals = {}
	state.wildlife.add_herd("wapiti", Vector2(start.x + 60.0, start.z), 5)
	main.player.yaw = -PI / 2.0
	main.player.pitch = 0.0
	await _frames(10)
	await _shot("rifle_0_axt")
	state.inventory.add("gewehr", 1)
	state.inventory.add("patronen", 1)
	state.sync_loadout()
	state.loadout.select_item("gewehr")
	await _shot("rifle_1_huefte")
	Input.action_press("aim")
	await _frames(50)
	await _shot("rifle_2_zielen")
	Input.action_release("aim")
	await _frames(40)
	state.loadout.select_item("hammer")
	await _shot("rifle_3_hammer")
	main.panels.open_inventory()
	await _frames(5)
	await _shot("rifle_4_inventar")
	quit()
