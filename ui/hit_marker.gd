extends Control
## kleines kreuz in der bildmitte nach einem treffer: weiß = getroffen, rot = tot.

const SECONDS := 0.45

var _left := 0.0
var _color := Color.WHITE


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_hit(dead: bool) -> void:
	_color = Color(0.95, 0.2, 0.12) if dead else Color.WHITE
	_left = SECONDS
	queue_redraw()


func visible_now() -> bool:
	return _left > 0.0


func _process(delta: float) -> void:
	if _left > 0.0:
		_left -= delta
		queue_redraw()


func _draw() -> void:
	if _left <= 0.0:
		return
	var color := Color(_color, clampf(_left / SECONDS * 1.5, 0.0, 1.0))
	for step in 4:
		var way := Vector2.from_angle(PI / 4.0 + step * PI / 2.0)
		draw_line(way * 9.0, way * 20.0, color, 3.0, true)
