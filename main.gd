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
const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const StateView = preload("res://world/state_view.gd")
const Wagon = preload("res://world/wagon.gd")
const Interaction = preload("res://player/interaction.gd")
const Panels = preload("res://ui/panels.gd")
const Terrain = preload("res://world/terrain.gd")

const FAST_TIME_FACTOR := 30.0

var settings_path := Settings.PATH
var save_folder := "user://saves"
var catalog: Catalog
var state: WorldState
var state_view: StateView
var wagon: Wagon
var interaction: Interaction
var panels: Panels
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
	catalog = Catalog.load_default()
	errors.append_array(catalog.errors)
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
	_build_state()

	hud = Hud.new()
	add_child(hud)
	perf = PerfOverlay.new()
	perf.settings = settings
	add_child(perf)
	menu = PauseMenu.new()
	add_child(menu)
	menu.setup(settings)
	menu.settings_changed.connect(_on_settings_changed)
	# fenster im spiel kommen nach dem menü, damit sie esc zuerst bekommen
	panels = Panels.new()
	add_child(panels)
	panels.setup(state)
	panels.build_chosen.connect(interaction.begin_placement)
	menu.opened.connect(panels.close)
	interaction.hud = hud
	interaction.special = _on_special

	_apply_settings()
	sky.update(clock.hour_float(), clock.season())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_state() -> void:
	state = WorldState.new(catalog)
	for p in map.tree_positions:
		state.trees.append(Vector2(p.x, p.z))
	for p in map.rock_positions:
		state.rocks.append(Vector2(p.x, p.z))
	state.height_at = map.terrain.height_at
	state.water_at = func(x: float, z: float) -> bool: return absf(x - Terrain.creek_x(z)) < 4.5
	state.bindings_label = settings.bindings.label
	state.wagon_position = Vector2(map.spawn_point().x + 3.0, map.spawn_point().z + 6.0)
	state_view = StateView.new()
	world.add_child(state_view)
	state_view.setup(state, map)
	wagon = Wagon.new()
	world.add_child(wagon)
	_place_wagon()
	interaction = Interaction.new()
	interaction.player = player
	interaction.state = state
	interaction.view = state_view
	interaction.map = map
	world.add_child(interaction)


func _place_wagon() -> void:
	var at := state.wagon_position
	wagon.position = Vector3(at.x, map.terrain.height_at(at.x, at.y), at.y)
	wagon.rotation.y = state.wagon_yaw
	wagon.reset_physics_interpolation()


func _on_special(what: Dictionary) -> void:
	match what.kind:
		"wagon":
			panels.open_storage(state.wagon_storage, "PANEL_WAGON", true)
		"building":
			if state.storage_of(what.site) != null:
				panels.open_storage(state.storage_of(what.site), "PANEL_SHED")


func _unhandled_input(event: InputEvent) -> void:
	if not errors.is_empty() or get_tree().paused or event.is_echo():
		return
	if event.is_action_pressed("inventory"):
		panels.open_inventory()
	elif event.is_action_pressed("build"):
		panels.open_build()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if not errors.is_empty():
		return
	var fast := Input.is_action_pressed("time_fast")
	clock.advance(delta * (FAST_TIME_FACTOR if fast else 1.0))
	if clock.day_index() != state.day:
		state.new_day(clock.day_index())
	interaction.minutes_per_second = 60.0 / settings.day_length * (FAST_TIME_FACTOR if fast else 1.0)
	hud.show_carry(_carry_text())
	sky.update(clock.hour_float(), clock.season())
	hud.show_clock(clock, fast)
	hud.show_stamina(player.stamina.value, player.stamina.maximum, player.stamina.exhausted)


func _carry_text() -> String:
	var inventory := state.inventory
	if inventory.counts.is_empty():
		return ""
	var parts: Array[String] = []
	for good: String in inventory.counts:
		if catalog.goods[good].get("shoulder", false):
			parts.append(tr("CARRY_SHOULDER").format({"good": tr("GOOD_" + good)}))
	var body: Array[String] = []
	for good: String in inventory.counts:
		if not catalog.goods[good].get("shoulder", false):
			body.append("%d × %s" % [inventory.count(good), tr("GOOD_" + good)])
	if not body.is_empty():
		parts.append(tr("CARRY_BODY").format({"list": ", ".join(body), "kg": "%.0f" % inventory.weight(), "max": "%.0f" % inventory.capacity_kg}))
	return "   ".join(parts)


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
