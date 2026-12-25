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
const HorseBody = preload("res://world/horse_body.gd")
const ShiftGait = preload("res://sim/shift_gait.gd")
const Shapes = preload("res://world/shapes.gd")
const Economy = preload("res://sim/economy.gd")
const Interaction = preload("res://player/interaction.gd")
const Panels = preload("res://ui/panels.gd")
const Terrain = preload("res://world/terrain.gd")
const Valley = preload("res://world/valley.gd")
const Hardship = preload("res://sim/hardship.gd")
const Journey = preload("res://sim/journey.gd")
const Placer = preload("res://sim/placer.gd")
const Tutorial = preload("res://sim/tutorial.gd")
const SaveGame = preload("res://sim/save_game.gd")
const Weather = preload("res://sim/weather.gd")
const FireView = preload("res://world/fire_view.gd")
const ShotView = preload("res://world/shot_view.gd")
const Upkeep = preload("res://sim/upkeep.gd")
const Disease = preload("res://sim/disease.gd")
const Blaze = preload("res://sim/blaze.gd")
const WeatherView = preload("res://world/weather_view.gd")
const Daylight = preload("res://sim/daylight.gd")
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
const DISASTERS: Array[String] = ["hail", "flood", "drought", "frost"]
## so viel gibt die testhilfe je druck
const TEST_MONEY := 100.0
const MERCHANT_SPOTS: Array[Vector2] = [Vector2(-1.0, 7.0), Vector2(8.0, 1.0), Vector2(-9.0, 0.0), Vector2(0.0, -8.0), Vector2(9.0, 9.0), Vector2(-10.0, 9.0), Vector2(0.0, 14.0)]

## weiter geht es nicht
const WORLD_EDGE := 7400.0
## steiler als das (27°) zieht das gespann den wagen nicht
const WAGON_CLIMB := 0.5
## so weit darf die figur vom nullpunkt der darstellung weg, dann rückt die welt nach (design 17.2)
const SHIFT_AT := 1000.0
const SHIFT_STEP := 512.0

