extends SceneTree
## bilder und zeiten aus dem großen tal. aufruf:
## godot --path . -s res://tools/screenshot_tal.gd -- <zielordner>

const Terrain = preload("res://world/terrain.gd")

var main: Node
var out := "/tmp/shots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _look(name: String, at: Vector2, target: Vector2, pitch: float = 0.0, up: float = 0.0) -> void:
	var start := Time.get_ticks_msec()
	main.travel_to(at)
	main.state.horse.position = at + Vector2(-30, 30)
	var way := target - at
	main.player.yaw = atan2(-way.x, -way.y)
	main.player.pitch = pitch
	await process_frame
	# ohne grafikkarte dauert jedes bild lange: beim laden nichts zeichnen
	root.disable_3d = true
	while not main.valley.settled():
		await process_frame
	root.disable_3d = false
	var loaded := Time.get_ticks_msec() - start
	if up > 0.0:
		main.player.seated = true
		main.player.position.y += up
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(out + "/" + name + ".png")
	main.player.seated = false
	print("%s: geladen in %d ms, kacheln %d, zellen %d, dreiecke %d, aufrufe %d" % [name, loaded, main.valley.tiles.tile_count(), main.valley.near.cell_count(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 20:
		await process_frame
	main.settings.tutorial = false
	main.clock.total_minutes = 10.0 * 60.0
	await _look("tal_0_start", Vector2(-6, 10), Vector2(100, 10))
	await _look("tal_1_rand", Vector2(140, 0), Vector2(6000, 1500))
	await _look("tal_2_praerie", Vector2(2500, -600), Vector2(6500, 0))
	var c := Terrain.canyon_point(0.4)
	await _look("tal_3_canyon", c, Terrain.canyon_point(0.43), 0.1)
	await _look("tal_4_stollen", Terrain.MINE + Vector2(9, 5), Terrain.MINE + Vector2(-13, 0))
	await _look("tal_5_hangwald", Vector2(5200, 100), Vector2(0, 0))
	await _look("tal_6_flusswiesen", Vector2(Terrain.creek_x(3600.0) + 30.0, 3600), Vector2(Terrain.creek_x(3500.0), 3500))
	await _look("tal_7_von_oben", Vector2(3000, 3000), Vector2(-5000, 1000), -0.15, 350.0)
	await _look("tal_8_bergfuss", Vector2(4300, -900), Vector2(7000, -1500), 0.12)
	await _look("tal_9_bach", Vector2(Terrain.creek_x(-40.0) + 5.0, -40), Vector2(Terrain.creek_x(-48.0), -48), -0.45)
	# zum vergleich ohne texturen
	main.map.ground_material.set_detail(false)
	await _look("tal_10_ohne_texturen", Terrain.MINE + Vector2(9, 5), Terrain.MINE + Vector2(-13, 0))
	quit()
