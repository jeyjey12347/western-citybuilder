extends SceneTree
## bilder von bank, stadtkasse und ihren fenstern.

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
	var id: int = main.state.start_site("bank", p.x - 1.0, p.z - 11.0, 0.0)
	var site: RefCounted = main.state.sites[id]
	for part in site.parts.size() / 2:
		site.placed[part] = true
	main.state.changed.emit("site", id)
	main.player.yaw = 0.0
	main.player.pitch = -0.05
	await _frames(25)
	await _shot("bank_halb")
	main.state.finish_site(id)
	await _frames(25)
	await _shot("bank_fertig")
	main.state.bank.deposit = 40.0
	main.state.bank.loan = 55.0
	main.state.bank.rate = 14.0
	main.state.bank.paid_day = main.state.day - 30
	main.panels.open_bank(id)
	await _shot("fenster_bank")
	main.panels.close()
	main.state.town.cash = 23.4
	main.state.town.rates.kopf = 3.0
	main.state.town.rates.gewerbe = 20.0
	main.state.town.last = {"grund": 1.2, "gewerbe": 8.0, "kopf": 2.4}
	main.panels.open_overview()
	main.panels.press("town")
	await _shot("fenster_stadt")
	quit()
