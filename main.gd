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
const WildlifeView = preload("res://world/wildlife_view.gd")
const LivestockView = preload("res://world/livestock_view.gd")
const Wildlife = preload("res://sim/wildlife.gd")
const Wagon = preload("res://world/wagon.gd")
const Shapes = preload("res://world/shapes.gd")
const Economy = preload("res://sim/economy.gd")
const Interaction = preload("res://player/interaction.gd")
const Panels = preload("res://ui/panels.gd")
const Terrain = preload("res://world/terrain.gd")
const Placer = preload("res://sim/placer.gd")
const Tutorial = preload("res://sim/tutorial.gd")
const SaveGame = preload("res://sim/save_game.gd")
const Temperature = preload("res://sim/temperature.gd")
const TopView = preload("res://player/top_view.gd")
const Population = preload("res://sim/population.gd")
const Business = preload("res://sim/business.gd")
const Town = preload("res://sim/town.gd")
const Placement = preload("res://sim/placement.gd")
const Nav = preload("res://sim/nav.gd")
const Crowd = preload("res://world/crowd.gd")

const SUMMONED := 10
const VILLAGE_SIZE := 45
const LOAD_TEST := 500

const WARM_DISTANCE := 5.0
const WAKE_HOUR := 6.0

const WAGON_SPEED := 1.0
const WAGON_TURN := 0.55

const FAST_TIME_FACTOR := 30.0
## hin und zurück nach bozeman
const TRIP_MINUTES := 2 * 1440
## so viel gibt die testhilfe je druck
const TEST_MONEY := 100.0
const MERCHANT_SPOTS: Array[Vector2] = [Vector2(-1.0, 7.0), Vector2(8.0, 1.0), Vector2(-9.0, 0.0), Vector2(0.0, -8.0), Vector2(9.0, 9.0), Vector2(-10.0, 9.0), Vector2(0.0, 14.0)]

var settings_path := Settings.PATH
var save_folder := "user://saves"
var catalog: Catalog
var state: WorldState
var state_view: StateView
var wildlife_view: WildlifeView
var livestock_view: LivestockView
var _sleeping := false
var _night_news: Array[String] = []
var wagon: Wagon
## der wagen des händlers, solange er da ist
var merchant_wagon: Wagon
var interaction: Interaction
var panels: Panels
var driving := false
var _last_minutes := 0.0
var top_view: TopView
var population: Population
var nav: Nav
var crowd: Crowd
var _blocked := {}
var _sim_ms := 0.0
var settings: Settings
var clock: GameClock
var errors: PackedStringArray = []
var world: Node3D
var map: TestMap
var player: Player
var _in_gold_field := false
var tutorial: Tutorial
var _tutorial_shown := ""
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
	_last_minutes = clock.total_minutes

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
	_build_village()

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
	panels.people = population
	panels.temperature = func() -> float: return Temperature.at(clock.hour_float(), clock.season())
	interaction.crowd = crowd
	perf.extra = func() -> String: return tr("PERF_PEOPLE").format({"count": population.count(), "near": crowd.near_count, "mid": crowd.mid_count, "ms": "%.2f" % _sim_ms})
	menu.test_requested.connect(run_test_aid)
	panels.build_chosen.connect(interaction.begin_placement)
	panels.drive_requested.connect(start_driving)
	panels.trade_requested.connect(trade)
	menu.save_folder = save_folder
	menu.save_requested.connect(func(slot: String) -> void:
		var problem := save_to_slot(slot)
		hud.message(tr(problem if problem != "" else "MSG_SAVED"))
		menu.refresh())
	menu.load_requested.connect(func(slot: String) -> void:
		var problem := load_slot(slot)
		if problem == "":
			menu.close()
		hud.message(tr(problem if problem != "" else "MSG_LOADED")))
	menu.opened.connect(panels.close)
	interaction.hud = hud
	interaction.special = _on_special
	panels.eat_requested.connect(eat)
	panels.drop_requested.connect(interaction.drop_good)
	top_view = TopView.new()
	top_view.height_at = map.terrain.height_at
	top_view.player = player
	world.add_child(top_view)
	# nach vorn, damit das bauen seine tasten zuerst bekommt
	world.move_child(top_view, 0)
	top_view.toggled.connect(_on_top_view)
	top_view.blocked = func() -> bool: return menu.is_open or panels.is_open
	top_view.pass_on = _unhandled_input
	menu.closed.connect(top_view.restore)
	panels.closed.connect(top_view.restore)
	interaction.from_above = top_view

	_apply_settings()
	sky.update(clock.hour_float(), clock.season())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_state() -> void:
	state = WorldState.new(catalog)
	for p in map.tree_positions:
		state.trees.append(Vector2(p.x, p.z))
	for p in map.rock_positions:
		state.rocks.append(Vector2(p.x, p.z))
	state.gold_fields = [Terrain.gold_field()]
	state.height_at = map.terrain.height_at
	state.water_at = func(x: float, z: float) -> bool: return absf(x - Terrain.creek_x(z)) < 4.5
	state.bindings_label = settings.bindings.label
	state.wagon_position = Vector2(map.spawn_point().x + 3.0, map.spawn_point().z + 6.0)
	state_view = StateView.new()
	world.add_child(state_view)
	state_view.day_fraction = func() -> float: return clock.hour_float() / 24.0
	state_view.setup(state, map)
	wildlife_view = WildlifeView.new()
	world.add_child(wildlife_view)
	wildlife_view.viewer = func() -> Vector3: return player.position
	wildlife_view.setup(state, map)
	livestock_view = LivestockView.new()
	world.add_child(livestock_view)
	livestock_view.viewer = func() -> Vector3: return player.position
	livestock_view.hour = func() -> float: return clock.hour_float()
	livestock_view.setup(state, map)
	state.wildlife.height_at = map.terrain.height_at
	wagon = Wagon.new()
	world.add_child(wagon)
	_place_wagon()
	interaction = Interaction.new()
	interaction.player = player
	interaction.state = state
	interaction.view = state_view
	interaction.map = map
	world.add_child(interaction)


