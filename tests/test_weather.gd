extends "res://tests/test_case.gd"
## wetter (design 9.23): klima, schnee, schlamm, eis und was es mit figur, pferd und wagen macht.

const Weather = preload("res://sim/weather.gd")
const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")

const DAY := 1440.0
const YEAR := 60


func _weather(start := 1865) -> Weather:
	var weather := Weather.new()
	weather.restart(start)
	return weather


func _run(years: int, start := 1865) -> Dictionary:
	var weather := _weather(start)
	var result := {"wet": [0, 0, 0, 0], "days": [0, 0, 0, 0], "sum": [0.0, 0.0, 0.0, 0.0], "deep": [], "coldest": 99.0, "warmest": -99.0, "kinds": {}, "bad": [], "last_snow_summer": 0.0, "white": 0}
	for day in years * YEAR:
		var season := day % YEAR / 15
		var wet := false
		var deepest := 0.0
		for hour in 24:
			var before := weather.kind
			weather.advance_to(day * DAY + hour * 60.0)
			var t := weather.temperature()
			result.sum[season] += t / 24.0
			result.coldest = minf(result.coldest, t)
			result.warmest = maxf(result.warmest, t)
			result.kinds[weather.kind] = result.kinds.get(weather.kind, 0) + 1
			wet = wet or weather.is_wet()
			if weather.kind != before and weather.is_wet() and before in ["klar", "nebel", "chinook"]:
				result.bad.append(before + " -> " + weather.kind)
			if season == 1 and day % 15 > 4:
				result.last_snow_summer = maxf(result.last_snow_summer, weather.snow)
			deepest = maxf(deepest, weather.snow)
		result.days[season] += 1
		result.wet[season] += int(wet)
		if season == 3:
			result.deep.append(deepest)
			result.white += int(deepest > 3.0)
	return result


func test_forty_years_follow_the_climate_of_bozeman() -> void:
	var run := _run(40)
	var wanted := [0.45, 0.38, 0.33, 0.34]
	var means := [6.1, 17.7, 6.9, -3.8]
	for season in 4:
		near(float(run.wet[season]) / run.days[season], wanted[season], 0.06, "tage mit niederschlag, jahreszeit %d" % season)
		near(run.sum[season] / run.days[season], means[season], 2.0, "mittlere temperatur, jahreszeit %d" % season)
	ok(run.bad.is_empty(), "niederschlag ohne wolken: %s" % [run.bad.slice(0, 3)])
	ok(run.coldest < -24.0 and run.coldest > -46.0, "kälteste stunde: %.1f" % run.coldest)
	ok(run.warmest > 31.0 and run.warmest < 41.0, "wärmste stunde: %.1f" % run.warmest)
	for kind: String in Weather.KINDS:
		ok(run.kinds.get(kind, 0) > 0, "kommt nie vor: " + kind)
	eq(run.last_snow_summer, 0.0, "im juli und august liegt kein schnee")
	ok(run.white > 0.6 * run.deep.size(), "im winter liegt meist schnee: %d von %d tagen" % [run.white, run.deep.size()])
	run.deep.sort()
	var middle: float = run.deep[run.deep.size() / 2]
	ok(middle > 6.0 and middle < 35.0, "übliche schneehöhe im winter: %.0f cm" % middle)
	ok(run.deep[-1] > 45.0 and run.deep[-1] < 200.0, "höchster schnee: %.0f cm" % run.deep[-1])


func test_the_first_day_is_clear_and_free_of_snow() -> void:
	var weather := _weather(7)
	weather.advance_to(7.0 * 60.0)
	eq([weather.kind, weather.snow], ["klar", 0.0], "erster morgen")


func test_the_same_seed_gives_the_same_weather() -> void:
	var a := _weather(5)
	var b := _weather(5)
	a.advance_to(30 * DAY)
	for hour in 30 * 24 + 1:
		b.advance_to(hour * 60.0)
	eq([a.kind, a.snow, a.temperature()], [b.kind, b.snow, b.temperature()], "in einem sprung wie in schritten")
	var c := _weather(6)
	c.advance_to(30 * DAY)
	ok(c.temperature() != a.temperature(), "anderer zufall, anderes wetter")


