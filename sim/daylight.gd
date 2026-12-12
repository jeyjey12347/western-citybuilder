extends RefCounted
## sonnenstand und helligkeit aus uhrzeit und jahreszeit.


## höhe der sonne in grad; unter 0 ist nacht.
static func sun_elevation(hour: float, season: Dictionary) -> float:
	var sunrise: float = season.sunrise
	var sunset: float = season.sunset
	var peak: float = season.noon_elevation
	if hour >= sunrise and hour <= sunset:
		return sin(PI * (hour - sunrise) / (sunset - sunrise)) * peak
	var night_length := 24.0 - (sunset - sunrise)
	var since_sunset := fposmod(hour - sunset, 24.0)
	return -sin(PI * since_sunset / night_length) * peak


## 0 = nacht, 1 = voller tag, dazwischen dämmerung.
static func factor(elevation: float) -> float:
	return smoothstep(-6.0, 8.0, elevation)