var settings_path := Settings.PATH
var save_folder := "user://saves"
var catalog: Catalog
var state: WorldState
var state_view: StateView
var fire_view: FireView
var shot_view: ShotView
var wildlife_view: WildlifeView
var livestock_view: LivestockView
var weather_view: WeatherView
## womit das wetter anfängt; 0 = jedes spiel anders
var weather_seed := 0
var _last_weather := "klar"
var _creek_high := false
var _disaster := -1
var _sleeping := false
var _night_news: Array[String] = []
var wagon: Wagon
## der wagen des händlers, solange er da ist
var merchant_wagon: Wagon
var interaction: Interaction
var panels: Panels
var driving := false
var horse_body: HorseBody
var riding := false
var _reins: ShiftGait
var _saddle_bob := 0.0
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
## das tal um die mitte herum
var valley: Valley
## ohne fenster wird vom tal nur der feste boden geladen
var show_valley := DisplayServer.get_name() != "headless"
var _next_place := 0
var _at_edge := false
var _follow_timer := 0.0
## ferne bauplätze, unter denen das gras schon weg ist
var _covered_far := {}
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
	weather_view = WeatherView.new()
	add_child(weather_view)
	map = TestMap.new()
	map.standalone = false
	world.add_child(map)
	map.build()
	valley = Valley.new()
	world.add_child(valley)
	valley.setup(map.terrain, map.paint, map.water_material, show_valley, map.ground_material)
	player = Player.new()
	player.setup(movement.data)
	player.spawn = map.spawn_point()
	player.position = player.spawn
	player.yaw = map.spawn_yaw()
	player.floor_at = map.terrain.height_at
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
	panels.temperature = func() -> float: return state.weather.temperature()
	interaction.crowd = crowd
	perf.extra = func() -> String: return tr("PERF_PEOPLE").format({"count": population.count(), "near": crowd.near_count, "mid": crowd.mid_count, "ms": "%.2f" % _sim_ms})
	menu.test_requested.connect(run_test_aid)
	panels.build_chosen.connect(interaction.begin_placement)
	panels.drive_requested.connect(start_driving)
	panels.trade_requested.connect(trade)
	panels.travel_requested.connect(travel)
	panels.traveller = func() -> Dictionary: return {"at": Vector2(player.position.x, player.position.z), "yaw": player.yaw}
	panels.pace = func() -> float: return 24.0 / settings.day_length
	panels.now = func() -> float: return clock.total_minutes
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
	_jump_weather()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_state() -> void:
	state = WorldState.new(catalog)
	# tests ohne fenster brauchen immer dasselbe wetter
	if weather_seed != 0:
		state.weather.restart(weather_seed)
	elif DisplayServer.get_name() != "headless":
		state.weather.restart(randi())
	for p in map.tree_positions:
		state.trees.append(Vector2(p.x, p.z))
	for p in map.rock_positions:
		state.rocks.append(Vector2(p.x, p.z))
	state.gold_fields = [Terrain.gold_field()]
	state.landmarks = Terrain.places()
	state.height_at = map.terrain.height_at
	state.water_at = func(x: float, z: float) -> bool: return absf(x - Terrain.creek_x(z)) < 4.5
	state.creek_gap = func(x: float, z: float) -> float: return absf(x - Terrain.creek_x(z))
	state.bindings_label = settings.bindings.label
	state.wagon_position = Vector2(map.spawn_point().x + 3.0, map.spawn_point().z + 6.0)
	state.home_camp = state.wagon_position
	state.wildlife.zone_at = map.terrain.zone_at
	valley.connect_state(state, catalog, func() -> float: return clock.hour_float() / 24.0)
	state_view = StateView.new()
	world.add_child(state_view)
	state_view.day_fraction = func() -> float: return clock.hour_float() / 24.0
	state_view.setup(state, map)
	fire_view = FireView.new()
	fire_view.state = state
	fire_view.view = state_view
	world.add_child(fire_view)
	shot_view = ShotView.new()
	shot_view.state = state
	shot_view.view = state_view
	world.add_child(shot_view)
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
	state.horse.position = state.wagon_position + WorldState.HORSE_SPOT
	horse_body = HorseBody.new()
	world.add_child(horse_body)
	_place_horse()
	interaction = Interaction.new()
	interaction.player = player
	interaction.state = state
	interaction.view = state_view
	interaction.map = map
	interaction.shot_view = shot_view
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
		_news(tr("MSG_HERD_" + String(event.kind)).format({"count": event.count, "animals": tr(("ANIMAL_" if int(event.count) == 1 else "ANIMALS_") + String(event.species))}), 8.0)
	state.livestock.log.clear()


## wo gebaut wird, wachsen kein gras und keine büsche.
func _cover_site(id: int) -> void:
	if not state.sites.has(id):
		map.restore_plants(id)
		valley.near.resow(Vector2(player.position.x, player.position.z), 60.0)
		return
	var site: RefCounted = state.sites[id]
	if not Terrain.is_home(site.position.x, site.position.y):
		if not _covered_far.has(id):
			_covered_far[id] = true
			valley.near.resow(site.position, 40.0)
		return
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
		"travel":
			_travel_next()
		"season":
			_skip_season()
		"weather":
			_next_weather()
		"disaster":
			_next_disaster()
		"fire":
			_light_fire()
		"age":
			_age_buildings()
		"range":
			_shooting_range()
		"sick":
			_make_herds_sick()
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


## zum prüfen: alle waffen geladen in die taschen und eine zielscheibe 20 m vor der figur.
func _shooting_range() -> void:
	state.inventory.add("patronen", 5)
	for weapon: String in state.catalog.weapons:
		if state.inventory.count(weapon) == 0:
			state.inventory.add(weapon, 1)
		while state.load_round(weapon) == "":
			pass
	state.sync_loadout()
	# fünf werkzeuge und vier waffen passen genau in die leiste, die patronen gehen in den rucksack
	for weapon: String in state.catalog.weapons:
		if state.loadout.slot_of(weapon) >= state.loadout.HOTBAR and state.loadout.slot_of("patronen") >= 0:
			state.loadout.move(state.loadout.slot_of(weapon), state.loadout.slot_of("patronen"))
	var at := player.position + Basis(Vector3.UP, player.yaw) * Vector3(0.0, 0.0, -20.0)
	state.finish_site(state.start_site("zielscheibe", at.x, at.z, player.yaw))
	hud.message(tr("MSG_TEST_RANGE").format({"aim": settings.bindings.label("aim"), "reload": settings.bindings.label("reload")}), 7.0)


