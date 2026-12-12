extends "res://tests/test_case.gd"

const TestMap = preload("res://world/test_map.gd")
const Player = preload("res://player/player.gd")
const Movement = preload("res://sim/movement_config.gd")
const Bindings = preload("res://core/input_bindings.gd")


func _setup() -> Array:
	Bindings.new().apply()
	var map := TestMap.new()
	tree.root.add_child(map)
	map.build()
	var player := Player.new()
	player.setup(Movement.load_default().data)
	player.spawn = map.spawn_point()
	player.position = player.spawn
	player.yaw = map.spawn_yaw()
	map.add_child(player)
	await _frames(40)
	return [map, player]


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame


func _done(map: Node3D) -> void:
	Input.action_release("move_forward")
	Input.action_release("jog")
	map.free()


func test_player_stands_on_the_ground_at_spawn() -> void:
	var s: Array = await _setup()
	var player: Player = s[1]
	ok(player.is_on_floor(), "steht nicht auf dem boden")
	near(player.position.y, s[0].terrain.height_at(player.position.x, player.position.z), 0.15, "höhe")
	_done(s[0])


func test_player_can_cross_the_creek() -> void:
	var s: Array = await _setup()
	var player: Player = s[1]
	var z: float = player.position.z
	player.yaw = -PI / 2.0
	player.position = Vector3(TestMap.Terrain.creek_x(z) - 7.0, 0.5, z)
	player.reset_physics_interpolation()
	Input.action_press("move_forward")
	Input.action_press("jog")
	await _frames(330)
	ok(player.position.x > TestMap.Terrain.creek_x(z) + 5.0, "hängt im bach bei x=%.1f" % player.position.x)
	_done(s[0])


func test_edge_of_the_map_holds() -> void:
	var s: Array = await _setup()
	var player: Player = s[1]
	player.position = Vector3(20.0, s[0].terrain.height_at(20.0, 146.0) + 0.2, 146.0)
	player.yaw = PI
	player.reset_physics_interpolation()
	Input.action_press("move_forward")
	Input.action_press("jog")
	await _frames(180)
	ok(player.position.z < 150.0, "läuft aus der karte")
	_done(s[0])


func test_trees_stay_out_of_creek_and_spawn() -> void:
	var s: Array = await _setup()
	var map: TestMap = s[0]
	ok(map.tree_positions.size() >= 400, "zu wenig bäume: %d" % map.tree_positions.size())
	for p: Vector3 in map.tree_positions:
		if absf(p.x - TestMap.Terrain.creek_x(p.z)) < 7.0 or Vector2(p.x, p.z).distance_to(Vector2(map.spawn_point().x, map.spawn_point().z)) < 20.0:
			ok(false, "baum an falscher stelle: %s" % str(p))
			break
	_done(map)
