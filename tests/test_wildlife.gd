extends "res://tests/test_case.gd"
## wild und jagd: bestand je art, vermehrung, scheues verhalten, schuss (design 9.14).

const Catalog = preload("res://sim/catalog.gd")
const Wildlife = preload("res://sim/wildlife.gd")

var _catalog: Catalog = Catalog.load_default()


func _wild() -> Wildlife:
	var wild := Wildlife.new(_catalog.wildlife)
	wild.populate(Vector2.INF)
	return wild


## ein leeres gebiet für gezielte versuche: bestand da, aber noch keine sichtbaren tiere.
func _empty() -> Wildlife:
	var wild := Wildlife.new(_catalog.wildlife)
	for species: String in wild.species:
		wild.stock[species] = int(wild.species[species].start)
	return wild


func _modes(wild: Wildlife, species: String) -> Array:
	return wild.herds.values().filter(func(herd: Dictionary) -> bool: return herd.species == species).map(func(herd: Dictionary) -> String: return herd.mode)


func test_data_names_the_three_species_with_sources_for_yield() -> void:
	eq(_catalog.errors.size(), 0, "daten ohne fehler")
	var wild := _wild()
	for species: String in ["wapiti", "maultierhirsch", "gabelbock"]:
		ok(wild.species.has(species), "art fehlt: " + species)
	eq(wild.species.wapiti.meat, 7, "wapiti: 74 kg boden-fleisch = 7 einheiten")
	eq(wild.species.maultierhirsch.meat, 2, "maultierhirsch: 22 kg")
	eq(wild.species.gabelbock.meat, 2, "gabelbock: 20 kg")
	for species: String in wild.species:
		eq(wild.species[species].hide, 1, "ein tier, eine haut: " + species)
	ok(not wild.species.has("bison"), "bison gab es im tal 1865 nicht mehr")


func test_population_starts_with_the_stock_and_shows_only_a_few() -> void:
	var wild := _wild()
	for species: String in wild.species:
		eq(wild.stock[species], int(wild.species[species].start), "bestand " + species)
		eq(wild.visible(species), mini(wild.stock[species], int(wild.species[species].show)), "sichtbar " + species)
		ok(wild.visible(species) < wild.stock[species], "sichtbar ist eine stichprobe: " + species)


func test_births_follow_the_formula_once_a_year_in_summer() -> void:
	var wild := _empty()
	wild.stock.wapiti = 100
	wild.on_season(0)
	eq(wild.stock.wapiti, 100, "im frühling keine geburten")
	wild.on_season(1)
	var cap := float(wild.species.wapiti.cap)
	var expected := 100 + int(floor(100.0 * 0.20 * (1.0 - 100.0 / cap)))
	eq(wild.stock.wapiti, expected, "geburten = bestand * 20 % * (1 - bestand / grenze)")
	var after: int = wild.stock.wapiti
	wild.on_season(2)
	wild.on_season(3)
	eq(wild.stock.wapiti, after, "sonst keine geburten")


func test_the_rest_of_a_birth_is_carried_to_the_next_year() -> void:
	var wild := _empty()
	wild.stock.wapiti = 7
	var years := 0
	var cap := float(wild.species.wapiti.cap)
	for year in 5:
		wild.on_season(1)
		years += 1
	# ohne mitgeführten rest wären es jedes jahr nur 1 (floor von 1,37)
	ok(wild.stock.wapiti >= 7 + 8, "mit rest mehr als ein tier pro jahr, war " + str(wild.stock.wapiti))
	ok(wild.stock.wapiti <= int(cap), "nie über der grenze")


func test_stock_never_exceeds_the_cap() -> void:
	var wild := _empty()
	var cap := int(wild.species.gabelbock.cap)
	wild.stock.gabelbock = cap
	wild.on_season(1)
	eq(wild.stock.gabelbock, cap, "an der grenze keine geburten")
	for year in 80:
		wild.on_season(1)
	ok(wild.stock.gabelbock <= cap, "nie über der grenze")


func test_a_lone_animal_has_no_young_and_an_empty_area_stays_empty() -> void:
	var wild := _empty()
	wild.stock.wapiti = 1
	wild.stock.maultierhirsch = 0
	for year in 10:
		wild.on_season(1)
	eq(wild.stock.wapiti, 1, "ein einzelnes tier bekommt keine jungen")
	eq(wild.stock.maultierhirsch, 0, "ein leeres gebiet bleibt leer")


