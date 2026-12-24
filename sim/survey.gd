extends RefCounted
## was du vom tal schon gesehen hast: ein raster, das sich beim gehen füllt (design 9.25). die karte zeigt nur das.

## halbe kantenlänge der gezeichneten karte: das tal und ein schmaler rand für rahmen und titel
const MAP_HALF := 8100.0
const WORLD_HALF := 7500.0
const CELL := 250.0
const SIDE := 60
const SIGHT := 900.0
const START_SIGHT := 1100.0

var seen := PackedByteArray()
## zählt hoch, sobald sich etwas ändert (für die anzeige)
var version := 0

var _last := Vector2.INF


func _init() -> void:
	seen.resize(SIDE * SIDE)
	reveal(Vector2.ZERO, START_SIGHT)


## deckt alles im umkreis auf.
func reveal(at: Vector2, radius: float = SIGHT) -> void:
	var from := _cell(at - Vector2(radius, radius))
	var to := _cell(at + Vector2(radius, radius))
	for y in range(maxi(from.y, 0), mini(to.y, SIDE - 1) + 1):
		for x in range(maxi(from.x, 0), mini(to.x, SIDE - 1) + 1):
			if seen[y * SIDE + x] == 0 and _middle(x, y).distance_to(at) <= radius:
				seen[y * SIDE + x] = 1
				version += 1


## im gehen: nur alle 60 m nachsehen.
func walk(at: Vector2) -> void:
	if at.distance_to(_last) >= 60.0:
		_last = at
		reveal(at)


func knows(at: Vector2) -> bool:
	var cell := _cell(at)
	return cell.x >= 0 and cell.y >= 0 and cell.x < SIDE and cell.y < SIDE and seen[cell.y * SIDE + cell.x] == 1


## anteil des tals, 0 bis 1.
func share() -> float:
	return float(seen.count(1)) / seen.size()


static func _cell(at: Vector2) -> Vector2i:
	return Vector2i(floori((at.x + WORLD_HALF) / CELL), floori((at.y + WORLD_HALF) / CELL))


static func _middle(x: int, y: int) -> Vector2:
	return Vector2((x + 0.5) * CELL - WORLD_HALF, (y + 0.5) * CELL - WORLD_HALF)


func to_text() -> String:
	return Marshalls.raw_to_base64(seen.compress(FileAccess.COMPRESSION_DEFLATE))


## alte spielstände haben kein raster: dann sind die talmitte und die entdeckten orte bekannt.
func from_text(text: String, known: Array = []) -> void:
	seen.fill(0)
	_last = Vector2.INF
	version += 1
	if text != "":
		var saved := Marshalls.base64_to_raw(text).decompress(SIDE * SIDE, FileAccess.COMPRESSION_DEFLATE)
		if saved.size() == SIDE * SIDE:
			seen = saved
			return
	reveal(Vector2.ZERO, START_SIGHT)
	for at: Vector2 in known:
		reveal(at)
