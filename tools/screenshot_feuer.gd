extends SceneTree
## bildschirmfotos von verfall und feuer. aufruf: godot --path . -s res://tools/screenshot_feuer.gd -- <zielordner>

const Blaze = preload("res://sim/blaze.gd")
const Upkeep = preload("res://sim/upkeep.gd")

var _main: Node
var _target := "user://"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_target = args[0]
	var path := "user://settings_screenshot.cfg"
	var config := ConfigFile.new()
	config.set_value("grafik", "fullscreen", false)
	config.set_value("grafik", "resolution", Vector2i(1280, 720))
	config.save(path)
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	_main.settings_path = path
	root.add_child(_main)
	for i in 10:
		await process_frame
	var state: RefCounted = _main.state
	state.weather.still = true
	state.weather.force("klar", 15.0)
	_main.run_test_aid("skip_tutorial")
	_main.clock.total_minutes = 11.0 * 60.0
	var here := Vector2(_main.player.position.x, _main.player.position.z)
	var ids: Array = []
	for i in 4:
		var at := here + Vector2(-13.0 + i * 9.0, -17.0)
		var id: int = state.start_site(["blockhuette", "laden", "blockhuette", "vorratsschuppen"][i], at.x, at.y, 0.0)
		state.finish_site(id)
		ids.append(id)
	Upkeep.wear(state, state.sites[ids[2]], 78.0)
	_main.player.yaw = 0.0
	_main.player.pitch = 0.0
	await _shot("50_neu_und_verwittert", 20)
	Upkeep.wear(state, state.sites[ids[0]], 45.0)
	_main.panels.open_overview()
	await _shot("51_uebersicht")
	_main.panels.close()
	for i in 10:
		var r: RefCounted = _main.population.add_resident(state.sites[ids[1]].position + Vector2.from_angle(i * 0.63) * 7.0)
		r.clock = _main.population.total_minutes
	Blaze.ignite(state, ids[1])
	state.sites[ids[1]].burning = 0.3
	await _shot("52_feuer_am_tag", 80)
	state.sites[ids[1]].burning = 1.0
	await _shot("53_grosses_feuer", 60)
	_main.clock.total_minutes = 23.0 * 60.0
	_main.population.total_minutes = _main.clock.total_minutes
	state.sites[ids[1]].burning = 0.9
	state.sites[ids[1]].condition = 90.0
	await _shot("54_feuer_in_der_nacht", 60)
	_main.player.position.z += 70.0
	_main.player.position.y = _main.map.terrain.height_at(_main.player.position.x, _main.player.position.z) + 0.1
	state.sites[ids[1]].burning = 1.0
	state.sites[ids[1]].condition = 90.0
	_main.clock.total_minutes += 14.0 * 60.0
	_main.population.total_minutes = _main.clock.total_minutes
	_main._last_minutes = _main.clock.total_minutes
	await _shot("55_rauch_von_weitem", 90)
	quit()


func _shot(name: String, frames: int = 8) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_target.path_join(name + ".png"))