func test_saved_weather_goes_on_the_same() -> void:
	var a := _weather(9)
	a.advance_to(50 * DAY)
	var b := Weather.new()
	b.from_dict(JSON.parse_string(JSON.stringify(a.to_dict())), 50 * DAY)
	a.advance_to(58 * DAY)
	b.advance_to(58 * DAY)
	eq(b.kind, a.kind, "art")
	near(b.snow, a.snow, 0.01, "schnee")
	near(b.temperature(), a.temperature(), 0.01, "temperatur")


func test_old_saves_get_the_weather_of_the_last_days() -> void:
	var snowy := 0
	for start in 10:
		var weather := _weather(start)
		weather.from_dict({}, 55 * DAY)
		snowy += int(weather.snow > 0.0)
	ok(snowy >= 7, "mitten im winter liegt auch dann schnee: %d von 10" % snowy)


func test_snow_melts_and_makes_mud_that_frost_hardens() -> void:
	var weather := _weather()
	weather.force("bewoelkt", 10.0)
	weather.snow = 20.0
	weather.advance_to(weather.minutes + 6 * 60.0)
	ok(weather.snow < 15.0 and weather.snow > 5.0, "getaut: %.1f" % weather.snow)
	ok(weather.wet > 0.2, "nass: %.2f" % weather.wet)
	weather.snow = 0.0
	weather.wet = 1.0
	near(weather.walk_factor(), 0.8, 0.01, "schlamm bremst um ein fünftel")
	weather.force("klar", -10.0)
	near(weather.walk_factor(), 1.0, 0.01, "gefroren trägt der boden")


func test_deep_snow_slows_the_wagon_most() -> void:
	var weather := _weather()
	weather.force("klar", -5.0)
	eq([weather.walk_factor(), weather.horse_factor(), weather.wagon_factor()], [1.0, 1.0, 1.0], "ohne schnee")
	weather.snow = 60.0
	near(weather.walk_factor(), 0.55, 0.01, "zu fuß")
	ok(weather.horse_factor() > weather.walk_factor(), "das pferd kommt besser durch")
	ok(weather.wagon_factor() < weather.walk_factor(), "der wagen schlechter")
	weather.snow = 5000.0
	ok(weather.wagon_factor() >= 0.4, "nie ganz fest")


func test_wind_and_rain_feel_colder() -> void:
	var weather := _weather()
	weather.force("klar", 3.0)
	ok(weather.felt(false) > 0.0, "ruhig und trocken: %.1f" % weather.felt(false))
	weather.force("regen", 3.0)
	ok(weather.felt(false) < 0.0, "im regen kühlt man aus")
	ok(weather.felt(true) > 0.0, "unter dem dach nicht")
	weather.force("schneesturm", -12.0)
	near(weather.felt(false), -20.0, 0.1, "wind")


func test_the_creek_freezes_in_cold_weeks_and_thaws() -> void:
	var weather := _weather()
	for hour in 24 * 8:
		weather.force("klar", -12.0)
		weather.advance_to(weather.minutes + 60.0)
	ok(weather.ice > 0.9, "zugefroren: %.2f" % weather.ice)
	for hour in 24 * 4:
		weather.force("klar", 8.0)
		weather.advance_to(weather.minutes + 60.0)
	eq(weather.ice, 0.0, "aufgetaut")


func test_the_winter_of_1886_was_hard() -> void:
	var state := WorldState.new(Catalog.load_default())
	ok(state.livestock.is_hard(1886), "der große winter 1886/87")
	var sums := [0.0, 0.0]
	for start in 12:
		var calm := _weather(start)
		var hard := _weather(start)
		hard.is_hard = func(_year: int) -> bool: return true
		for hour in range(46 * 24, 60 * 24):
			calm.advance_to(hour * 60.0)
			hard.advance_to(hour * 60.0)
			sums[0] += calm.temperature() / (12 * 14 * 24)
			sums[1] += hard.temperature() / (12 * 14 * 24)
	ok(sums[1] < sums[0] - 3.0, "deutlich kälter: %.1f statt %.1f" % [sums[1], sums[0]])


func test_the_state_keeps_its_weather() -> void:
	var state := WorldState.new(Catalog.load_default())
	state.weather.advance_to(50 * DAY)
	state.weather.snow = 33.0
	var again := WorldState.new(Catalog.load_default())
	again.day = 50
	again.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	near(again.weather.snow, 33.0, 0.01, "schnee im spielstand")


# --- im spiel ---

