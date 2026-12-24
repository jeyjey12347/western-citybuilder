extends Node3D
## ansicht von oben: wasd schiebt, rechte maustaste dreht, mausrad zoomt, leertaste pausiert.

signal toggled(active: bool)

const Terrain = preload("res://world/terrain.gd")
const Shapes = preload("res://world/shapes.gd")

const PAN_SPEED := 0.9
const MIN_HEIGHT := 12.0
const MAX_HEIGHT := 90.0

var active := false
var paused := false
## punkt am boden, auf den die kamera schaut
var focus := Vector3.ZERO
var height := 30.0
var turn := 0.0
var camera := Camera3D.new()
var height_at: Callable
## platzhalter für die eigene figur, nur von oben sichtbar
var figure := Node3D.new()
var player: Node3D
## fn() -> bool: ist gerade ein menü oder fenster offen? (von main gesetzt)
var blocked: Callable
## fn(event): tasten, die main auch während der pause braucht
var pass_on: Callable

const PAUSE_KEYS := ["top_view", "inventory", "build", "map", "quicksave", "quickload"]


var _middle := Vector2.ZERO


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.far = 13000.0
	add_child(camera)
	Shapes.box(figure, Vector3(0.5, 1.2, 0.35), Vector3(0.0, 0.8, 0.0), Color(0.2, 0.3, 0.55))
	Shapes.box(figure, Vector3(0.32, 0.32, 0.32), Vector3(0.0, 1.58, 0.0), Color(0.85, 0.65, 0.5))
	Shapes.box(figure, Vector3(0.75, 0.08, 0.75), Vector3(0.0, 1.78, 0.0), Color(0.3, 0.2, 0.12))
	figure.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	figure.visible = false
	add_child(figure)


func open(start: Vector3 = Vector3.INF, yaw: float = 0.0) -> void:
	active = true
	if start != Vector3.INF:
		focus = start
		turn = yaw
		# in der mitte die ganze mitte, draußen die gegend um die figur
		_middle = Vector2.ZERO if Terrain.is_home(start.x, start.z) else Vector2(start.x, start.z)
	_move_camera()
	_place_figure()
	figure.visible = true
	camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	toggled.emit(true)


func close() -> void:
	if not active:
		return
	if paused:
		toggle_pause()
	active = false
	figure.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	toggled.emit(false)


## ansicht offen und kein fenster davor.
func is_free() -> bool:
	return active and not (blocked.is_valid() and blocked.call())


## nach einem menü wieder so wie vorher.
func restore() -> void:
	if not active:
		return
	get_tree().paused = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func toggle_pause() -> void:
	paused = not paused
	get_tree().paused = paused


func _process(delta: float) -> void:
	# während ein menü offen ist, bleibt die kamera stehen
	if not is_free():
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var step := Basis(Vector3.UP, turn) * Vector3(input.x, 0.0, input.y) * height * PAN_SPEED * delta
	focus.x = clampf(focus.x + step.x, _middle.x - Terrain.HALF, _middle.x + Terrain.HALF)
	focus.z = clampf(focus.z + step.z, _middle.y - Terrain.HALF, _middle.y + Terrain.HALF)
	_move_camera()
	_place_figure()


func _place_figure() -> void:
	if player != null:
		figure.position = player.position
		figure.rotation.y = player.get("yaw")


func _move_camera() -> void:
	if height_at.is_valid():
		focus.y = height_at.call(focus.x, focus.z)
	var back := Basis(Vector3.UP, turn) * Vector3(0.0, 0.0, height * 0.6)
	camera.position = focus + back + Vector3(0.0, height, 0.0)
	camera.look_at(to_global(focus), Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if not is_free() or event.is_echo():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		height = maxf(height * 0.88, MIN_HEIGHT)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		height = minf(height * 1.14, MAX_HEIGHT)
	elif event is InputEventMouseMotion and (Input.is_action_pressed("cancel") or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)):
		turn = wrapf(turn - (event as InputEventMouseMotion).screen_relative.x * 0.005, -PI, PI)
	elif event.is_action_pressed("jump"):
		toggle_pause()
	elif paused and pass_on.is_valid() and PAUSE_KEYS.any(func(action: String) -> bool: return event.is_action_pressed(action)):
		pass_on.call(event)
	else:
		return
	get_viewport().set_input_as_handled()
