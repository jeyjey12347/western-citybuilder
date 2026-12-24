extends RefCounted
## farben des bodens, für die mitte und das ganze tal gleich, damit keine naht entsteht.

const Terrain = preload("res://world/terrain.gd")

var _patches := FastNoiseLite.new()


func _init() -> void:
	_patches.seed = Terrain.SEED + 5
	_patches.frequency = 0.05


func patch(x: float, z: float) -> float:
	return _patches.get_noise_2d(x, z)


## boden der mitte: bachufer, wiese, steiniger hang.
func home(x: float, z: float, h: float) -> Color:
	var from_creek := absf(x - Terrain.creek_x(z))
	var fine := _patches.get_noise_2d(x * 2.5, z * 2.5)
	var grass := _grass(x, z, from_creek)
	grass = grass.lerp(Color(0.46, 0.41, 0.3), clampf((h - 5.0) / 10.0, 0.0, 1.0))
	return _shore(grass, h, from_creek, fine)


func _grass(x: float, z: float, from_creek: float) -> Color:
	var broad := clampf(0.5 + _patches.get_noise_2d(x * 0.35, z * 0.35) * 1.6, 0.0, 1.0)
	var grass := Color(0.36, 0.47, 0.2).lerp(Color(0.62, 0.56, 0.29), broad)
	return grass.lerp(Color(0.3, 0.47, 0.2), 1.0 - smoothstep(5.0, 20.0, from_creek))


func _shore(grass: Color, h: float, from_creek: float, fine: float) -> Color:
	grass = grass.lightened(fine * 0.12) if fine > 0.0 else grass.darkened(-fine * 0.14)
	var shore := Color(0.56, 0.49, 0.35).darkened(clampf((Terrain.WATER_LEVEL - h) * 0.4, 0.0, 0.35))
	return shore.lerp(grass, smoothstep(3.6, 5.4, from_creek + fine))


## boden irgendwo im tal. `steep` = steigung (1 = 45°), `forest` = walddichte 0–1.
func ground(x: float, z: float, h: float, steep: float, forest: float) -> Color:
	var edge := maxf(absf(x), absf(z))
	if edge <= Terrain.HALF:
		return home(x, z, h)
	var from_creek := absf(x - Terrain.creek_x(z))
	var fine := _patches.get_noise_2d(x * 2.5, z * 2.5)
	var color := _grass(x, z, from_creek)
	color = color.lerp(Color(0.2, 0.29, 0.16), forest * 0.72)
	# fels an steilen wänden und oben, schnee auf den gipfeln
	color = color.lerp(Color(0.47, 0.42, 0.37), smoothstep(0.75, 1.25, steep))
	color = color.lerp(Color(0.44, 0.42, 0.41), smoothstep(700.0, 900.0, h))
	color = color.lerp(Color(0.9, 0.92, 0.96), smoothstep(930.0, 1040.0, h + fine * 60.0) * (1.0 - 0.6 * smoothstep(1.0, 1.7, steep)))
	color = _shore(color, h, from_creek, fine)
	var blend := smoothstep(Terrain.HALF, 260.0, edge)
	return color if blend >= 1.0 else home(x, z, h).lerp(color, blend)
