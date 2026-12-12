extends SceneTree
## bilder der produktion: sägemühle, schuppen, träger mit karren, fenster.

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
	main.state.finish_site(id)
	return id


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(20)
	var p: Vector3 = main.player.position
	main.clock.total_minutes = 9.0 * 60.0
	main.population.total_minutes = main.clock.total_minutes
	var mill := _build("saegemuehle", p.x - 4.0, p.z - 16.0)
	var shed := _build("vorratsschuppen", p.x + 8.0, p.z - 14.0)
	_build("handkarren", p.x + 3.0, p.z - 10.0)
	main.state.drop("stamm", 8, p.x - 13.0, p.z - 10.0)
	main.state.drop("brett", 40, p.x - 8.0, p.z - 7.0)
	for order: String in ["saegen", "tragen"]:
		var r: RefCounted = main.population.add_resident(Vector2(p.x, p.z - 8.0))
		main.population.hire(r.id, order)
	main.player.yaw = 0.0
	main.player.pitch = -0.12
	for i in 500:
		main.clock.total_minutes += 0.25
		await process_frame
		var porter: Array = main.population.residents.values().filter(func(r: RefCounted) -> bool: return r.order == "tragen" and r.cart >= 0 and r.carrying != "")
		if i > 120 and not porter.is_empty() and main.state.sites[mill].output.counts.size() > 0:
			break
	await _shot("werk")
	main.panels.open_station(mill)
	await _shot("fenster_muehle")
	main.panels.close()
	main.panels.open_inventory()
	main.panels.press("goods")
	await _shot("fenster_waren")
	main.panels.close()
	main.panels.open_storage(main.state.storage_of(shed), "PANEL_SHED", false, shed)
	await _shot("fenster_schuppen")
	quit()
