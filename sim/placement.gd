extends RefCounted
## darf hier gebaut werden? liefert "" oder den textschlüssel des grundes.

const MAX_HEIGHT_DIFFERENCE := 0.6
## bis hierher reicht die wegsuche der bewohner
const EDGE := 145.0
## bis hierher darf gebaut werden: der rand des tals
const WORLD_EDGE := 7400.0
const CLEARANCE := 0.6


## punkt relativ zum bauplatz in weltkoordinaten (wie Basis(Vector3.UP, yaw)).
static func to_world(local: Vector2, center: Vector2, yaw: float) -> Vector2:
	var c := cos(yaw)
	var s := sin(yaw)
	return center + Vector2(local.x * c + local.y * s, -local.x * s + local.y * c)


static func to_local(world: Vector2, center: Vector2, yaw: float) -> Vector2:
	var d := world - center
	var c := cos(yaw)
	var s := sin(yaw)
	return Vector2(d.x * c - d.y * s, d.x * s + d.y * c)


static func corners(size: Vector2, center: Vector2, yaw: float) -> Array[Vector2]:
	var h := size / 2.0
	return [to_world(Vector2(-h.x, -h.y), center, yaw), to_world(Vector2(h.x, -h.y), center, yaw),
		to_world(Vector2(h.x, h.y), center, yaw), to_world(Vector2(-h.x, h.y), center, yaw)]


static func contains(size: Vector2, center: Vector2, yaw: float, point: Vector2, margin: float) -> bool:
	var local := to_local(point, center, yaw)
	return absf(local.x) <= size.x / 2.0 + margin and absf(local.y) <= size.y / 2.0 + margin


## überschneiden sich zwei gedrehte rechtecke?
static func overlaps(a: Array[Vector2], b: Array[Vector2]) -> bool:
	for shape: Array[Vector2] in [a, b]:
		for i in 4:
			var axis := (shape[(i + 1) % 4] - shape[i]).orthogonal()
			var min_a := INF
			var max_a := -INF
			var min_b := INF
			var max_b := -INF
			for p in a:
				min_a = minf(min_a, p.dot(axis))
				max_a = maxf(max_a, p.dot(axis))
			for p in b:
				min_b = minf(min_b, p.dot(axis))
				max_b = maxf(max_b, p.dot(axis))
			if max_a < min_b or max_b < min_a:
				return false
	return true


static func ground_problem(size: Vector2, center: Vector2, yaw: float, height_at: Callable, water_at: Callable, max_difference: float = MAX_HEIGHT_DIFFERENCE) -> String:
	for corner in corners(size, center, yaw):
		if absf(corner.x) > WORLD_EDGE or absf(corner.y) > WORLD_EDGE:
			return "PLACE_EDGE"
	var lowest := INF
	var highest := -INF
	for ix in 5:
		for iz in 5:
			var p := to_world(Vector2((ix / 4.0 - 0.5) * size.x, (iz / 4.0 - 0.5) * size.y), center, yaw)
			if water_at.call(p.x, p.y):
				return "PLACE_WATER"
			var h: float = height_at.call(p.x, p.y)
			lowest = minf(lowest, h)
			highest = maxf(highest, h)
	if highest - lowest > max_difference:
		return "PLACE_SLOPE"
	return ""
