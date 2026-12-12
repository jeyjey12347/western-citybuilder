extends SceneTree
## bilder von nahrung und handwerk: felder, neue betriebe, übersicht.

const Farming = preload("res://sim/farming.gd")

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
	var ripe := _build("feld", p.x - 16.0, p.z - 26.0)
	var young := _build("feld", p.x + 8.0, p.z - 30.0)
	var greens := _build("feld", p.x + 32.0, p.z - 26.0)
	main.state.sites[ripe].field = {"crop": "getreide", "stage": "reif", "care": true}
	main.state.sites[young].field = {"crop": "getreide", "stage": "gesaet", "care": true}
	main.state.sites[greens].field = {"crop": "gemuese", "stage": "gepfluegt", "care": false}
	for id in [ripe, young, greens]:
		main.state.changed.emit("site", id)
	var mill := _build("muehle", p.x - 14.0, p.z - 10.0)
	_build("baeckerei", p.x - 5.0, p.z - 11.0)
	_build("schmiede", p.x + 4.0, p.z - 11.0)
	_build("schreinerei", p.x + 13.0, p.z - 10.0)
	_build("vorratsschuppen", p.x + 20.0, p.z - 2.0)
	for order: String in ["mahlen", "backen", "feld"]:
		var r: RefCounted = main.population.add_resident(Vector2(p.x, p.z - 6.0))
		main.population.hire(r.id, order)
	main.player.yaw = 0.0
	main.player.pitch = -0.16
	await _frames(30)
	await _shot("felder")
	main.top_view.open(p + Vector3(0.0, 0.0, -14.0), 0.0)
	await _frames(20)
	await _shot("oben")
	main.panels.open_overview()
	await _shot("uebersicht")
	main.panels.close()
	main.panels.open_field(young)
	await _shot("fenster_feld")
	main.panels.close()
	main.panels.open_station(mill)
	await _shot("fenster_muehle2")
	quit()