## zum prüfen: gewehr und patronen in die hände, ein wapiti-rudel etwas vor der figur.
func _prepare_hunt() -> void:
	state.inventory.add("gewehr", 1)
	state.inventory.add("patronen", 1)
	state.load_round("gewehr")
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
		var at := state.wagon_camp() + offset
		if state.placement_problem("blockhuette", at.x, at.y, 0.0) == "":
			return at
	return state.wagon_camp() + MERCHANT_SPOTS[0]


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
	var days := Hardship.trip_days(state)
	for minute in days * 1440:
		clock.total_minutes += 1.0
		if clock.day_index() != state.day:
			state.new_day(clock.day_index())
		population.advance(maxf(clock.total_minutes - population.total_minutes, 0.0))
	state.wagon_away = false
	_last_minutes = clock.total_minutes
	for key: String in state.needs.values:
		state.needs.values[key] = maxf(state.needs.values[key], 80.0)
	_jump_weather()
	save_to_slot(SaveGame.next_auto_slot(save_folder))
	hud.message(tr("MSG_TRIP").format({"days": days, "money": Economy.text(state.money)}), 7.0)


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
	_jump_weather()


## nach schlaf, reise oder zeitsprung: wetter nachrechnen und sofort zeigen.
func _jump_weather() -> void:
	state.weather.advance_to(clock.total_minutes)
	_last_weather = state.weather.kind
	weather_view.settle(state.weather)
	sky.update(clock.hour_float(), clock.season(), weather_view.now)


func _run_weather(delta: float) -> void:
	var weather := state.weather
	weather.advance_to(clock.total_minutes)
	if weather.kind != _last_weather:
		_last_weather = weather.kind
		match weather.kind:
			"schneesturm":
				hud.message(tr("MSG_BLIZZARD"), 8.0)
			"gewitter":
				hud.message(tr("MSG_STORM"), 4.0)
			"chinook":
				if weather.snow > 3.0:
					hud.message(tr("MSG_CHINOOK"), 6.0)
	var eye := player.position if not top_view.active else top_view.focus
	var above := state.roof_over(Vector2(eye.x, eye.z))
	var size: Array = catalog.buildings[above.building].size if above != null else [0.0, 0.0]
	weather_view.shift = world.position
	weather_view.update(delta, weather, Daylight.factor(Daylight.sun_elevation(clock.hour_float(), clock.season())),
		[above.position, Vector2(size[0], size[1]), above.yaw] if above != null else null)


## zum prüfen: reihum hagel, hochwasser, eine dürrewoche und eine frostnacht, mit allen folgen.
func _next_disaster() -> void:
	_disaster = (_disaster + 1) % DISASTERS.size()
	var day := {"mean": 18.0, "rain": 0, "storm": 0, "hail": false, "flood": 0.0}
	match DISASTERS[_disaster]:
		"hail":
			day.hail = true
			state.weather.force("gewitter", 20.0)
		"flood":
			day.flood = 1.0
			state.weather.force("regen", 10.0)
			state.weather.flow = Weather.FLOOD + 0.6
		"drought":
			day.mean = 27.0
			state.weather.force("klar", 30.0)
			for site: RefCounted in state.sites.values():
				if not site.field.is_empty():
					site.field.water = 0.2
		"frost":
			day.mean = -18.0
			state.weather.force("klar", -20.0)
	state.weather.yesterday = day
	Hardship.new_day(state)
	if DISASTERS[_disaster] == "frost":
		Hardship.heat(state, population, state.day)
	_jump_weather()
	hud.message(tr("MSG_TEST_WEATHER").format({"weather": tr("DISASTER_" + DISASTERS[_disaster])}), 4.0)


## was das wetter seit gestern angerichtet hat, das neueste zuletzt.
func _show_weather_news() -> void:
	for event: Dictionary in state.weather_log:
		_news(tr("WEATHER_NEWS_" + event.kind).format(event), 9.0)
	state.weather_log.clear()
	var high := state.weather.flow > Weather.FLOOD * 0.85
	if high and not _creek_high:
		_news(tr("WEATHER_NEWS_flood_near"), 7.0)
	_creek_high = high