# --- bewohner ---

func _build_village() -> void:
	tutorial = Tutorial.load_default()
	errors.append_array(tutorial.errors)
	interaction.slot_selected.connect(func() -> void: tutorial.note("slot_changed"))
	population = Population.new(state, Population.load_data())
	population.total_minutes = clock.total_minutes
	_rebuild_nav()
	state.changed.connect(_on_world_changed)
	crowd = Crowd.new()
	crowd.people = population
	crowd.height_at = map.terrain.height_at
	world.add_child(crowd)
	population.arrived.connect(func(r: RefCounted) -> void: hud.message(tr("MSG_ARRIVED").format({"name": r.full_name()}), 5.0))
	population.left.connect(func(r: RefCounted) -> void: hud.message(tr("MSG_LEFT").format({"name": r.full_name()}), 5.0))
	population.paid.connect(func(r: RefCounted, amount: float) -> void: hud.message(tr("MSG_PAID").format({"name": r.first, "money": Economy.text(amount)})))
	population.founded.connect(func(r: RefCounted, building: String) -> void: hud.message(tr("MSG_FOUNDED").format({"name": r.full_name(), "building": tr("BUILDING_" + building)}), 6.0))
	population.closed.connect(func(r: RefCounted, building: String) -> void: hud.message(tr("MSG_CLOSED").format({"name": r.full_name(), "building": tr("BUILDING_" + building)}), 6.0))
	population.taxes_collected.connect(func(total: float) -> void: hud.message(tr("MSG_TAXES").format({"money": Economy.text(total)}), 6.0))
	population.fight.connect(func(event: Dictionary) -> void:
		var key := "MSG_BRAWL"
		if event.shot:
			key = "MSG_SHOT_DEAD" if event.dead else "MSG_SHOT"
		hud.message(tr(key).format({"a": event.names[0], "b": event.names[1]}), 9.0))
	population.bank_notice.connect(func(kind: String, amount: float) -> void: hud.message(tr("MSG_BANK_" + kind).format({"money": Economy.text(amount)}), 8.0))
	population.unpaid.connect(func(r: RefCounted) -> void: hud.message(tr("MSG_UNPAID").format({"name": r.first}), 5.0))


func _rebuild_nav() -> void:
	nav = Nav.new(Placement.EDGE)
	_blocked = {}
	# wasser nur, wenn es sich nicht vermeiden lässt
	for z in range(-int(Placement.EDGE), int(Placement.EDGE) + 1):
		var x := roundi(Terrain.creek_x(z))
		for offset in range(-3, 4):
			nav.set_weight(Vector2(x + offset, z), 4.0)
	for i in state.trees.size():
		if not state.is_felled(i):
			nav.set_circle(state.trees[i], 0.6, true)
	for i in state.rocks.size():
		if state.stones_left(i) > 0:
			nav.set_circle(state.rocks[i], 0.8, true)
	for id: int in state.sites:
		_block_site(id)
	population.find_path = nav.find


