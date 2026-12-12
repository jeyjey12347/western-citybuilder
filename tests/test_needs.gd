extends "res://tests/test_case.gd"

const Needs = preload("res://sim/needs.gd")
const Temperature = preload("res://sim/temperature.gd")
const GameClock = preload("res://sim/game_clock.gd")

const MILD := {"asleep": false, "outside": 15.0, "warm": false}


func _hours(needs: Needs, hours: float, context: Dictionary = MILD) -> void:
	for i in int(hours * 60.0):
		needs.tick(1.0, context)


func test_hunger_thirst_and_tiredness_per_hour() -> void:
	var n := Needs.new()
	_hours(n, 10.0)
	near(n.values.food, 60.0, 0.1, "hunger −4 je stunde")
	near(n.values.water, 40.0, 0.1, "durst −6 je stunde")
	near(n.values.rest, 50.0, 0.1, "müdigkeit −5 je stunde")
	near(n.values.health, 100.0, 0.1, "gesund")


func test_sleeping_restores_rest_and_slows_hunger() -> void:
	var n := Needs.new()
	n.values.rest = 10.0
	_hours(n, 5.0, {"asleep": true, "outside": 15.0, "warm": true})
	near(n.values.rest, 70.0, 0.1, "+12 je stunde")
	near(n.values.food, 90.0, 0.1, "halber hunger")


func test_thirst_hurts_and_food_and_warmth_heal() -> void:
	var n := Needs.new()
	n.values.water = 0.0
	_hours(n, 2.0)
	near(n.values.health, 94.0, 0.1, "−3 je stunde ohne wasser")
	n.values.water = 100.0
	_hours(n, 2.0)
	near(n.values.health, 98.0, 0.1, "+2 je stunde")


func test_cold_nights_without_shelter_cost_warmth_then_health() -> void:
	var n := Needs.new()
	_hours(n, 4.0, {"asleep": false, "outside": -5.0, "warm": false})
	ok(n.values.warmth < 60.0, "wärme: %.1f" % n.values.warmth)
	_hours(n, 8.0, {"asleep": false, "outside": -5.0, "warm": false})
	ok(n.values.health < 100.0, "kälte schadet nicht")
	_hours(n, 3.0, {"asleep": false, "outside": -5.0, "warm": true})
	ok(n.values.warmth > 50.0, "am feuer nicht warm")


func test_easy_difficulty_halves_hunger() -> void:
	var n := Needs.new()
	n.rate = 0.5
	_hours(n, 10.0)
	near(n.values.food, 80.0, 0.1, "halb so schnell")


func test_effects() -> void:
	var n := Needs.new()
	eq([n.stamina_factor(), n.speed_factor()], [1.0, 1.0], "gesund")
	n.values.food = 0.0
	n.values.rest = 0.0
	eq([n.stamina_factor(), n.speed_factor()], [0.5, 0.7], "hungrig und müde")


func test_temperature_follows_season_and_hour() -> void:
	var seasons: Array = GameClock.load_default().data.seasons
	near(Temperature.at(15.0, seasons[1]), seasons[1].temp_day, 0.1, "sommernachmittag")
	near(Temperature.at(3.0, seasons[3]), seasons[3].temp_night, 0.1, "winternacht")
	ok(Temperature.at(3.0, seasons[0]) < 5.0, "frühlingsnacht kühl")


func test_needs_survive_saving() -> void:
	var n := Needs.new()
	_hours(n, 3.0)
	var copy := Needs.new()
	copy.from_dict(n.to_dict())
	eq(copy.values, n.values, "werte")


func test_no_healing_from_zero() -> void:
	var n := Needs.new()
	n.values.health = 0.0
	_hours(n, 1.0)
	eq(n.values.health, 0.0, "wer zusammengebrochen ist, heilt nicht von selbst")


func test_above_freezing_nobody_gets_cold() -> void:
	var n := Needs.new()
	_hours(n, 8.0, {"asleep": false, "outside": 3.0, "warm": false})
	eq(n.values.warmth, 100.0, "design 5.1: wärme sinkt erst unter 0 °c")