## feuer, einsturz und was davon übrig ist.
func _show_fire_news() -> void:
	for event: Dictionary in state.fire_log:
		if event.near:
			_news(tr("FIRE_NEWS_" + event.kind).format({"building": tr("BUILDING_" + event.get("building", "")), "name": event.get("name", "")}), 9.0)
	state.fire_log.clear()


## zum prüfen: das haus, das der figur am nächsten steht, fängt feuer.
func _light_fire() -> void:
	var here := Vector2(player.position.x, player.position.z)
	var best: RefCounted = null
	for site: RefCounted in state.near_sites():
		if Blaze.burnable(state, site) and site.burning <= 0.0 and (best == null or site.position.distance_to(here) < best.position.distance_to(here)):
			best = site
	if best == null:
		hud.message(tr("MSG_TEST_NO_HOUSE"), 4.0)
		return
	Blaze.ignite(state, best.id)


## zum prüfen: räude und rauschbrand auf deinen koppeln. fehlen die tiere, kommen welche dazu.
func _make_herds_sick() -> void:
	var own: Array = state.livestock.herd_sites(state).filter(func(s: RefCounted) -> bool: return not state.is_private(s.id))
	if own.is_empty():
		hud.message(tr("MSG_TEST_NO_HERD"), 4.0)
		return
	for site: RefCounted in own:
		site.herd.schaf = maxi(int(site.herd.schaf), 10)
		site.herd.rind = maxi(int(site.herd.rind), 4)
		site.herd.scab = 0.3
		site.herd.seen = true
		site.herd.safe = 0
		site.herd.shots = 0
		state.livestock.note(site, "scab", "schaf", ceili(0.3 * int(site.herd.schaf)))
		Disease.outbreak(state, site)


## zum prüfen: alle gebäude sind auf einen schlag vierzig punkte schlechter.
func _age_buildings() -> void:
	for site: RefCounted in state.sites.values():
		if Upkeep.ages(site):
			Upkeep.wear(state, site, minf(40.0, site.condition - 1.0))
	hud.message(tr("MSG_TEST_AGE"), 4.0)


func _weather_text() -> String:
	var degrees := roundi(state.weather.temperature())
	var text := tr("HUD_WEATHER").format({"weather": tr("WEATHER_" + state.weather.kind), "degrees": ("−%d" % -degrees) if degrees < 0 else str(degrees)})
	return text + (tr("HUD_SNOW").format({"depth": roundi(state.weather.snow)}) if state.weather.snow >= 1.0 else "")


## zum prüfen: reihum jede art von wetter, mit passender temperatur und schneehöhe.
func _next_weather() -> void:
	var kind: String = Weather.KINDS[(Weather.KINDS.find(state.weather.kind) + 1) % Weather.KINDS.size()]
	var degrees: float = {"schneefall": -4.0, "schneesturm": -16.0, "chinook": 9.0}.get(kind, NAN)
	state.weather.force(kind, degrees)
	if kind == "schneefall":
		state.weather.snow = maxf(state.weather.snow, 6.0)
	elif kind == "schneesturm":
		state.weather.snow = maxf(state.weather.snow, 40.0)
	_jump_weather()
	hud.message(tr("MSG_TEST_WEATHER").format({"weather": tr("WEATHER_" + kind)}), 4.0)


func _place_wagon() -> void:
	var at := state.wagon_position
	wagon.position = Vector3(at.x, map.terrain.height_at(at.x, at.y), at.y)
	wagon.rotation.y = state.wagon_yaw
	wagon.reset_physics_interpolation()


## hält die figur nahe am nullpunkt der darstellung, damit weit draußen nichts zittert.
## alle regeln rechnen mit weltkoordinaten (`position` unter `World`), davon merken sie nichts.
func _follow_with_origin() -> void:
	var shown := player.position + world.position
	if Vector2(shown.x, shown.z).length() < SHIFT_AT:
		return
	world.position = -Vector3(roundf(player.position.x / SHIFT_STEP), 0.0, roundf(player.position.z / SHIFT_STEP)) * SHIFT_STEP
	world.reset_physics_interpolation()


func _keep_in_valley() -> void:
	var inside := Vector2(clampf(player.position.x, -WORLD_EDGE, WORLD_EDGE), clampf(player.position.z, -WORLD_EDGE, WORLD_EDGE))
	var outside := inside != Vector2(player.position.x, player.position.z)
	if outside:
		player.position.x = inside.x
		player.position.z = inside.y
		if not _at_edge:
			hud.message(tr("MSG_WORLD_EDGE"), 4.0)
	_at_edge = outside