func _on_world_changed(kind: String, id: int) -> void:
	match kind:
		"tree":
			nav.set_circle(state.trees[id], 0.6, not state.is_felled(id))
		"rock":
			nav.set_circle(state.rocks[id], 0.8, state.stones_left(id) > 0)
		"site":
			_cover_site(id)
			_block_site(id)
			population.assign_homes()
		"herd":
			_show_herd_events()
		"raid":
			_show_raids()
		"bounty":
			hud.message(tr("MSG_BOUNTY").format({"money": Economy.text(state.ledger.today.get("praemie", 0.0))}), 6.0)


## nachrichten von den koppeln. was nachts im schlaf geschieht, liest man beim aufwachen.
func _news(text: String, seconds: float) -> void:
	if _sleeping:
		_night_news.append(text)
	else:
		hud.message(text, seconds)


## was raubtiere nachts an deinen koppeln getan haben.
func _show_raids() -> void:
	for event: Dictionary in state.predators.log:
		if state.is_private(int(event.site)):
			continue
		if event.guard != "":
			_news(tr("REPELLED_" + event.guard).format({"raider": tr("RAIDER_" + event.species)}), 8.0)
		elif int(event.count) > 0:
			var animals := tr(("ANIMAL_" if int(event.count) == 1 else "ANIMALS_") + event.victim)
			_news(tr("RAID_" + event.species).format({"count": event.count, "animals": animals}) + " " + tr("RAID_NEAR"), 10.0)
	state.predators.log.clear()


## nachwuchs, winterverluste und verhungerte tiere auf deinen koppeln.
func _show_herd_events() -> void:
	for event: Dictionary in state.livestock.log:
		if state.is_private(int(event.site)):
			continue
		_news(tr("MSG_HERD_" + String(event.kind)).format({"count": event.count, "animals": tr("ANIMALS_" + String(event.species))}), 8.0)
	state.livestock.log.clear()


## wo gebaut wird, wachsen kein gras und keine büsche.
func _cover_site(id: int) -> void:
	if not state.sites.has(id):
		map.restore_plants(id)
		return
	var site: RefCounted = state.sites[id]
	var size: Array = catalog.buildings[site.building].size
	map.clear_plants(id, site.position, Vector2(size[0], size[1]), site.yaw)


func _cover_all() -> void:
	for id: int in map.plants.cleared_owners():
		map.restore_plants(id)
	for id: int in state.sites:
		_cover_site(id)


## ein haus mit wänden steht im weg, sobald das erste teil sitzt.
func _block_site(id: int) -> void:
	var wanted: bool = state.sites.has(id) and not state.sites[id].placed.is_empty() and not catalog.buildings[state.sites[id].building].get("fire", false) and not catalog.buildings[state.sites[id].building].has("cart_kg")
	if wanted and not _blocked.has(id):
		var site: RefCounted = state.sites[id]
		var size: Array = catalog.buildings[site.building].size
		_blocked[id] = [site.position, Vector2(size[0], size[1]), site.yaw]
		nav.set_rect(site.position, _blocked[id][1], site.yaw, true)
	elif not wanted and _blocked.has(id):
		nav.set_rect(_blocked[id][0], _blocked[id][1], _blocked[id][2], false)
		_blocked.erase(id)


## bringt die bewohner auf den stand der spieluhr.
func _sync_people() -> void:
	var eye := player.position if not top_view.active else top_view.focus
	population.observer = Vector2(eye.x, eye.z)
	var start := Time.get_ticks_usec()
	population.advance(maxf(clock.total_minutes - population.total_minutes, 0.0))
	_sim_ms = lerpf(_sim_ms, (Time.get_ticks_usec() - start) / 1000.0, 0.05)


