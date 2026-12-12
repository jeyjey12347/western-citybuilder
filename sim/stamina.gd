extends RefCounted
## ausdauer (0..max). entscheidet, welche gangart wirklich möglich ist.

var value: float
var maximum: float
## höchstwert ohne hunger
var full: float
var exhausted := false

var _gaits: Dictionary
var _recover_threshold: float


func _init(config: Dictionary) -> void:
	_gaits = config.gaits
	maximum = config.stamina_max
	full = maximum
	value = maximum
	_recover_threshold = config.recover_threshold


## gibt die tatsächliche gangart zurück: stehen, gehen, joggen, sprinten oder ducken.
func tick(delta: float, wanted_gait: String, moving: bool) -> String:
	var gait := wanted_gait if moving else "stehen"
	if exhausted and (gait == "joggen" or gait == "sprinten"):
		gait = "gehen"
	value = clampf(value + float(_gaits[gait].stamina_per_second) * delta, 0.0, maximum)
	if value <= 0.0:
		exhausted = true
	elif exhausted and value >= _recover_threshold:
		exhausted = false
	return gait
