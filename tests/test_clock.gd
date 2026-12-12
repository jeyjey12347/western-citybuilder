extends "res://tests/test_case.gd"

const GameClock = preload("res://sim/game_clock.gd")
const Daylight = preload("res://sim/daylight.gd")


func _clock() -> GameClock:
	return GameClock.new(GameClock.load_default().data)


func test_starts_spring_1865_at_seven() -> void:
	var c := _clock()
	eq([c.year(), c.season_id(), c.day_of_season(), c.hour(), c.minute()], [1865, "fruehling", 1, 7, 0], "start")


func test_one_real_second_is_one_game_minute_by_default() -> void:
	var c := _clock()
	c.advance(90.0)
	eq([c.hour(), c.minute()], [8, 30], "nach 90 s")


func test_small_frame_steps_add_up() -> void:
	var c := _clock()
	for i in 3600:
		c.advance(1.0 / 60.0)
	eq([c.hour(), c.minute()], [8, 0], "nach 60 s in bildern")


func test_day_length_is_adjustable() -> void:
	var c := _clock()
	c.real_minutes_per_day = 48.0
	c.advance(120.0)
	eq([c.hour(), c.minute()], [8, 0], "halbes tempo")


func test_midnight_starts_the_next_day() -> void:
	var c := _clock()
	c.advance(17.0 * 60.0)
	eq([c.day_of_season(), c.hour(), c.minute()], [2, 0, 0], "mitternacht")


func test_fifteen_days_make_a_season_and_sixty_a_year() -> void:
	var c := _clock()
	c.advance(15.0 * 1440.0)
	eq([c.year(), c.season_id(), c.day_of_season()], [1865, "sommer", 1], "nach 15 tagen")
	c.advance(45.0 * 1440.0)
	eq([c.year(), c.season_id(), c.day_of_season()], [1866, "fruehling", 1], "nach 60 tagen")


func test_noon_is_bright_and_midnight_dark_in_every_season() -> void:
	for season: Dictionary in GameClock.load_default().data.seasons:
		var noon := (float(season.sunrise) + float(season.sunset)) / 2.0
		near(Daylight.sun_elevation(noon, season), season.noon_elevation, 0.5, season.id + " mittag")
		near(Daylight.factor(Daylight.sun_elevation(noon, season)), 1.0, 0.001, season.id + " hell")
		near(Daylight.factor(Daylight.sun_elevation(0.5, season)), 0.0, 0.001, season.id + " dunkel")


func test_sun_crosses_the_horizon_at_sunrise_and_sunset() -> void:
	var summer: Dictionary = GameClock.load_default().data.seasons[1]
	near(Daylight.sun_elevation(5.0, summer), 0.0, 0.1, "aufgang")
	near(Daylight.sun_elevation(21.0, summer), 0.0, 0.1, "untergang")
	ok(Daylight.sun_elevation(4.5, summer) < 0.0, "vor aufgang unter dem horizont")
	ok(Daylight.sun_elevation(5.5, summer) > 0.0, "nach aufgang darüber")


func test_elevation_has_no_jumps() -> void:
	var winter: Dictionary = GameClock.load_default().data.seasons[3]
	var last := Daylight.sun_elevation(0.0, winter)
	for i in range(1, 241):
		var now := Daylight.sun_elevation(fmod(i / 10.0, 24.0), winter)
		ok(absf(now - last) < 3.0, "sprung bei %.1f uhr" % (i / 10.0))
		last = now