func run_test_aid(kind: String) -> void:
	match kind:
		"residents":
			for i in SUMMONED:
				var angle := i * TAU / SUMMONED
				population.add_resident(population.camp() + Vector2(cos(angle), sin(angle)) * 7.0)
		"tutorial":
			tutorial.restart()
			_tutorial_shown = "-"
			settings.tutorial = true
			menu.refresh()
		"skip_tutorial":
			tutorial.index = tutorial.steps.size()
			tutorial.progress = {}
			_tutorial_shown = "-"
		"village":
			population.fill_village(VILLAGE_SIZE)
			hud.message(tr("MSG_TEST_VILLAGE").format({"count": population.count()}), 5.0)
		"load":
			population.clear_test()
			population.spawn_test(LOAD_TEST)
		"clear":
			population.clear_test()
		"material":
			_drop_test_material()
		"hunt":
			_prepare_hunt()
		"predators":
			_prepare_predators()
		"season":
			_skip_season()
		"merchant":
			_call_merchant()
		"tenant":
			_call_tenant()
		"treasury":
			state.town.cash = Economy.cents(state.town.cash + 50.0)
			hud.message(tr("MSG_TEST_TREASURY").format({"money": Economy.text(state.town.cash)}), 5.0)
		"taxes":
			var got := Town.collect(state, population)
			hud.message(tr("MSG_TAXES").format({"money": Economy.text(got.grund + got.gewerbe + got.kopf)}), 6.0)
		"money":
			state.pay("test", TEST_MONEY)
			hud.message(tr("MSG_TEST_MONEY").format({"money": Economy.text(state.money)}), 5.0)
	crowd.clear()


## zum prüfen: gewehr und patronen in die hände, ein wapiti-rudel etwas vor der figur.
func _prepare_hunt() -> void:
	state.inventory.add("gewehr", 1)
	state.inventory.add("patronen", 1)
	state.sync_loadout()
	state.loadout.select_item("gewehr")
	var turn := Basis(Vector3.UP, player.yaw)
	var at := player.position + turn * Vector3(0.0, 0.0, -45.0)
	state.wildlife.add_herd("wapiti", Vector2(at.x, at.z), 4)
	hud.message(tr("MSG_TEST_HUNT").format({"key": settings.bindings.label("use"), "aim": settings.bindings.label("aim")}), 6.0)


## zum prüfen: gewehr in die hand, ein bär und ein wolfsrudel vor der figur.
func _prepare_predators() -> void:
	_prepare_hunt()
	state.wildlife.herds.clear()
	state.wildlife.animals.clear()
	var turn := Basis(Vector3.UP, player.yaw)
	var bear := player.position + turn * Vector3(0.0, 0.0, -45.0)
	var wolves := player.position + turn * Vector3(15.0, 0.0, -75.0)
	state.predators.add_pack("baer", Vector2(bear.x, bear.z), 1, state.day + 2)
	state.predators.add_pack("wolf", Vector2(wolves.x, wolves.z), 4, state.day + 2)
	hud.message(tr("MSG_TEST_PREDATORS"), 6.0)


## zum prüfen: das erste freie grundstück findet sofort jemanden, auch ohne dorf.
func _call_tenant() -> void:
	if Business.plots(state).is_empty():
		hud.message(tr("MSG_NO_PLOT").format({"key": settings.bindings.label("build")}), 5.0)
		return
	if population.founder() == null:
		population.add_resident(population.camp() + Vector2(6.0, 2.0))
	Business.found(state, population, true)


## zum prüfen: heute kommt ein händler, notfalls erst morgen um 9 uhr.
func _call_merchant() -> void:
	var hour := clock.hour_float()
	if hour < Economy.MERCHANT_OPENS or hour >= Economy.MERCHANT_CLOSES:
		var day := clock.day_index() + (1 if hour >= Economy.MERCHANT_CLOSES else 0)
		clock.total_minutes = day * 1440.0 + 9.0 * 60.0
		_last_minutes = clock.total_minutes
		state.new_day(clock.day_index())
		population.skip_to(clock.total_minutes)
	state.merchant = {"day": state.day, "stock": Economy.MERCHANT_STOCK.duplicate()}


## stellt den wagen des händlers hin oder räumt ihn weg.
func _show_merchant() -> void:
	var here := state.merchant_here(clock.hour_float())
	if here and merchant_wagon == null:
		var at := _merchant_spot()
		merchant_wagon = Wagon.new()
		merchant_wagon.set_meta("target", {"kind": "merchant"})
		world.add_child(merchant_wagon)
		merchant_wagon.position = Vector3(at.x, map.terrain.height_at(at.x, at.y), at.y)
		merchant_wagon.reset_physics_interpolation()
		hud.message(tr("MSG_MERCHANT"), 5.0)
	elif not here and merchant_wagon != null:
		merchant_wagon.queue_free()
		merchant_wagon = null


