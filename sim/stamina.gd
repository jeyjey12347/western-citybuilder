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
## `cost` vervielfacht nur, was kostet, nicht die erholung.
func tick(delta: float, wanted_gait: String, moving: bool, cost: float = 1.0) -> String:
	var gait := wanted_gait if moving else "stehen"
	if exhausted and (gait == "joggen" or gait == "sprinten"):
		gait = "gehen"
	var rate := float(_gaits[gait].stamina_per_second)
	value = clampf(value + rate * (cost if rate < 0.0 else 1.0) * delta, 0.0, maximum)
	if value <= 0.0:
		exhausted = true
	elif exhausted and value >= _recover_threshold:
		exhausted = false
	return gait