func _main() -> Node:
	var main: Node = preload("res://main.tscn").instantiate()
	main.settings_path = "user://settings_weather_test.cfg"
	main.save_folder = "user://saves_weather_test"
	tree.root.add_child(main)
	for i in 10:
		await tree.physics_frame
	await tree.process_frame
	return main


func test_a_roof_keeps_the_rain_out() -> void:
	var state := WorldState.new(Catalog.load_default())
	var id := state.start_site("blockhuette", 0.0, 0.0, 0.3)
	ok(state.roof_over(Vector2.ZERO) == null, "der bauplatz hat noch kein dach")
	state.finish_site(id)
	ok(state.roof_over(Vector2(0.5, 0.5)) != null, "in der hütte")
	ok(state.roof_over(Vector2(8.0, 0.0)) == null, "daneben")
	var fire := state.start_site("lagerfeuer", 20.0, 0.0, 0.0)
	state.finish_site(fire)
	ok(state.roof_over(Vector2(20.0, 0.0)) == null, "ein lagerfeuer hat kein dach")


func test_cold_rain_wears_you_down_and_a_roof_helps() -> void:
	var main := await _main()
	main.state.weather.force("regen", 2.0)
	main.state.needs.values.warmth = 50.0
	main._live(60.0, false)
	ok(main.state.needs.values.warmth < 50.0, "im regen kühlt man aus")
	var at: Vector3 = main.player.position
	main.state.finish_site(main.state.start_site("vorratsschuppen", at.x, at.z, 0.0))
	var before: float = main.state.needs.values.warmth
	main._live(60.0, false)
	ok(main.state.needs.values.warmth > before, "unter dem dach nicht")
	main.free()


func test_deep_snow_slows_the_player() -> void:
	var main := await _main()
	main.state.weather.force("klar", -2.0)
	main.state.weather.snow = 60.0
	main._live(1.0, false)
	near(main.player.speed_factor, 0.55, 0.02, "tiefschnee")
	main.free()


func test_the_clock_line_names_weather_and_temperature() -> void:
	var main := await _main()
	main.state.weather.force("schneefall", -4.2)
	await tree.process_frame
	await tree.process_frame
	ok("Schneefall, −4 °C" in main.hud.clock_line(), main.hud.clock_line())
	main.free()


func test_sleeping_and_travelling_carry_the_weather_along() -> void:
	var main := await _main()
	main.state.needs.values.rest = 10.0
	main.sleep()
	near(main.state.weather.minutes, main.clock.total_minutes, 1.0, "nach dem schlafen")
	main._skip_season()
	near(main.state.weather.minutes, main.clock.total_minutes, 1.0, "nach dem sprung")
	main.free()


func test_the_view_follows_the_weather() -> void:
	var main := await _main()
	main.state.weather.force("schneesturm", -15.0)
	for i in 400:
		main.weather_view.update(0.05, main.state.weather, 1.0, null)
	ok(main.weather_view.now.fog > 0.03, "dichter schnee nimmt die sicht: %s" % [main.weather_view.now])
	ok(main.weather_view.flakes.visible and not main.weather_view.drops.visible, "flocken statt tropfen")
	main.sky.update(12.0, main.clock.season(), main.weather_view.now)
	ok(main.sky.environment.fog_density > 0.03, "nebel im himmel")
	var gloomy: float = main.sky.sun.light_energy
	main.state.weather.force("klar", 10.0)
	for i in 900:
		main.weather_view.update(0.05, main.state.weather, 1.0, null)
	main.sky.update(12.0, main.clock.season(), main.weather_view.now)
	ok(main.sky.sun.light_energy > gloomy * 3.0, "die sonne kommt durch")
	ok(not main.weather_view.flakes.visible, "keine flocken mehr")
	main.free()


## der kasten mit tropfen und flocken muss beim springenden nullpunkt weiterlaufen.
func test_the_box_of_drops_fits_the_moving_origin() -> void:
	near(fmod(512.0, preload("res://world/weather_view.gd").BOX), 0.0, 0.001, "kasten teilt 512 m")


func test_every_weather_has_a_name() -> void:
	preload("res://core/texts.gd").install("res://data/texte_de.json", "de")
	for kind: String in Weather.KINDS:
		ok(tree.root.tr("WEATHER_" + kind) != "WEATHER_" + kind, "name fehlt: " + kind)
	eq(Weather.errors().size(), 0, "datei")
