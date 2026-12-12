extends "res://tests/test_case.gd"

const Player = preload("res://player/player.gd")
const Movement = preload("res://sim/movement_config.gd")
const Bindings = preload("res://core/input_bindings.gd")

const ACTIONS := ["move_forward", "move_back", "move_left", "move_right", "jog", "jump", "crouch"]


func _setup() -> Array:
	Bindings.new().apply()
	var root := Node3D.new()
	tree.root.add_child(root)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400.0, 1.0, 400.0)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	root.add_child(floor_body)
	var player := Player.new()
	player.setup(Movement.load_default().data)
	player.spawn = Vector3(0.0, 0.05, 0.0)
	player.position = player.spawn
	root.add_child(player)
	await _frames(20)
	return [root, player]


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame


func _double_tap_jog() -> void:
	Input.action_press("jog")
	await _frames(5)
	Input.action_release("jog")
	await _frames(5)
	Input.action_press("jog")


func test_holding_shift_once_jogs() -> void:
	var s: Array = await _setup()
	var player: Player = s[1]
	Input.action_press("move_forward")
	Input.action_press("jog")
	await _frames(60)
	eq(player.gait, "joggen", "gangart")
	_done(s[0])


func _done(root: Node3D) -> void:
	for action: String in ACTIONS:
		Input.action_release(action)
	root.free()


func test_walks_forward_at_walking_speed() -> void:
	var s: Array = await _setup()
	var player: Player = s[1]
	var start := player.position
	Input.action_press("move_forward")
	await _frames(120)
	near(start.z - player.position.z, 2.72, 0.25, "weg in 2 s")
	near(player.position.x, start.x, 0.05, "seitlich")
	_done(s[0])


func test_sprint_is_faster_and_costs_stamina() -> void:
	var s: Array = await _setup()
	var player: Player = s[1]
	Input.action_press("move_forward")
	await _double_tap_jog()
	await _frames(120)
	near(player.get_real_velocity().length(), 6.0, 0.2, "tempo")
	eq(player.gait, "sprinten", "gangart")
	near(player.stamina.value, 90.0, 0.6, "ausdauer")
	_done(s[0])


func test_exhausted_player_walks() -> void:
	var s: Array = await _setup()
	var player: Player = s[1]
	player.stamina.value = 0.5
	Input.action_press("move_forward")
	await _double_tap_jog()
	await _frames(60)
	eq(player.gait, "gehen", "gangart")
	near(player.get_real_velocity().length(), 1.4, 0.15, "tempo")
	_done(s[0])


func test_looking_right_changes_walk_direction() -> void:
	var s: Array = await _setup()
	var player: Player = s[1]
	player.yaw = -PI / 2.0
	var start := player.position
	Input.action_press("move_forward")
	await _frames(60)
	ok(player.position.x > start.x + 1.0, "läuft nicht nach +x")
	_done(s[0])


func test_jump_leaves_the_ground_and_lands() -> void:
	var s: Array = await _setup()
	var player: Player = s[1]
	var ground := player.position.y
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	var highest := ground
	for i in 90:
		await tree.physics_frame
		highest = maxf(highest, player.position.y)
	ok(highest > ground + 0.5, "höhe: %.2f" % (highest - ground))
	near(player.position.y, ground, 0.05, "wieder unten")
	_done(s[0])


func test_crouch_lowers_eyes_and_stands_up_again() -> void:
	var s: Array = await _setup()
	var player: Player = s[1]
	Input.action_press("crouch")
	await _frames(40)
	near(player.eye_height, 1.0, 0.02, "geduckt")
	Input.action_release("crouch")
	await _frames(40)
	near(player.eye_height, 1.7, 0.02, "stehend")
	_done(s[0])


func test_disabled_input_stops_the_player() -> void:
	var s: Array = await _setup()
	var player: Player = s[1]
	player.input_enabled = false
	var start := player.position
	Input.action_press("move_forward")
	await _frames(30)
	near(player.position.distance_to(start), 0.0, 0.02, "bewegt")
	_done(s[0])


func test_falling_out_of_the_world_resets() -> void:
	var s: Array = await _setup()
	var player: Player = s[1]
	player.position = Vector3(500.0, -30.0, 0.0)
	await _frames(3)
	ok(player.position.distance_to(player.spawn) < 0.5, "nicht zurückgesetzt")
	_done(s[0])