## ein freier platz neben dem planwagen, nicht mitten in einem haus.
func _merchant_spot() -> Vector2:
	for offset: Vector2 in MERCHANT_SPOTS:
		var at := state.wagon_position + offset
		if state.placement_problem("blockhuette", at.x, at.y, 0.0) == "":
			return at
	return state.wagon_position + MERCHANT_SPOTS[0]


## nach dem handel: beim händler sofort, nach bozeman vergehen zwei tage.
func trade(sell: Dictionary, buy: Dictionary, from_merchant: bool) -> void:
	if state.trade(sell, buy, from_merchant) != "":
		return
	if from_merchant:
		hud.message(tr("MSG_TRADED").format({"money": Economy.text(state.money)}), 5.0)
		return
	# unterwegs läuft alles weiter; niemand schaut zu, also gehen die leute gerade
	state.wagon_away = true
	population.observer = Vector2.INF
	for minute in TRIP_MINUTES:
		clock.total_minutes += 1.0
		if clock.day_index() != state.day:
			state.new_day(clock.day_index())
		population.advance(maxf(clock.total_minutes - population.total_minutes, 0.0))
	state.wagon_away = false
	_last_minutes = clock.total_minutes
	for key: String in state.needs.values:
		state.needs.values[key] = maxf(state.needs.values[key], 80.0)
	sky.update(clock.hour_float(), clock.season())
	save_to_slot(SaveGame.next_auto_slot(save_folder))
	hud.message(tr("MSG_TRIP").format({"money": Economy.text(state.money)}), 7.0)


## material für die betriebe, ein paar schritte vor der figur.
func _drop_test_material() -> void:
	var turn := Basis(Vector3.UP, player.yaw)
	var piles := [["stein", 80], ["stamm", 60], ["brett", 140], ["nagelpaket", 12], ["saatgut", 4], ["roheisen", 4], ["kohle", 8]]
	for i in piles.size():
		var at := player.position + turn * Vector3((i - 3) * 2.2, 0.0, -5.0)
		state.drop(piles[i][0], piles[i][1], at.x, at.z)


## zum prüfen: der erste morgen der nächsten jahreszeit. in der zwischenzeit
## arbeitet und isst niemand, aber vorräte verderben.
func _skip_season() -> void:
	var length: int = catalog.days_per_season
	var day := (clock.day_index() / length + 1) * length
	clock.total_minutes = day * 1440.0 + 7.0 * 60.0
	_last_minutes = clock.total_minutes
	state.new_day(clock.day_index())
	population.skip_to(clock.total_minutes)
	sky.update(clock.hour_float(), clock.season())


func _place_wagon() -> void:
	var at := state.wagon_position
	wagon.position = Vector3(at.x, map.terrain.height_at(at.x, at.y), at.y)
	wagon.rotation.y = state.wagon_yaw
	wagon.reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if not errors.is_empty() or not driving:
		return
	if Input.is_action_just_pressed("interact"):
		stop_driving()
		return
	var throttle := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	var steer := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
	# ein gespann dreht nur, wenn es rollt
	wagon.rotation.y = wrapf(wagon.rotation.y + steer * throttle * WAGON_TURN * delta, -PI, PI)
	var forward := Basis(Vector3.UP, wagon.rotation.y) * Vector3.RIGHT
	wagon.move_and_collide(Vector3(forward.x, 0.0, forward.z) * throttle * WAGON_SPEED * delta)
	wagon.position.y = map.terrain.height_at(wagon.position.x, wagon.position.z)
	state.wagon_position = Vector2(wagon.position.x, wagon.position.z)
	state.wagon_yaw = wagon.rotation.y
	_seat_player()
	hud.show_hint(tr("HINT_DRIVING").format({"key": settings.bindings.label("interact")}))


func start_driving() -> void:
	if driving or state.inventory.has_heavy_load():
		if not driving:
			hud.message(tr("MSG_NO_DRIVING_WITH_LOAD"))
		return
	driving = true
	interaction.cancel_placement()
	interaction.enabled = false
	player.input_enabled = false
	player.seated = true
	player.yaw = wrapf(wagon.rotation.y - PI / 2.0, -PI, PI)
	player.pitch = -0.15
	wagon.add_collision_exception_with(player)
	_seat_player()


