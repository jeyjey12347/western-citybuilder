extends "res://tests/test_case.gd"

const Nav = preload("res://sim/nav.gd")


func _length(from: Vector2, path: PackedVector2Array) -> float:
	var total := 0.0
	var last := from
	for point in path:
		total += last.distance_to(point)
		last = point
	return total


func test_free_ground_is_almost_a_straight_line() -> void:
	var nav := Nav.new(40.0)
	var path := nav.find(Vector2(-10, 0), Vector2(10, 0))
	ok(path.size() > 0, "kein weg")
	ok(path[path.size() - 1].distance_to(Vector2(10, 0)) < 0.1, "ziel")
	near(_length(Vector2(-10, 0), path), 20.0, 1.0, "länge")


func test_a_house_is_walked_around() -> void:
	var nav := Nav.new(40.0)
	nav.set_rect(Vector2.ZERO, Vector2(6, 8), 0.0, true)
	var path := nav.find(Vector2(-10, 0), Vector2(10, 0))
	for point in path:
		ok(absf(point.x) >= 3.0 or absf(point.y) >= 4.0, "durch das haus: %s" % point)
	ok(_length(Vector2(-10, 0), path) > 22.0, "kein umweg")
	nav.set_rect(Vector2.ZERO, Vector2(6, 8), 0.0, false)
	near(_length(Vector2(-10, 0), nav.find(Vector2(-10, 0), Vector2(10, 0))), 20.0, 1.0, "nach dem abriss")


func test_goals_inside_obstacles_and_outside_the_map_still_give_a_way() -> void:
	var nav := Nav.new(40.0)
	nav.set_circle(Vector2(10, 0), 1.0, true)
	ok(nav.find(Vector2.ZERO, Vector2(10, 0)).size() > 0, "ziel im baum")
	ok(nav.find(Vector2(10, 0), Vector2.ZERO).size() > 0, "start im baum")
	ok(nav.find(Vector2.ZERO, Vector2(500, 500)).size() > 0, "ausserhalb der karte")
