extends "res://tests/test_case.gd"
## preise und miete folgen der amerikanischen preisentwicklung 1865 bis 1905,
## der tagelohn seiner eigenen lohnreihe.

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Economy = preload("res://sim/economy.gd")


func _state() -> WorldState:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = [Vector2(12, 0), Vector2(16, 6)]
	state.rocks = []
	state.wagon_position = Vector2(-30, 0)
	return state


## der erste tag eines jahres
func _first_day(year: int) -> int:
	return (year - 1865) * 60


func test_the_game_starts_with_1865_prices_and_wages() -> void:
	var state := _state()
	eq(state.year(), 1865)
	eq(state.money, 180.0, "startgeld")
	eq(state.wage(), 1.48, "tagelohn eines arbeiters")
	eq(Economy.base(state, "brett"), 0.85, "bauholz im goldlager: 125 $ je 1000 brettfuß")
	eq(Economy.base(state, "mehl"), 2.2)
	eq(Economy.base(state, "nagelpaket"), 0.5)


func test_the_index_follows_the_historical_table() -> void:
	var state := _state()
	for entry: Array in [[1865, 46], [1878, 29], [1896, 25], [1902, 26], [1905, 27], [1930, 27]]:
		state.day = _first_day(entry[0])
		near(state.price_index(), entry[1] / 46.0, 0.0001, "jahr %d" % entry[0])


func test_every_year_of_the_game_is_in_the_table() -> void:
	var catalog := Catalog.load_default()
	eq(catalog.errors, PackedStringArray())
	for year in range(1865, 1906):
		ok(catalog.price_index.has(str(year)), "preisindex fehlt: %d" % year)
		ok(catalog.daily_wage.has(str(year)), "lohn fehlt: %d" % year)


func test_wages_follow_their_own_history() -> void:
	var state := _state()
	# 1865 bis 1880 gemessene arbeiterlöhne, danach mit dem allgemeinen lohnindex fortgeschrieben
	for entry: Array in [[1866, 1.53], [1870, 1.52], [1880, 1.32], [1894, 1.39], [1896, 1.43], [1905, 1.76], [1930, 1.76]]:
		state.day = _first_day(entry[0])
		eq(state.wage(), entry[1], "jahr %d" % entry[0])


func test_prices_and_rent_fall_with_the_index() -> void:
	var state := _state()
	state.day = _first_day(1896)
	near(state.buy_price("mehl"), 2.2 * 25.0 / 46.0 * 1.25, 0.001, "einkauf")
	near(state.sell_price("mehl"), 2.2 * 25.0 / 46.0 * 0.8, 0.001, "verkauf")
	eq(state.indexed(0.25), 0.14, "miete")


func test_a_late_worker_is_paid_the_wage_of_that_year() -> void:
	var state := _state()
	state.day = _first_day(1896)
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = state.day * 1440.0 + 7.0 * 60.0
	var r := people.add_resident(Vector2(0, 0))
	eq(people.hire(r.id, "faellen"), "")
	while people.total_minutes < state.day * 1440.0 + 19.0 * 60.0:
		people.advance(1.0)
	eq(r.money, 1.43, "lohn von 1896")
	eq(state.money, 178.57)


func test_the_valley_price_follows_into_the_next_year() -> void:
	var state := _state()
	state.new_day(_first_day(1866))
	var goal := 0.85 * 44.0 / 46.0
	eq(state.year(), 1866)
	ok(state.price("brett") != 0.85, "der talpreis bewegt sich")
	ok(Economy.base(state, "brett") < 0.85 and is_equal_approx(Economy.base(state, "brett"), goal), "grundpreis 1866")