func test_wapiti_come_down_into_the_valley_in_winter() -> void:
	var wild := _wild()
	for season in [0, 1, 2]:
		wild.on_season(season)
		wild.new_day(Vector2.INF)
		for herd: Dictionary in wild.herds.values():
			if herd.species == "wapiti":
				eq(Wildlife.zone_of(herd.x), "hang", "wapiti am hang, jahreszeit %d" % season)
	wild.on_season(3)
	wild.new_day(Vector2.INF)
	for herd: Dictionary in wild.herds.values():
		if herd.species == "wapiti":
			eq(Wildlife.zone_of(herd.x), "tal", "wapiti im winter im tal")


func test_deer_stay_at_the_forest_edge_and_pronghorn_on_the_prairie() -> void:
	var wild := _wild()
	for season in [3, 0, 1, 2]:
		wild.on_season(season)
		wild.new_day(Vector2.INF)
		for herd: Dictionary in wild.herds.values():
			if herd.species == "maultierhirsch":
				eq(Wildlife.zone_of(herd.x), "hang", "maultierhirsch am hang")
			if herd.species == "gabelbock":
				eq(Wildlife.zone_of(herd.x), "tal", "gabelbock im tal")


func test_herd_notices_a_slow_walker_late_and_flees_when_close() -> void:
	var wild := _empty()
	wild.add_herd("wapiti", Vector2(100.0, 0.0), 4)
	wild.update(0.1, [{"at": Vector2(-100.0, 0.0), "noise": 1.0}])
	eq(_modes(wild, "wapiti"), ["graze"], "200 m: es weidet")
	wild.update(0.1, [{"at": Vector2(100.0 - 80.0, 0.0), "noise": 1.0}])
	eq(_modes(wild, "wapiti"), ["alert"], "80 m: aufmerksam")
	wild.update(0.1, [{"at": Vector2(100.0 - 40.0, 0.0), "noise": 1.0}])
	eq(_modes(wild, "wapiti"), ["flee"], "40 m: flucht")


func test_a_jogger_is_noticed_from_farther_away_than_a_walker() -> void:
	var walker := _empty()
	walker.add_herd("wapiti", Vector2(100.0, 0.0), 4)
	walker.update(0.1, [{"at": Vector2(40.0, 0.0), "noise": 1.0}])
	var jogger := _empty()
	jogger.add_herd("wapiti", Vector2(100.0, 0.0), 4)
	jogger.update(0.1, [{"at": Vector2(40.0, 0.0), "noise": 1.6}])
	eq(_modes(walker, "wapiti"), ["alert"], "60 m im gehen: nur aufmerksam")
	eq(_modes(jogger, "wapiti"), ["flee"], "60 m im joggen: flucht")


func test_fleeing_herd_runs_away_and_calms_down_after_twenty_seconds() -> void:
	var wild := _empty()
	wild.add_herd("gabelbock", Vector2(90.0, 0.0), 3)
	var threat := {"at": Vector2(60.0, 0.0), "noise": 1.0}
	wild.update(0.1, [threat])
	var herd: Dictionary = wild.herds.values()[0]
	var start_x: float = herd.x
	for step in 30:
		wild.update(0.1, [threat])
	ok(herd.x > start_x + 20.0, "gabelbock sprintet in drei sekunden weit weg, x=" + str(herd.x))
	for step in 260:
		wild.update(0.1, [])
	eq(herd.mode, "graze", "nach 20 s ohne bedrohung weidet es wieder")


func test_a_shot_scares_every_herd_within_250_meters_even_when_it_misses() -> void:
	var wild := _empty()
	wild.spread_degrees = 0.0
	wild.add_herd("wapiti", Vector2(100.0, 0.0), 4)
	wild.add_herd("maultierhirsch", Vector2(-120.0, 40.0), 2)
	var result := wild.shoot(Vector3(0.0, 1.6, 0.0), Vector3(0.0, 0.0, 1.0))
	ok(not result.hit, "in die luft")
	eq(_modes(wild, "wapiti"), ["flee"], "der knall scheucht die herde")
	eq(_modes(wild, "maultierhirsch"), ["flee"], "und die andere auch")
	var far := _empty()
	far.add_herd("wapiti", Vector2(100.0, 0.0), 4)
	far.shoot(Vector3(-300.0, 1.6, 0.0), Vector3(0.0, 0.0, 1.0))
	eq(_modes(far, "wapiti"), ["graze"], "400 m entfernt hört man es nicht")


