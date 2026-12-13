extends SceneTree
## bilder von laden, händler und handelsfenstern.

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


func _build(building: String, x: float, z: float) -> int:
	var id: int = main.state.start_site(building, x, z, 0.0)
	for part in main.state.sites[id].parts.size():
		main.state.sites[id].placed[part] = true
	main.state.finish_site(id)
	return id


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(20)
	var p: Vector3 = main.player.position
	main.clock.total_minutes = 10.0 * 60.0
	main.population.total_minutes = main.clock.total_minutes
	var shop := _build("laden", p.x - 1.0, p.z - 11.0)
	main.state.storage_of(shop).add("verpflegung", 6)
	main.state.wagon_storage.add("brett", 60)
	main.player.yaw = 0.0
	main.player.pitch = -0.05
	await _frames(20)
	await _shot("laden")
	main.run_test_aid("merchant")
	main.player.yaw = PI * 0.85
	await _frames(30)
	await _shot("haendlerwagen")
	main.panels.open_trade(true)
	main.panels.press("buy+:nagelpaket")
	await _frames(2)
	await _shot("fenster_haendler")
	main.panels.close()
	main.panels.open_storage(main.state.wagon_storage, "PANEL_WAGON", true)
	await _shot("fenster_wagen")
	main.panels.press("bozeman")
	await _frames(2)
	for i in 3:
		main.panels.press("sell+:brett")
		await _frames(2)
	await _shot("fenster_bozeman")
	main.panels.close()
	main.panels.open_storage(main.state.storage_of(shop), "BUILDING_laden", false, shop)
	await _shot("fenster_laden")
	main.panels.close()
	main.state.pay("laden", 2.4)
	main.panels.open_overview()
	await _shot("fenster_uebersicht")
	quit()
