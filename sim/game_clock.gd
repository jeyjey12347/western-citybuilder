extends RefCounted
## spielzeit in minuten seit tag 1, 00:00.

const DataLoader = preload("res://core/data_loader.gd")
const PATH := "res://data/calendar.json"
const SCHEMA := {
	"start_year": TYPE_INT,
	"start_hour": TYPE_FLOAT,
	"days_per_season": TYPE_INT,
	"seasons": TYPE_ARRAY,
}
const MINUTES_PER_DAY := 1440.0

var total_minutes := 0.0
var real_minutes_per_day := 24.0

var _config: Dictionary


static func load_default() -> Dictionary:
	return DataLoader.load_dict(PATH, SCHEMA)


func _init(config: Dictionary) -> void:
	_config = config
	total_minutes = float(config.start_hour) * 60.0


func advance(real_seconds: float) -> void:
	total_minutes += real_seconds * MINUTES_PER_DAY / (real_minutes_per_day * 60.0)


## ganze minuten; der kleine zuschlag fängt rundungsfehler vieler bildschritte ab.
func _whole_minutes() -> int:
	return int(total_minutes + 0.001)


func _day_index() -> int:
	return _whole_minutes() / 1440


## tage seit dem start, der erste tag ist 0.
func day_index() -> int:
	return _day_index()


func hour() -> int:
	return (_whole_minutes() % 1440) / 60


func minute() -> int:
	return _whole_minutes() % 60


func hour_float() -> float:
	return fmod(total_minutes, MINUTES_PER_DAY) / 60.0


func season_index() -> int:
	return (_day_index() / int(_config.days_per_season)) % _config.seasons.size()


func season() -> Dictionary:
	return _config.seasons[season_index()]


func season_id() -> String:
	return season().id


func day_of_season() -> int:
	return _day_index() % int(_config.days_per_season) + 1


func year() -> int:
	return int(_config.start_year) + _day_index() / (int(_config.days_per_season) * _config.seasons.size())