func test_a_hit_kills_the_animal_and_lowers_the_stock() -> void:
	var wild := _empty()
	wild.spread_degrees = 0.0
	wild.add_herd("wapiti", Vector2(100.0, 0.0), 1)
	var before: int = wild.stock.wapiti
	var id: int = wild.animals.keys()[0]
	var at := wild.position_of(id)
	var body := Vector3(at.x, wild.species.wapiti.height * 0.5, at.y)
	var origin := Vector3(0.0, 1.6, 0.0)
	var result := wild.shoot(origin, (body - origin).normalized())
	ok(result.hit, "treffer auf 100 m")
	eq(result.species, "wapiti", "art")
	near(result.distance, 100.0, 1.0, "entfernung")
	eq(wild.stock.wapiti, before - 1, "der bestand sinkt um eins")
	ok(not wild.animals.has(id), "das tier ist weg")
	eq(wild.herds.size(), 0, "die leere herde auch")


func test_a_shot_beside_the_animal_misses() -> void:
	var wild := _empty()
	wild.spread_degrees = 0.0
	wild.add_herd("wapiti", Vector2(100.0, 0.0), 1)
	var before: int = wild.stock.wapiti
	var origin := Vector3(0.0, 1.6, 0.0)
	var dir := Vector3(100.0, 0.8, 0.0).rotated(Vector3.UP, deg_to_rad(5.0)).normalized()
	ok(not wild.shoot(origin, dir).hit, "5° daneben bei 100 m sind 9 m")
	eq(wild.stock.wapiti, before, "bestand gleich")


func test_range_and_the_nearest_animal_count() -> void:
	var wild := _empty()
	wild.spread_degrees = 0.0
	wild.max_range = 150.0
	wild.add_herd("wapiti", Vector2(200.0, 0.0), 1)
	var id: int = wild.animals.keys()[0]
	var body := Vector3(200.0, wild.species.wapiti.height * 0.5, 0.0)
	# aus der hocke, damit die schusslinie flach über dem boden liegt
	var origin := Vector3(0.0, 0.8, 0.0)
	ok(not wild.shoot(origin, (body - origin).normalized()).hit, "200 m sind zu weit")
	wild.max_range = 350.0
	wild.add_herd("maultierhirsch", Vector2(120.0, 0.0), 1)
	var result := wild.shoot(origin, (body - origin).normalized())
	ok(result.hit, "treffer")
	eq(result.species, "maultierhirsch", "das nähere tier in der schusslinie fällt zuerst")
	ok(wild.animals.has(id), "das hintere lebt")


func test_spread_makes_distant_shots_miss_sometimes() -> void:
	var hits := 0
	for trial in 40:
		var wild := _empty()
		wild.rng.seed = 100 + trial
		wild.add_herd("gabelbock", Vector2(140.0, 0.0), 1)
		var id: int = wild.animals.keys()[0]
		var at := wild.position_of(id)
		var body := Vector3(at.x, wild.species.gabelbock.height * 0.5, at.y)
		var origin := Vector3(-140.0, 1.6, 0.0)
		if wild.shoot(origin, (body - origin).normalized()).hit:
			hits += 1
	ok(hits > 8 and hits < 36, "auf 280 m trifft man oft, aber nicht immer: %d von 40" % hits)


func _hits_at(distance: float, scale: float) -> int:
	var hits := 0
	for trial in 60:
		var wild := _empty()
		wild.rng.seed = 500 + trial
		wild.add_herd("wapiti", Vector2(distance, 0.0), 1)
		var id: int = wild.animals.keys()[0]
		var at := wild.position_of(id)
		var body := Vector3(at.x, wild.species.wapiti.height * 0.5, at.y)
		var origin := Vector3(0.0, 1.6, 0.0)
		if wild.shoot(origin, (body - origin).normalized(), scale).hit:
			hits += 1
	return hits


