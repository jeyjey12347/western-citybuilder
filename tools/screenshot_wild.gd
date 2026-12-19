extends SceneTree
## bilder vom wild: ein rudel wapiti in der ferne und ein erlegtes tier zum aufbrechen. aufruf:
## godot --path . -s res://tools/screenshot_wild.gd -- <zielordner>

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


func _look(from: Vector3, to: Vector3) -> void:
	var player: Node3D = main.player
	player.position = Vector3(from.x, main.map.terrain.height_at(from.x, from.z) + 0.05, from.z)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	var towards := (to - (player.position + Vector3(0.0, player.eye_height, 0.0))).normalized()
	player.yaw = atan2(-towards.x, -towards.z)
	player.pitch = asin(towards.y)
	await _frames(6)


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(20)
	main.settings.tutorial = false
	var state: RefCounted = main.state
	var start: Vector3 = main.player.position
	state.wildlife.herds = {}
	state.wildlife.animals = {}
	state.wildlife.add_herd("wapiti", Vector2(start.x + 40.0, start.z + 4.0), 6)
	state.wildlife.add_herd("maultierhirsch", Vector2(start.x + 26.0, start.z - 12.0), 2)
	state.wildlife.add_herd("gabelbock", Vector2(start.x + 55.0, start.z + 18.0), 5)
	await _look(start, Vector3(start.x + 40.0, start.y + 1.0, start.z + 2.0))
	await _shot("wild_1_rudel")
	state.inventory.add("gewehr", 1)
	state.inventory.add("patronen", 1)
	var animal_id: int = state.wildlife.herds.values()[0].members[0]
	var at: Vector2 = state.wildlife.position_of(animal_id)
	state.wildlife.spread_degrees = 0.0
	await _look(start, Vector3(at.x, main.map.terrain.height_at(at.x, at.y) + 0.8, at.y))
	var result: Dictionary = state.fire(main.player.position + Vector3(0.0, main.player.eye_height, 0.0), Vector3(at.x, main.map.terrain.height_at(at.x, at.y) + 0.8, at.y) - (main.player.position + Vector3(0.0, main.player.eye_height, 0.0)))
	print("treffer: ", result.get("hit", false))
	await _frames(10)
	if not state.carcasses.is_empty():
		var carcass: Dictionary = state.carcasses.values()[0]
		var down := Vector3(carcass.x, main.map.terrain.height_at(carcass.x, carcass.z), carcass.z)
		await _look(down + Vector3(0.0, 0.0, 3.0), down + Vector3(0.0, 0.3, 0.0))
		await _shot("wild_2_kadaver")
	quit()
