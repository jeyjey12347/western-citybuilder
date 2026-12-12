extends CharacterBody3D
## spielerfigur in ego-perspektive. der körper dreht sich nie, nur blick (yaw/pitch).

const Stamina = preload("res://sim/stamina.gd")
const ShiftGait = preload("res://sim/shift_gait.gd")

const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.2
const RADIUS := 0.35
const GROUND_ACCELERATION := 12.0
const AIR_ACCELERATION := 3.0
const MOUSE_RADIANS_PER_PIXEL := 0.0022

var stamina: Stamina
var gait := "stehen"
var yaw := 0.0
var pitch := 0.0
var eye_height := 1.7
var spawn := Vector3.ZERO
var input_enabled := true
var mouse_sensitivity := 1.0
var invert_y := false
## schwere last auf der schulter: nur gehen, halbes tempo
var carrying_heavy := false
## wird von der interaktion gesetzt, solange gearbeitet wird
var working := false
## bremst z. b. bei müdigkeit
var speed_factor := 1.0
## sitzt auf dem wagen: keine eigene bewegung, keine schwerkraft
var seated := false
var camera: Camera3D

var _config: Dictionary
var _capsule := CapsuleShape3D.new()
var _collider := CollisionShape3D.new()
var _crouching := false
var _shift: ShiftGait


func setup(config: Dictionary) -> void:
	_config = config
	stamina = Stamina.new(config)
	_shift = ShiftGait.new(config.double_tap_seconds)
	eye_height = config.eye_height
	_capsule.radius = RADIUS
	_set_height(STAND_HEIGHT)
	_collider.shape = _capsule
	add_child(_collider)
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.3
	camera = Camera3D.new()
	# die kamera folgt selbst, damit der blick ohne verzögerung reagiert
	camera.top_level = true
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.near = 0.1
	camera.far = 1500.0
	add_child(camera)


func _ready() -> void:
	camera.make_current()


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		look((event as InputEventMouseMotion).screen_relative)


## dreht den blick um eine mausbewegung in pixeln.
func look(pixels: Vector2) -> void:
	var step := MOUSE_RADIANS_PER_PIXEL * mouse_sensitivity
	yaw = wrapf(yaw - pixels.x * step, -PI, PI)
	var vertical := pixels.y * step * (-1.0 if invert_y else 1.0)
	pitch = clampf(pitch - vertical, -1.5, 1.5)


func _process(_delta: float) -> void:
	var origin := get_global_transform_interpolated().origin
	camera.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), origin + Vector3(0.0, eye_height, 0.0))


func _physics_process(delta: float) -> void:
	if position.y < -20.0:
		position = spawn
		velocity = Vector3.ZERO
		reset_physics_interpolation()
	if seated:
		gait = stamina.tick(delta, "stehen", false)
		eye_height = move_toward(eye_height, 1.4, 3.0 * delta)
		return

	var input := Vector2.ZERO
	if input_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_update_crouch(delta, input_enabled and Input.is_action_pressed("crouch"))

	var wanted := _shift.tick(delta, input_enabled and Input.is_action_pressed("jog"))
	if _crouching:
		wanted = "ducken"
	if carrying_heavy:
		wanted = "gehen"
	if working and input.length() <= 0.1:
		gait = stamina.tick(delta, "arbeiten", true)
	else:
		gait = stamina.tick(delta, wanted, input.length() > 0.1)

	var speed := float(_config.gaits[gait].speed) * speed_factor * (0.5 if carrying_heavy else 1.0)
	var target := Basis(Vector3.UP, yaw) * Vector3(input.x, 0.0, input.y) * speed
	var acceleration := GROUND_ACCELERATION if is_on_floor() else AIR_ACCELERATION
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if not is_on_floor():
		velocity += get_gravity() * delta
	elif input_enabled and not _crouching and not carrying_heavy and Input.is_action_just_pressed("jump"):
		velocity.y = _config.jump_velocity

	move_and_slide()


func _update_crouch(delta: float, wanted: bool) -> void:
	if wanted and not _crouching:
		_crouching = true
		_set_height(CROUCH_HEIGHT)
	elif not wanted and _crouching and not test_move(global_transform, Vector3(0.0, STAND_HEIGHT - CROUCH_HEIGHT, 0.0)):
		_crouching = false
		_set_height(STAND_HEIGHT)
	var goal: float = _config.crouch_eye_height if _crouching else _config.eye_height
	eye_height = move_toward(eye_height, goal, 3.0 * delta)


func _set_height(height: float) -> void:
	_capsule.height = height
	_collider.position.y = height / 2.0