## setzt die figur (und ihr pferd) an einen anderen ort im tal.
func travel_to(at: Vector2) -> void:
	stop_driving()
	dismount(true)
	top_view.close()
	player.position = Vector3(at.x, map.terrain.height_at(at.x, at.y) + 0.1, at.y)
	player.velocity = Vector3.ZERO
	state.horse.position = at + Vector2(-2.5, 1.5)
	state.horse.coming = false
	state.horse.path.clear()
	_place_horse()
	_arrive()


## reise über die karte (design 9.25): die zeit läuft stück für stück, das dorf lebt weiter.
func travel(id: String) -> void:
	var goal := Journey.goal(state, id)
	var from := Vector2(player.position.x, player.position.z)
	var trouble := "TRAVEL_DRIVING" if driving else ("TRAVEL_CLOSE" if goal.is_empty() else Journey.problem(state, from, goal.stand))
	if trouble != "":
		hud.message(tr(trouble), 4.0)
		return
	var mounted := riding or Journey.with_horse(state, from)
	var horse_at := state.horse.position
	dismount(true)
	top_view.close()
	population.observer = Vector2.INF
	_sleeping = true
	var trip := Journey.new(state, from.distance_to(goal.stand), mounted, 24.0 / settings.day_length)
	while not trip.over():
		var step := trip.step(clock.total_minutes)
		if step.minutes <= 0.0:
			break
		clock.total_minutes += step.minutes
		_live(step.minutes, step.asleep)
		if clock.day_index() != state.day:
			state.new_day(clock.day_index())
		population.advance(maxf(clock.total_minutes - population.total_minutes, 0.0))
		state.survey.walk(from.lerp(goal.stand, trip.share()))
	_last_minutes = clock.total_minutes
	travel_to(from.lerp(goal.stand, trip.share()))
	if not mounted:
		state.horse.position = horse_at
		_place_horse()
	_sleeping = false
	_night_news.clear()
	_jump_weather()
	save_to_slot(SaveGame.next_auto_slot(save_folder))
	var hours := trip.spent / 60.0
	hud.message(tr(trip.trouble) if trip.trouble != "" else tr("MSG_TRAVELLED").format({"place": panels.goal_name(goal), "time": panels._duration(hours)}), 8.0)


## nach einem sprung: nullpunkt nachziehen und sofort boden unter die füße.
func _arrive() -> void:
	_follow_with_origin()
	valley.update(Vector2(player.position.x, player.position.z))
	player.reset_physics_interpolation()


## zum prüfen: der reihe nach zu den besonderen orten.
func _travel_next() -> void:
	var places := Terrain.places()
	travel_to(places[_next_place % places.size()].at)
	_next_place += 1
	hud.message(tr("MSG_TEST_TRAVEL"), 4.0)


func _notice_places() -> void:
	var here := Vector2(player.position.x, player.position.z)
	state.survey.walk(here)
	for place: Dictionary in state.landmarks:
		if not state.known_places.has(place.id) and here.distance_to(place.at) <= float(place.radius):
			state.known_places[place.id] = state.day
			hud.message(tr("PLACE_FOUND_" + place.id), 7.0)


func _compass() -> String:
	var here := Vector2(player.position.x, player.position.z)
	for site: RefCounted in state.burning():
		if state.fire_alarm and state.is_near(site.position):
			var there: Vector2 = site.position - here
			return tr("HUD_FIRE_BUCKET" if state.bucket else "HUD_FIRE").format({"building": tr("BUILDING_" + site.building), "far": roundi(there.length()), "way": tr(_direction(there))})
	if Terrain.is_home(here.x, here.y):
		return ""
	var way := state.wagon_position - here
	var look := Basis(Vector3.UP, player.yaw) * Vector3.FORWARD
	return tr("HUD_COMPASS").format({"look": tr(_direction(Vector2(look.x, look.z))), "far": ("%.1f km" % (way.length() / 1000.0)).replace(".", ",") if way.length() >= 1000.0 else "%d m" % (roundi(way.length() / 10.0) * 10), "way": tr(_direction(way))})


