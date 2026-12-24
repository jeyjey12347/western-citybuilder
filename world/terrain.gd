extends RefCounted
## geländehöhe des ganzen tals (15 × 15 km). gleiche zahlen, gleiches gelände.
## die mitte (300 × 300 m, HALF) ist die erste karte: dort darf sich keine höhe ändern, weil spielstände darauf stehen.
## norden ist -z, osten +x. alle funktionen sind rein und dürfen in nebenläufen rechnen.

const SIZE := 300
const HALF := 150.0
const WORLD_HALF := 7500.0
const SEED := 1865
const CREEK_DEPTH := 1.2
const WATER_LEVEL := -0.5
## canyon im südwesten: vom rand der prärie in die berge
const CANYON_FROM := Vector2(-3300.0, 1900.0)
const CANYON_TO := Vector2(-6500.0, 4700.0)
## höhe der sohle am oberen ende
const CANYON_TOP := 260.0
## verlassener stollen im nordwesten, auf einer kleinen ebene am hang
const MINE := Vector2(-4920.0, -4280.0)

var _noise := FastNoiseLite.new()
var _roll := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _woods := FastNoiseLite.new()
var _mine_height := 0.0


func _init() -> void:
	_noise.seed = SEED
	_noise.frequency = 0.012
	_noise.fractal_octaves = 3
	_roll.seed = SEED + 20
	_roll.frequency = 0.0011
	_roll.fractal_octaves = 3
	_ridge.seed = SEED + 21
	_ridge.frequency = 0.00055
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 5
	_woods.seed = SEED + 22
	_woods.frequency = 0.0022
	_woods.fractal_octaves = 2
	_mine_height = _land(MINE.x, MINE.y)


## die große linie des bachtals: in der mitte gerade, weiter draußen in weiten schleifen.
static func valley_x(z: float) -> float:
	var out := smoothstep(HALF, 2600.0, absf(z))
	return out * (260.0 * sin(z / 1100.0 + 0.4) + 110.0 * sin(z / 430.0)) if out > 0.0 else 0.0


## lage der bachmitte.
static func creek_x(z: float) -> float:
	return 40.0 * sin(z / 50.0) * (1.0 - 0.5 * smoothstep(HALF, 1200.0, absf(z))) + valley_x(z)


## halbe breite der flachen aue am bach; im süden liegen die flusswiesen.
static func meadow_half(z: float) -> float:
	return 70.0 + 430.0 * smoothstep(1800.0, 2900.0, z) * (1.0 - smoothstep(4300.0, 5400.0, z))


## punkt auf der sohle des canyons, t von 0 (mündung) bis 1.
static func canyon_point(t: float) -> Vector2:
	var along := CANYON_TO - CANYON_FROM
	var side := Vector2(-along.y, along.x).normalized()
	return CANYON_FROM + along * t + side * _canyon_bend(t)


static func _canyon_bend(t: float) -> float:
	return 260.0 * sin(t * 9.0) + 70.0 * sin(t * 31.0)


## besondere orte: schlüssel, mitte, umkreis. norden ist der weg nach bozeman.
static func places() -> Array:
	return [
		{"id": "canyon", "at": canyon_point(0.3), "radius": 250.0},
		{"id": "mine", "at": MINE, "radius": 120.0},
		{"id": "meadows", "at": Vector2(creek_x(3600.0) + 40.0, 3600.0), "radius": 600.0},
		{"id": "north", "at": Vector2(creek_x(-6900.0) + 60.0, -6900.0), "radius": 500.0},
		{"id": "forest", "at": Vector2(5200.0, 100.0), "radius": 400.0},
	]


## der fundort für seifengold: ein stück bachkies im norden der mitte (der einzige im ganzen tal).
## der kies im ufer ist reich; nach dem tatsächlichen vorbild reicht er fünf jahre für eine mannschaft.
static func gold_field() -> Dictionary:
	var z := -100.0
	return {"name": "Larkspur-Kies", "at": Vector2(creek_x(z), z), "radius": 40.0, "grade": 1.0, "total": 4000, "left": 4000}


static func is_home(x: float, z: float) -> bool:
	return absf(x) <= HALF and absf(z) <= HALF


func height_at(x: float, z: float) -> float:
	if absf(x) <= HALF and absf(z) <= HALF:
		var near_creek := absf(x - creek_x(z))
		var hills := _noise.get_noise_2d(x, z) * 2.5 * smoothstep(4.0, 30.0, near_creek)
		var slopes := pow(maxf(absf(x) - 70.0, 0.0) / 80.0, 2.0) * 18.0
		var bed := -CREEK_DEPTH * (1.0 - smoothstep(1.5, 5.0, near_creek))
		return hills + slopes + bed
	var h := _land(x, z)
	# vor dem stollen ist der hang abgetragen
	var to_mine := Vector2(x, z).distance_squared_to(MINE)
	if to_mine < 1156.0:
		h = lerpf(_mine_height, h, smoothstep(14.0, 34.0, sqrt(to_mine)))
	return h


