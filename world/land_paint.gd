extends RefCounted
## farben des bodens, für die mitte und das ganze tal gleich, damit keine naht entsteht.

const Terrain = preload("res://world/terrain.gd")

## farben der sorten im spiel; gras kommt aus der tönung
const STONY := Color(0.46, 0.41, 0.3)
const FOREST := Color(0.29, 0.33, 0.19)
const ROCK := Color(0.46, 0.42, 0.38)
const SNOW := Color(0.86, 0.89, 0.94)
const GRAVEL := Color(0.52, 0.46, 0.35)

var _patches := FastNoiseLite.new()


func _init() -> void:
	_patches.seed = Terrain.SEED + 5
	_patches.frequency = 0.05


func patch(x: float, z: float) -> float:
	return _patches.get_noise_2d(x, z)


## was hier liegt: [tönung des grases (a = steiniger hang), gewichte (r = waldboden, g = fels, b = schnee, a = kies)].
## jedes gewicht deckt die davor zu. `steep` = steigung (1 = 45°), `forest` = walddichte 0–1.
func cover(x: float, z: float, h: float, steep: float, forest: float) -> Array[Color]:
	var from_creek := absf(x - Terrain.creek_x(z))
	var fine := _patches.get_noise_2d(x * 2.5, z * 2.5)
	var broad := clampf(0.5 + _patches.get_noise_2d(x * 0.35, z * 0.35) * 1.6, 0.0, 1.0)
	var tint := Color(0.36, 0.47, 0.2).lerp(Color(0.62, 0.56, 0.29), broad)
	tint = tint.lerp(Color(0.3, 0.47, 0.2), 1.0 - smoothstep(5.0, 20.0, from_creek))
	tint = tint.lightened(fine * 0.12) if fine > 0.0 else tint.darkened(-fine * 0.14)
	# 0 in der mitte, 1 draußen: der übergang liegt außerhalb der alten karte
	var out := smoothstep(Terrain.HALF, 260.0, maxf(absf(x), absf(z)))
	tint.a = clampf((h - 5.0) / 10.0, 0.0, 1.0) * (1.0 - out)
	var high := smoothstep(700.0, 900.0, h)
	var weights := Color(
		forest * 0.85 * out,
		maxf(smoothstep(0.75, 1.25, steep), high) * out,
		smoothstep(930.0, 1040.0, h + fine * 60.0) * (1.0 - 0.6 * smoothstep(1.0, 1.7, steep)) * out,
		1.0 - smoothstep(3.6, 5.4, from_creek + fine))
	return [tint, weights]


## boden irgendwo im tal als eine farbe, ohne texturen.
func ground(x: float, z: float, h: float, steep: float, forest: float) -> Color:
	var parts := cover(x, z, h, steep, forest)
	var tint := parts[0]
	var weights := parts[1]
	var color := Color(tint, 1.0).lerp(STONY, tint.a).lerp(FOREST, weights.r)
	return color.lerp(ROCK, weights.g).lerp(SNOW, weights.b).lerp(GRAVEL, weights.a)


## boden der mitte: bachufer, wiese, steiniger hang.
func home(x: float, z: float, h: float) -> Color:
	return ground(x, z, h, 0.0, 0.0)
