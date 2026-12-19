extends RefCounted
## geländehöhe der testkarte (300 × 300 m). gleiche zahlen, gleiches gelände.

const SIZE := 300
const HALF := 150.0
const SEED := 1865
const CREEK_DEPTH := 1.2
const WATER_LEVEL := -0.5

var _noise := FastNoiseLite.new()


func _init() -> void:
	_noise.seed = SEED
	_noise.frequency = 0.012
	_noise.fractal_octaves = 3


## lage der bachmitte.
static func creek_x(z: float) -> float:
	return 40.0 * sin(z / 50.0)


## der fundort für seifengold: ein stück bachkies im norden der karte (der einzige im ganzen tal).
## der kies im ufer ist reich; nach dem tatsächlichen vorbild reicht er fünf jahre für eine mannschaft.
static func gold_field() -> Dictionary:
	var z := -100.0
	return {"name": "Larkspur-Kies", "at": Vector2(creek_x(z), z), "radius": 40.0, "grade": 1.0, "total": 4000, "left": 4000}


func height_at(x: float, z: float) -> float:
	var from_creek := absf(x - creek_x(z))
	var hills := _noise.get_noise_2d(x, z) * 2.5 * smoothstep(4.0, 30.0, from_creek)
	var slopes := pow(maxf(absf(x) - 70.0, 0.0) / 80.0, 2.0) * 18.0
	var bed := -CREEK_DEPTH * (1.0 - smoothstep(1.5, 5.0, from_creek))
	return hills + slopes + bed