func stop_driving() -> void:
	if not driving:
		return
	driving = false
	interaction.enabled = true
	player.input_enabled = true
	player.seated = false
	var side := Basis(Vector3.UP, wagon.rotation.y) * Vector3(0.0, 0.0, 2.0)
	var at := wagon.position + side
	player.position = Vector3(at.x, map.terrain.height_at(at.x, at.z) + 0.1, at.z)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	wagon.remove_collision_exception_with(player)


## der kutschbock liegt vorn auf dem wagen.
func _seat_player() -> void:
	player.position = wagon.position + Basis(Vector3.UP, wagon.rotation.y) * Vector3(1.4, 0.9, 0.0)
	player.velocity = Vector3.ZERO


# --- speichern ---

func save_to_slot(slot: String) -> String:
	var at := player.position
	if driving:
		var beside := wagon.position + Basis(Vector3.UP, wagon.rotation.y) * Vector3(0.0, 0.0, 2.0)
		at = Vector3(beside.x, map.terrain.height_at(beside.x, beside.z) + 0.1, beside.z)
	var data := {
		"state": state.to_dict(), "clock": clock.total_minutes, "people": population.to_dict(), "tutorial": tutorial.to_dict(),
		"player": {"x": at.x, "y": at.y, "z": at.z, "yaw": player.yaw, "pitch": player.pitch, "stamina": player.stamina.value},
	}
	return "" if SaveGame.write(save_folder, slot, data) == OK else "SAVE_FAILED"


func load_slot(slot: String) -> String:
	var result := SaveGame.read(save_folder, slot)
	if result.error != "":
		return result.error
	stop_driving()
	interaction.cancel_placement()
	var data: Dictionary = result.data
	state.from_dict(data.state)
	clock.total_minutes = float(data.clock)
	state.day = clock.day_index()
	player.position = Vector3(data.player.x, data.player.y, data.player.z)
	player.velocity = Vector3.ZERO
	player.yaw = float(data.player.yaw)
	player.pitch = float(data.player.pitch)
	player.stamina.value = float(data.player.stamina)
	player.reset_physics_interpolation()
	_place_wagon()
	state_view.rebuild()
	wildlife_view.rebuild()
	livestock_view.rebuild()
	# spielstände aus phase 2 haben noch keine bewohner
	population.total_minutes = clock.total_minutes
	population.from_dict(data.get("people", {}))
	population.total_minutes = clock.total_minutes
	tutorial.from_dict(data.get("tutorial", {}))
	_rebuild_nav()
	_cover_all()
	crowd.clear()
	_last_minutes = clock.total_minutes
	top_view.close()
	return ""


func _on_special(what: Dictionary) -> void:
	match what.kind:
		"water":
			state.needs.drink()
			hud.message(tr("MSG_DRANK"))
		"person":
			tutorial.note("talked")
			panels.open_talk(what.id)
		"wagon":
			tutorial.note("wagon")
			panels.open_storage(state.wagon_storage, "PANEL_WAGON", true)
		"merchant":
			panels.open_trade(true)
		"building":
			var building: Dictionary = catalog.buildings[state.sites[what.site].building]
			if building.get("plot", false) or state.is_private(what.site):
				panels.open_business(what.site)
			elif building.get("bank", false):
				if state.sites[what.site].complete():
					panels.open_bank(what.site)
			elif state.chest_of(what.site) != null:
				panels.open_storage(state.chest_of(what.site), "BUILDING_kiste", false, what.site)
			elif state.storage_of(what.site) != null:
				panels.open_storage(state.storage_of(what.site), "BUILDING_laden" if building.get("shop", false) else "PANEL_SHED", false, what.site)
			elif not state.sites[what.site].field.is_empty():
				panels.open_field(what.site)
			elif not state.station(what.site).is_empty():
				panels.open_station(what.site)
			elif building.has("beds"):
				sleep()
			elif building.get("water", false):
				state.needs.drink()
				hud.message(tr("MSG_DRANK"))


