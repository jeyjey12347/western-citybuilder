extends SceneTree
## bilder vom grundstück, vom bau und vom betrieb eines bewohners.

const Business = preload("res://sim/business.gd")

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
	var p: Vector3 = main.player.position
	main.clock.total_minutes = 10.0 * 60.0
	main.population.total_minutes = main.clock.total_minutes
	var id: int = main.state.start_site("grundstueck", p.x, p.z - 9.0, 0.0)
	main.player.yaw = 0.0
	main.player.pitch = -0.12
	await _frames(30)
	await _shot("grundstueck")
	main.panels.open_business(id)
	await _shot("fenster_grundstueck")
	main.panels.close()
	main.run_test_aid("tenant")
	var site: RefCounted = main.state.sites[id]
	for part in site.parts.size() / 2:
		site.placed[part] = true
	main.state.changed.emit("site", id)
	await _frames(20)
	await _shot("bau")
	main.panels.open_business(id)
	await _shot("fenster_bau")
	main.panels.close()
	main.state.finish_site(id)
	site.output.add("brett", 6)
	site.business.sales = 2.7
	site.business.cash = 12.4
	main.state.changed.emit("site", id)
	await _frames(20)
	await _shot("betrieb")
	main.panels.open_business(id)
	await _shot("fenster_betrieb")
	main.panels.close()
	main.panels.open_overview()
	await _shot("fenster_uebersicht")
	main.panels.close()
	main.panels.open_build()
	await _shot("fenster_bauen")
	quit()
