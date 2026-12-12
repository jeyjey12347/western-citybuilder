extends RefCounted
## eine taste, zwei gangarten: halten = joggen, zweimal kurz nacheinander drücken
## und halten = sprinten.

var _window: float
var _held := false
var _sprinting := false
var _since_release := INF


func _init(double_tap_seconds: float) -> void:
	_window = double_tap_seconds


## gibt "gehen", "joggen" oder "sprinten" zurück.
func tick(delta: float, pressed: bool) -> String:
	if pressed and not _held:
		_sprinting = _since_release <= _window
		_since_release = INF
	elif not pressed and _held:
		_since_release = 0.0
	_held = pressed
	if pressed:
		return "sprinten" if _sprinting else "joggen"
	_since_release += delta
	return "gehen"