## norden ist -z.
static func _direction(way: Vector2) -> String:
	return "DIR_%d" % posmod(roundi(atan2(way.x, -way.y) / (PI / 4.0)), 8)


func _physics_process(delta: float) -> void:
	if not errors.is_empty():
		return
	_keep_in_valley()
	_follow_with_origin()
	if riding:
		_ride(delta)
	else:
		_horse_alone(delta)
	if not driving:
		return
	if Input.is_action_just_pressed("interact"):
		stop_driving()
		return
	var throttle := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	var steer := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
	# ein gespann dreht nur, wenn es rollt
	wagon.rotation.y = wrapf(wagon.rotation.y + steer * throttle * WAGON_TURN * delta, -PI, PI)
	var forward := Basis(Vector3.UP, wagon.rotation.y) * Vector3.RIGHT
	var way := Vector2(forward.x, forward.z) * signf(throttle)
	var climb := map.terrain.height_at(wagon.position.x + way.x * 2.0, wagon.position.z + way.y * 2.0) - map.terrain.height_at(wagon.position.x, wagon.position.z)
	if climb / 2.0 > WAGON_CLIMB:
		hud.message(tr("MSG_WAGON_STEEP"), 2.0)
	else:
		wagon.move_and_collide(Vector3(forward.x, 0.0, forward.z) * throttle * WAGON_SPEED * state.weather.wagon_factor() * delta)
	wagon.position.x = clampf(wagon.position.x, -WORLD_EDGE, WORLD_EDGE)
	wagon.position.z = clampf(wagon.position.z, -WORLD_EDGE, WORLD_EDGE)
	wagon.position.y = map.terrain.height_at(wagon.position.x, wagon.position.z)
	var was_near := state.is_near(state.wagon_position)
	state.wagon_position = Vector2(wagon.position.x, wagon.position.z)
	if state.is_near(state.wagon_position):
		state.home_camp = state.wagon_position
	elif was_near:
		hud.message(tr("MSG_WAGON_LEAVES"), 7.0)
	state.wagon_yaw = wagon.rotation.y
	_seat_player()
	hud.show_hint(tr("HINT_DRIVING").format({"key": settings.bindings.label("interact")}))


# --- pferd ---

func _place_horse() -> void:
	var at := state.horse.position
	horse_body.position = Vector3(at.x, map.terrain.height_at(at.x, at.y), at.y)
	horse_body.rotation.y = state.horse.yaw
	horse_body.reset_physics_interpolation()


## ohne reiter: kommt auf den ruf, geht durch oder steht.
func _horse_alone(delta: float) -> void:
	var horse := state.horse
	var from := horse.position
	horse.wander(delta)
	if horse.bolting > 0.0:
		# auf der flucht hält es an, was im weg steht
		var way := horse.position - from
		horse_body.move_and_collide(Vector3(way.x, 0.0, way.y))
		horse.position = Vector2(horse_body.position.x, horse_body.position.z)
	horse_body.position = Vector3(horse.position.x, map.terrain.height_at(horse.position.x, horse.position.y), horse.position.y)
	horse_body.rotation.y = horse.yaw
	horse_body.animate(delta, horse.speed)


func _ride(delta: float) -> void:
	if Input.is_action_just_pressed("interact"):
		dismount()
		return
	var horse := state.horse
	var throttle := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	var steer := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
	var ahead := horse.forward() * (1.0 if throttle >= 0.0 else -1.0)
	var here := horse.position
	var ground := {
		"water": state.water_at.call(here.x, here.y),
		"grade": map.terrain.height_at(here.x + ahead.x, here.y + ahead.y) - map.terrain.height_at(here.x, here.y),
		"going": state.weather.horse_factor(),
	}
	var before := horse.yaw
	var fresh := not horse.stamina.exhausted
	horse.ride(delta, throttle, steer, _reins.tick(delta, Input.is_action_pressed("jog")), ground)
	if fresh and horse.stamina.exhausted:
		hud.message(tr("MSG_HORSE_TIRED"), 4.0)
	# der blick dreht mit dem pferd, die maus sieht sich darüber hinaus frei um
	player.yaw = wrapf(player.yaw + angle_difference(before, horse.yaw), -PI, PI)
	horse_body.rotation.y = horse.yaw
	var forward := horse.forward()
	var hit := horse_body.move_and_collide(Vector3(forward.x, 0.0, forward.y) * horse.speed * delta)
	if hit != null:
		var wall := hit.get_normal()
		horse.speed *= 1.0 - absf(Vector2(wall.x, wall.z).dot(forward))
		horse_body.move_and_collide(hit.get_remainder().slide(wall) * Vector3(1.0, 0.0, 1.0))
	var edge := WORLD_EDGE
	horse.position = Vector2(clampf(horse_body.position.x, -edge, edge), clampf(horse_body.position.z, -edge, edge))
	horse_body.position = Vector3(horse.position.x, map.terrain.height_at(horse.position.x, horse.position.y), horse.position.y)
	_saddle_bob = horse_body.animate(delta, horse.speed)
	_sit_on_horse()
	hud.show_hint(tr("HINT_RIDING").format({"key": settings.bindings.label("interact"), "jog": settings.bindings.label("jog"), "bags": settings.bindings.label("horse")}))


