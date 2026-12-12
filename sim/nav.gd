extends RefCounted
## wegsuche auf einem raster aus 1 × 1 m.

const Placement = preload("res://sim/placement.gd")

var _grid := AStarGrid2D.new()
var _half: int


func _init(half: float) -> void:
	_half = int(half)
	_grid.region = Rect2i(-_half, -_half, _half * 2 + 1, _half * 2 + 1)
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.jumping_enabled = false
	_grid.update()


func _cell(point: Vector2) -> Vector2i:
	return Vector2i(clampi(roundi(point.x), -_half, _half), clampi(roundi(point.y), -_half, _half))


func set_circle(center: Vector2, radius: float, solid: bool) -> void:
	var reach := ceili(radius)
	var middle := _cell(center)
	for x in range(middle.x - reach, middle.x + reach + 1):
		for y in range(middle.y - reach, middle.y + reach + 1):
			var cell := Vector2i(x, y)
			if _grid.region.has_point(cell) and Vector2(cell).distance_to(center) <= radius:
				_grid.set_point_solid(cell, solid)


func set_rect(center: Vector2, size: Vector2, yaw: float, solid: bool) -> void:
	var reach := ceili(size.length() / 2.0) + 1
	var middle := _cell(center)
	for x in range(middle.x - reach, middle.x + reach + 1):
		for y in range(middle.y - reach, middle.y + reach + 1):
			var cell := Vector2i(x, y)
			if _grid.region.has_point(cell) and Placement.contains(size, center, yaw, Vector2(cell), 0.3):
				_grid.set_point_solid(cell, solid)


## teurer boden (wasser): man geht nur durch, wenn der umweg gross wäre.
func set_weight(point: Vector2, weight: float) -> void:
	_grid.set_point_weight_scale(_cell(point), weight)


## wegpunkte vom start (ohne ihn) bis zum ziel.
func find(from: Vector2, to: Vector2) -> PackedVector2Array:
	var start := _cell(from)
	var goal := _cell(to)
	var was_start := _grid.is_point_solid(start)
	var was_goal := _grid.is_point_solid(goal)
	_grid.set_point_solid(start, false)
	_grid.set_point_solid(goal, false)
	var path := _grid.get_point_path(start, goal, true)
	_grid.set_point_solid(start, was_start)
	_grid.set_point_solid(goal, was_goal)
	if path.size() > 1:
		path.remove_at(0)
	if path.is_empty():
		return PackedVector2Array([to])
	if _cell(path[path.size() - 1]) == goal:
		path[path.size() - 1] = to
	return path