func _unhandled_input(event: InputEvent) -> void:
	if not errors.is_empty() or event.is_echo():
		return
	if event.is_action_pressed("top_view") and not menu.is_open and not panels.is_open and not driving:
		if top_view.active:
			top_view.close()
		else:
			top_view.open(player.position, player.yaw)
		return
	if menu.is_open or panels.is_open or (get_tree().paused and not top_view.paused):
		return
	if event.is_action_pressed("inventory"):
		# von oben ist die übersicht nützlicher als die eigenen taschen
		if top_view.active:
			panels.open_overview()
		else:
			panels.open_inventory()
	elif event.is_action_pressed("build") and not driving:
		panels.open_build()
	elif event.is_action_pressed("quicksave"):
		var problem := save_to_slot("quick")
		hud.message(tr(problem if problem != "" else "MSG_SAVED"))
	elif event.is_action_pressed("quickload"):
		var problem := load_slot("quick")
		hud.message(tr(problem if problem != "" else "MSG_LOADED"))


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## das tutorial: schaut zu, was du tust, und zeigt das nächste ziel.
func _run_tutorial(delta: float) -> void:
	var text := ""
	var title := ""
	if settings.tutorial and not tutorial.finished():
		if not driving and player.input_enabled:
			tutorial.observe_player(Vector2(player.position.x, player.position.z), player.yaw, player.gait)
		var residents: int = population.residents.values().filter(func(r: RefCounted) -> bool: return not r.test).size()
		if not tutorial.update(state, residents, delta).is_empty():
			hud.message(tr("TUT_DONE"), 2.0)
		text = tutorial.text(settings.bindings.label)
		title = tr("TUT_TITLE") + " · " + tr("TUT_STEP").format({"n": tutorial.step_number(), "total": tutorial.total()})
	if text != _tutorial_shown:
		_tutorial_shown = text
		hud.show_tutorial(title, text)


## der fundort fällt auf, wenn man ihn betritt.
func _notice_gold() -> void:
	var inside := Placer.field_at(state, Vector2(player.position.x, player.position.z)) >= 0
	if inside and not _in_gold_field:
		hud.message(tr("MSG_GOLD_FOUND").format({"name": state.gold_fields[0].name}), 7.0)
	_in_gold_field = inside


func _process(delta: float) -> void:
	if not errors.is_empty():
		return
	var fast := Input.is_action_pressed("time_fast")
	clock.advance(delta * (FAST_TIME_FACTOR if fast else 1.0))
	_live(clock.total_minutes - _last_minutes, false)
	_last_minutes = clock.total_minutes
	_sync_people()
	_run_wildlife(delta)
	_notice_gold()
	_run_tutorial(delta)
	if state.needs.values.health <= 0.0:
		collapse()
	if clock.day_index() != state.day:
		state.new_day(clock.day_index())
		save_to_slot(SaveGame.next_auto_slot(save_folder))
	_show_merchant()
	# fährt der fuhrmann, ist der wagen weg: nicht zu sehen und nicht im weg
	state.wagon_busy = driving
	wagon.visible = not state.wagon_away
	wagon.collision_layer = 0 if state.wagon_away else Shapes.WORLD
	interaction.minutes_per_second = 24.0 / settings.day_length * (FAST_TIME_FACTOR if fast else 1.0)
	hud.show_carry(_carry_text())
	sky.update(clock.hour_float(), clock.season())
	hud.show_clock(clock, fast)
	hud.show_stamina(player.stamina.value, player.stamina.maximum, player.stamina.exhausted)
	hud.show_needs(_needs_text())


## das wild merkt, was die figur tut: wie sie geht und wo sie steht.
func _run_wildlife(delta: float) -> void:
	var at := Vector2(player.position.x, player.position.z)
	state.observer = at
	var noise := Wildlife.noise_of(player.gait if not driving else "gehen")
	state.wildlife.update(delta, [{"at": at, "noise": noise}])
	var harm := state.predators.update(delta, at, noise)
	if harm > 0.0:
		state.needs.hurt(harm)
		hud.message(tr("MSG_MAULED").format({"health": ceili(state.needs.values.health)}), 6.0)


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


# --- leben ---

func _live(minutes: float, asleep: bool) -> void:
	if minutes <= 0.0 or minutes > 600.0:
		return
	var outside := Temperature.at(clock.hour_float(), clock.season())
	state.needs.tick(minutes, {"asleep": asleep, "outside": outside, "warm": asleep or is_warm()})
	player.stamina.maximum = player.stamina.full * state.needs.stamina_factor()
	player.stamina.value = minf(player.stamina.value, player.stamina.maximum)
	player.speed_factor = state.needs.speed_factor()