## im sattel: die augen sind gut 2,3 m über dem boden.
func _sit_on_horse() -> void:
	player.position = horse_body.position + Basis(Vector3.UP, horse_body.rotation.y) * Vector3(-0.05, 0.0, 0.0) + Vector3(0.0, 0.95 + _saddle_bob, 0.0)
	player.velocity = Vector3.ZERO


func mount() -> void:
	if riding or driving:
		return
	if state.inventory.has_heavy_load():
		hud.message(tr("MSG_NO_RIDING_WITH_LOAD"))
		return
	riding = true
	_reins = ShiftGait.new(0.35)
	state.horse.coming = false
	state.horse.path.clear()
	state.horse.bolting = 0.0
	state.horse.speed = 0.0
	interaction.cancel_placement()
	interaction.enabled = false
	player.input_enabled = false
	player.seated = true
	player.yaw = wrapf(state.horse.yaw - PI / 2.0, -PI, PI)
	player.pitch = -0.1
	horse_body.add_collision_exception_with(player)
	_sit_on_horse()
	player.reset_physics_interpolation()


## `at_once` auch aus vollem lauf (laden, bewusstlos).
func dismount(at_once: bool = false) -> void:
	if not riding:
		return
	if not at_once and absf(state.horse.speed) > 2.5:
		hud.message(tr("MSG_HORSE_SLOW_DOWN"))
		return
	riding = false
	state.horse.speed = 0.0
	interaction.enabled = true
	player.input_enabled = true
	player.seated = false
	player.position = _beside_horse()
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	horse_body.remove_collision_exception_with(player)


## links absitzen, wie es üblich ist; steht dort etwas, rechts, hinten oder vorn.
func _beside_horse() -> Vector3:
	var first := Vector3.ZERO
	for side: Vector3 in [Vector3(0.0, 0.0, -1.2), Vector3(0.0, 0.0, 1.2), Vector3(-2.0, 0.0, 0.0), Vector3(2.2, 0.0, 0.0)]:
		var at := horse_body.position + Basis(Vector3.UP, horse_body.rotation.y) * side
		at.y = map.terrain.height_at(at.x, at.z) + 0.1
		if first == Vector3.ZERO:
			first = at
		if not player.test_move(Transform3D(Basis(), at + world.position + Vector3(0.0, 0.3, 0.0)), Vector3.ZERO):
			return at
	return first


## pfeifen: es sucht sich einen weg um häuser und bäume.
func call_horse() -> void:
	var here := Vector2(player.position.x, player.position.z)
	var problem := state.horse.call_to(here)
	if problem == "":
		# die wegsuche kennt nur die mitte; draußen kommt es geradeaus
		if population.reachable(here) and population.reachable(state.horse.position):
			var way := nav.find(state.horse.position, here)
			if not way.is_empty():
				state.horse.path = way
	hud.message(tr(problem if problem != "" else "MSG_HORSE_COMES"))


func open_horse() -> void:
	panels.open_storage(state.horse.bags, "PANEL_HORSE")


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
	elif riding:
		at = _beside_horse()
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
	dismount(true)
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
	_place_horse()
	_covered_far = {}
	valley.near.reset()
	_arrive()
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
	_jump_weather()
	return ""