func test_shooting_from_the_hip_is_far_less_accurate_than_aiming() -> void:
	var aimed := _hits_at(100.0, 1.0)
	var hip := _hits_at(100.0, 15.0)
	ok(aimed >= 55, "mit kimme und korn trifft man auf 100 m fast immer: %d von 60" % aimed)
	ok(hip < aimed - 20, "aus der hüfte trifft man auf 100 m viel seltener: %d gegen %d" % [hip, aimed])
	ok(_hits_at(15.0, 15.0) >= 50, "auf 15 m trifft man auch aus der hüfte")


func test_the_sample_is_refilled_from_the_stock_the_next_day() -> void:
	var wild := _wild()
	wild.spread_degrees = 0.0
	var shown := wild.visible("wapiti")
	var id: int = wild.animals.keys().filter(func(key: int) -> bool: return wild.animals[key].species == "wapiti")[0]
	wild.kill(id)
	eq(wild.visible("wapiti"), shown - 1, "sofort fehlt es")
	wild.new_day(Vector2.INF)
	eq(wild.visible("wapiti"), shown, "am nächsten tag kommt ein tier aus dem bestand nach")
	eq(wild.stock.wapiti, int(wild.species.wapiti.start) - 1, "der bestand bleibt um eins kleiner")


func test_hunting_hard_empties_the_area_for_good() -> void:
	var wild := _wild()
	var killed := 0
	for round in 400:
		wild.new_day(Vector2.INF)
		for id: int in wild.animals.keys():
			if wild.animals[id].species == "gabelbock":
				wild.kill(id)
				killed += 1
		if wild.stock.gabelbock <= 0:
			break
	eq(wild.stock.gabelbock, 0, "leergeschossen")
	for year in 20:
		wild.on_season(1)
		wild.new_day(Vector2.INF)
	eq(wild.stock.gabelbock, 0, "es kommt nichts nach")
	eq(wild.visible("gabelbock"), 0, "und es ist nichts zu sehen")
	ok(killed >= int(wild.species.gabelbock.start), "so viele geschossen, wie da waren")
	ok(wild.stock.wapiti > 0, "die anderen arten bleiben")


func test_light_hunting_is_sustainable() -> void:
	var wild := _wild()
	var start: int = wild.stock.wapiti
	for year in 20:
		for season in [0, 1, 2, 3]:
			wild.on_season(season)
			wild.new_day(Vector2.INF)
		var ids: Array = wild.animals.keys().filter(func(key: int) -> bool: return wild.animals[key].species == "wapiti")
		if not ids.is_empty():
			wild.kill(ids[0])
	ok(wild.stock.wapiti >= start, "ein tier im jahr schadet dem bestand nicht, ist %d von %d" % [wild.stock.wapiti, start])


func test_save_and_load_keep_stock_carry_and_herds() -> void:
	var wild := _wild()
	wild.stock.wapiti = 7
	wild.on_season(1)
	var data := wild.to_dict()
	var copy := Wildlife.new(_catalog.wildlife)
	copy.from_dict(JSON.parse_string(JSON.stringify(data)))
	eq(copy.stock.wapiti, wild.stock.wapiti, "bestand")
	near(copy.carry.wapiti, wild.carry.wapiti, 0.0001, "rest")
	eq(copy.animals.size(), wild.animals.size(), "tiere")
	eq(copy.herds.size(), wild.herds.size(), "herden")
	var id: int = wild.animals.keys()[0]
	near(copy.position_of(id).x, wild.position_of(id).x, 0.001, "ort")
	copy.from_dict({})
	ok(copy.stock.wapiti > 0, "alte spielstände ohne wild: bestand aus den daten")


func test_noise_follows_the_gait() -> void:
	near(Wildlife.noise_of("ducken"), 0.5, 0.001, "ducken")
	near(Wildlife.noise_of("stehen"), 0.6, 0.001, "stehen")
	near(Wildlife.noise_of("arbeiten"), 0.8, 0.001, "arbeiten")
	near(Wildlife.noise_of("gehen"), 1.0, 0.001, "gehen")
	near(Wildlife.noise_of("joggen"), 1.6, 0.001, "joggen")
	near(Wildlife.noise_of("sprinten"), 2.4, 0.001, "sprinten")
	near(Wildlife.noise_of("unbekannt"), 1.0, 0.001, "sonst wie gehen")