## nah an einem feuer oder in einem gebäude mit betten.
func is_warm() -> bool:
	var here := Vector2(player.position.x, player.position.z)
	for site: RefCounted in state.sites.values():
		if not site.complete():
			continue
		var building: Dictionary = catalog.buildings[site.building]
		if building.get("fire", false) and site.position.distance_to(here) <= WARM_DISTANCE:
			return true
		if building.has("beds") and site.position.distance_to(here) <= float(building.size[0]) / 2.0:
			return true
	return false


func eat(good: String) -> void:
	if not catalog.goods[good].has("food") or state.inventory.remove(good, 1) == 0:
		return
	state.needs.eat(float(catalog.goods[good].food))
	tutorial.note("ate")
	hud.message(tr("MSG_ATE"))


## bis zum morgen schlafen. die zeit läuft in stundenschritten, damit alles mitrechnet.
func sleep() -> void:
	if state.needs.values.rest > 70.0:
		hud.message(tr("MSG_NOT_TIRED"))
		return
	tutorial.note("slept")
	_sleeping = true
	# bis sechs uhr, aber nie kürzer als sechs stunden
	var left := maxf(fposmod(WAKE_HOUR - clock.hour_float(), 24.0) * 60.0, 360.0)
	while left > 0.0:
		var step := minf(left, 60.0)
		clock.total_minutes += step
		_live(step, true)
		_sync_people()
		left -= step
	_last_minutes = clock.total_minutes
	_sleeping = false
	var news := _night_news
	_night_news = []
	# höchstens drei zeilen, die neuesten
	hud.message("\n".join([tr("MSG_SLEPT")] + news.slice(-3)), 2.5 if news.is_empty() else 10.0)


## gesundheit auf null: du wachst am nächsten morgen beim wagen auf (design 5.5).
func collapse() -> void:
	stop_driving()
	top_view.close()
	interaction.cancel_placement()
	state.money = Economy.cents(state.money * 0.9)
	state.inventory.counts.clear()
	clock.total_minutes = (clock.day_index() + 1) * 1440.0 + WAKE_HOUR * 60.0
	_last_minutes = clock.total_minutes
	_sync_people()
	for key: String in ["health", "food", "water", "warmth"]:
		state.needs.values[key] = 60.0
	state.needs.values.rest = 100.0
	var at := wagon.position + Basis(Vector3.UP, wagon.rotation.y) * Vector3(0.0, 0.0, 2.0)
	player.position = Vector3(at.x, map.terrain.height_at(at.x, at.z) + 0.1, at.z)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	hud.message(tr("MSG_COLLAPSED"), 6.0)


## nur was niedrig ist, wird angezeigt.
func _needs_text() -> String:
	var low: Array[String] = []
	for key: String in state.needs.values:
		if state.needs.values[key] < 30.0:
			low.append("%s %d" % [tr("NEED_" + key), ceili(state.needs.values[key])])
	return "   ".join(low)


func _on_top_view(active: bool) -> void:
	if active:
		tutorial.note("top_view")
	menu.keep_mouse_free = active
	hud.crosshair.visible = not active
	player.input_enabled = not active
	interaction.enabled = true
	interaction.cancel_placement()
	if not active:
		player.camera.make_current()


func _on_settings_changed() -> void:
	_apply_settings()
	settings.save_to(settings_path)


func _apply_settings() -> void:
	Display.apply(get_window(), settings)
	clock.real_minutes_per_day = settings.day_length
	player.mouse_sensitivity = settings.mouse_sensitivity
	player.invert_y = settings.invert_y
	player.base_fov = settings.fov
	player.camera.fov = settings.fov
	sky.sun.shadow_enabled = settings.shadows
	# weitere schatten verteilen dieselbe schärfe auf mehr fläche, deshalb gedeckelt
	sky.sun.directional_shadow_max_distance = 120.0 * clampf(settings.view_distance, 0.6, 2.5)
	map.set_view_distance(settings.view_distance)
	crowd.range_factor = settings.view_distance
	hud.set_hint(settings.bindings.label("pause"), settings.bindings.label("perf_overlay"))


func _show_errors() -> void:
	var label := Label.new()
	label.text = "Das Spiel kann nicht starten:\n" + "\n".join(errors)
	label.position = Vector2(40, 40)
	add_child(label)
	for line in errors:
		printerr(line)