func _on_special(what: Dictionary) -> void:
	match what.kind:
		"water":
			state.needs.drink()
			hud.message(tr("MSG_DRANK"))
		"person":
			tutorial.note("talked")
			panels.open_talk(what.id)
		"horse":
			mount()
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
	if event.is_action_pressed("top_view") and not menu.is_open and not panels.is_open and not driving and not riding:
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
	elif event.is_action_pressed("map"):
		panels.open_map()
	elif event.is_action_pressed("build") and not driving and not riding:
		panels.open_build()
	elif event.is_action_pressed("horse") and not top_view.active and not driving:
		if riding or interaction.target.get("kind", "") == "horse":
			open_horse()
		else:
			call_horse()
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
	_run_weather(delta)
	_show_weather_news()
	_show_fire_news()
	fire_view.daylight = Daylight.factor(Daylight.sun_elevation(clock.hour_float(), clock.season()))
	sky.update(clock.hour_float(), clock.season(), weather_view.now)
	hud.show_clock(clock, fast, _weather_text())
	hud.show_stamina(player.stamina.value, player.stamina.maximum, player.stamina.exhausted)
	valley.update(Vector2(player.position.x, player.position.z))
	_notice_places()
	hud.show_compass(_compass())
	hud.show_horse(riding, state.horse.stamina.value, state.horse.stamina.maximum, state.horse.stamina.exhausted)
	hud.show_needs(_needs_text())


## das wild merkt, was die figur tut: wie sie geht und wo sie steht.
func _run_wildlife(delta: float) -> void:
	var at := Vector2(player.position.x, player.position.z)
	state.observer = at
	_follow_timer -= delta
	if _follow_timer <= 0.0:
		_follow_timer = 1.0
		state.wildlife.follow(at)
	var gait := player.gait
	if driving:
		gait = "gehen"
	elif riding:
		gait = state.horse.gait
	var noise := Wildlife.noise_of(gait)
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
	state.weather.advance_to(clock.total_minutes)
	var outside := state.weather.felt(state.roof_over(Vector2(player.position.x, player.position.z)) != null)
	state.needs.tick(minutes, {"asleep": asleep, "outside": outside, "warm": asleep or is_warm()})
	player.stamina.maximum = player.stamina.full * state.needs.stamina_factor()
	player.stamina.value = minf(player.stamina.value, player.stamina.maximum)
	player.speed_factor = state.needs.speed_factor() * state.weather.walk_factor()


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
	if _village_burns():
		hud.message(tr("MSG_NO_SLEEP_FIRE"), 4.0)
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
		if _village_burns():
			break
	_last_minutes = clock.total_minutes
	# wer vom feuer geweckt wird, liest das sofort, alles andere am morgen
	_sleeping = not _village_burns()
	_show_fire_news()
	_sleeping = false
	_jump_weather()
	if _village_burns():
		_night_news.clear()
		return
	var news := _night_news
	_night_news = []
	# höchstens drei zeilen, die neuesten
	hud.message("\n".join([tr("MSG_SLEPT")] + news.slice(-3)), 2.5 if news.is_empty() else 10.0)


func _village_burns() -> bool:
	return state.fire_alarm and state.has_fire()


## gesundheit auf null: du wachst am nächsten morgen beim wagen auf (design 5.5).
func collapse() -> void:
	stop_driving()
	dismount(true)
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
	# das pferd findet allein heim
	if state.horse.position.distance_to(state.wagon_position) > 100.0:
		state.horse.position = state.wagon_position + WorldState.HORSE_SPOT
		_place_horse()
	_arrive()
	_jump_weather()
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
	map.ground_material.set_detail(settings.ground_detail)
	# weitere schatten verteilen dieselbe schärfe auf mehr fläche, deshalb gedeckelt
	sky.sun.directional_shadow_max_distance = 120.0 * clampf(settings.view_distance, 0.6, 2.5)
	map.set_view_distance(settings.view_distance)
	valley.set_view_distance(settings.view_distance)
	crowd.range_factor = settings.view_distance
	hud.set_hint(settings.bindings.label("pause"), settings.bindings.label("perf_overlay"))


func _show_errors() -> void:
	var label := Label.new()
	label.text = "Das Spiel kann nicht starten:\n" + "\n".join(errors)
	label.position = Vector2(40, 40)
	add_child(label)
	for line in errors:
		printerr(line)
