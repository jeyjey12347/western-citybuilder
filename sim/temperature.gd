extends RefCounted
## aussentemperatur: am wärmsten um 15 uhr, am kältesten um 3 uhr.


static func at(hour: float, season: Dictionary) -> float:
	var mean := (float(season.temp_day) + float(season.temp_night)) / 2.0
	var swing := (float(season.temp_day) - float(season.temp_night)) / 2.0
	return mean + swing * cos((hour - 15.0) / 24.0 * TAU)
