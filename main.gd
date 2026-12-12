extends Node
## einstieg: lädt die daten, baut karte, figur, himmel und anzeigen auf.

const Settings = preload("res://core/settings.gd")
const Display = preload("res://core/display.gd")
const Texts = preload("res://core/texts.gd")
const Movement = preload("res://sim/movement_config.gd")
const GameClock = preload("res://sim/game_clock.gd")
const TestMap = preload("res://world/test_map.gd")
const SkyScene = preload("res://world/sky.gd")
const Player = preload("res://player/player.gd")
const Hud = preload("res://ui/hud.gd")
const PauseMenu = preload("res://ui/pause_menu.gd")
const PerfOverlay = preload("res://ui/perf_overlay.gd")

const FAST_TIME_FACTOR := 30.0

var settings_path := Settings.PATH
var settings: Settings
var clock: GameClock
var errors: PackedStringArray = []
var world: Node3D
var map: TestMap
var player: Player
var sky: SkyScene
var hud: Hud
var menu: PauseMenu
var perf: PerfOverlay


func _ready() -> void:
	var movement := Movement.load_default()
	var calendar := GameClock.load_default()
	errors.append_array(movement.errors)
	errors.append_array(calendar.errors)
	errors.append_array(Texts.install("res://data/texte_de.json", "de"))
	if not errors.is_empty():
		_show_errors()
		return

	settings = Settings.new()
	if not FileAccess.file_exists(settings_path):
		settings.resolution = Settings.first_run_resolution(DisplayServer.screen_get_size())
	settings.load_from(settings_path)
	settings.bindings.apply()
	clock = GameClock.new(calendar.data)

	# alles, was in der welt liegt, hängt hier (später für den mitwandernden nullpunkt)
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	sky = SkyScene.new()
	add_child(sky)
	map = TestMap.new()
	world.add_child(map)
	map.build()
	player = Player.new()
	player.setup(movement.data)
	player.spawn = map.spawn_point()
	player.position = player.spawn
	player.yaw = map.spawn_yaw()
	world.add_child(player)

	hud = Hud.new()
	add_child(hud)
	perf = PerfOverlay.new()
	perf.settings = settings
	add_child(perf)
	menu = PauseMenu.new()
	add_child(menu)
	menu.setup(settings)
	menu.settings_changed.connect(_on_settings_changed)

	_apply_settings()
	sky.update(clock.hour_float(), clock.season())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if not errors.is_empty():
		return
	var fast := Input.is_action_pressed("time_fast")
	clock.advance(delta * (FAST_TIME_FACTOR if fast else 1.0))
	sky.update(clock.hour_float(), clock.season())
	hud.show_clock(clock, fast)
	hud.show_stamina(player.stamina.value, player.stamina.maximum, player.stamina.exhausted)


func _on_settings_changed() -> void:
	_apply_settings()
	settings.save_to(settings_path)


func _apply_settings() -> void:
	Display.apply(get_window(), settings)
	clock.real_minutes_per_day = settings.day_length
	player.mouse_sensitivity = settings.mouse_sensitivity
	player.invert_y = settings.invert_y
	player.camera.fov = settings.fov
	sky.sun.shadow_enabled = settings.shadows
	hud.set_hint(settings.bindings.label("pause"), settings.bindings.label("perf_overlay"))


func _show_errors() -> void:
	var label := Label.new()
	label.text = "das spiel kann nicht starten:\n" + "\n".join(errors)
	label.position = Vector2(40, 40)
	add_child(label)
	for line in errors:
		printerr(line)