func _land(x: float, z: float) -> float:
	var from_creek := absf(x - creek_x(z))
	var h := _noise.get_noise_2d(x, z) * 2.5 * smoothstep(4.0, 30.0, from_creek)
	h -= CREEK_DEPTH * (1.0 - smoothstep(1.5, 5.0, from_creek))
	# der bach hat sich in eine ebene eingeschnitten: hang hinauf zur prärie
	var from_valley := absf(x - valley_x(z))
	var up := from_valley - meadow_half(z)
	if up <= 0.0:
		return h
	if up <= 80.0:
		h += up * up * (18.0 / 6400.0)
	else:
		h += 18.0 + 5.0 * (1.0 - exp(-(up - 80.0) / 11.0))
	var edge := maxf(absf(x), absf(z))
	h += _roll.get_noise_2d(x, z) * 26.0 * smoothstep(HALF, 900.0, edge) * smoothstep(60.0, 400.0, up)
	h += _mountains(x, z, up)
	return _canyon(x, z, h)


## bergketten im westen und osten, im süden geschlossen bis auf das bachtal, im norden offen (weg nach bozeman).
func _mountains(x: float, z: float, up: float) -> float:
	var foot := 3500.0 + 600.0 * sin(z / 1900.0 + (1.0 if x > 0.0 else 3.4))
	var side := clampf((absf(x) - foot) / (7000.0 - foot), 0.0, 1.0)
	var south := clampf((z - 5300.0) / 2000.0, 0.0, 1.0) * smoothstep(200.0, 1600.0, up)
	var rise := 1.0 - (1.0 - side * side * (3.0 - 2.0 * side)) * (1.0 - 0.7 * south * south * (3.0 - 2.0 * south))
	# hinter dem talausgang noch ein hügelzug, damit der horizont nicht abreißt
	var north := 170.0 * smoothstep(WORLD_HALF, 8150.0, -z)
	if rise <= 0.0:
		return north
	# grate abgerundet, sonst stehen auf den gipfeln nadeln
	var from_top := 1.0 - (_ridge.get_noise_2d(x, z) * 0.5 + 0.5)
	var crest := maxf(1.12 - sqrt(from_top * from_top + 0.0144), 0.0)
	return north + rise * (280.0 + 1400.0 * crest * crest)


## abstand zur sohle (x) und stelle im canyon (y, 0 bis 1); weit weg: x = INF.
static func canyon_near(x: float, z: float) -> Vector2:
	if x > -2900.0 or x < -6900.0 or z < 1500.0 or z > 5100.0:
		return Vector2(INF, 0.0)
	var along := CANYON_TO - CANYON_FROM
	var length := along.length()
	var way := along / length
	var gap := Vector2(x, z) - CANYON_FROM
	var t := gap.dot(way) / length
	if t < 0.0 or t > 1.0:
		return Vector2(INF, 0.0)
	var across := gap.dot(Vector2(-way.y, way.x)) - _canyon_bend(t)
	# in den kehren ist der gerade abstand kürzer als der quer gemessene
	var lean := (260.0 * 9.0 * cos(t * 9.0) + 70.0 * 31.0 * cos(t * 31.0)) / length
	return Vector2(absf(across) / sqrt(1.0 + lean * lean), t)


## ein enger einschnitt mit begehbarer sohle, die gleichmäßig in die berge steigt; oben läuft er im hang aus.
func _canyon(x: float, z: float, h: float) -> float:
	var near := canyon_near(x, z)
	if near.x > 90.0:
		return h
	var bottom := lerpf(24.0, CANYON_TOP, pow(near.y, 1.4))
	var wall := bottom + maxf(near.x - 11.0, 0.0) * 2.6
	var carved := lerpf(minf(h, wall), h, smoothstep(45.0, 90.0, near.x))
	return lerpf(h, carved, smoothstep(0.0, 0.08, near.y) * (1.0 - smoothstep(0.85, 1.0, near.y)))


## was ein ort für wild ist: "tal" (offenes land), "hang" (wald und hänge) oder "" (bach, fels, schnee).
func zone_at(at: Vector2) -> String:
	if absf(at.x - creek_x(at.y)) < 8.0:
		return ""
	var h := height_at(at.x, at.y)
	if h > 850.0 or absf(height_at(at.x + 4.0, at.y) - h) > 3.4 or absf(height_at(at.x, at.y + 4.0) - h) > 3.4:
		return ""
	return "hang" if h > 90.0 or forest_at(at.x, at.y, h) > 0.3 else "tal"


## wie dicht der wald steht, 0 bis 1.
func forest_at(x: float, z: float, h: float = INF) -> float:
	var from_creek := absf(x - creek_x(z))
	if from_creek < 8.0:
		return 0.0
	if h == INF:
		h = height_at(x, z)
	var patches := _woods.get_noise_2d(x, z)
	# pappeln am bach
	var wood := 0.35 * (1.0 - smoothstep(12.0, 40.0, from_creek))
	# lichter wald am rand der mitte, dann offene prärie mit einzelnen hainen
	var edge := maxf(absf(x), absf(z))
	wood = maxf(wood, 0.35 * (1.0 - smoothstep(200.0, 420.0, edge)))
	wood = maxf(wood, 0.7 * smoothstep(0.3, 0.5, patches))
	# hangwald bis zur baumgrenze
	var slope_wood := smoothstep(70.0, 190.0, h) * (1.0 - smoothstep(720.0, 900.0, h))
	wood = maxf(wood, slope_wood * smoothstep(-0.55, 0.05, patches) * 0.95)
	if h > 900.0:
		return 0.0
	var canyon := canyon_near(x, z)
	if canyon.x < 60.0:
		wood *= 0.15
	if Vector2(x, z).distance_squared_to(MINE) < 900.0:
		return 0.0
	return wood
