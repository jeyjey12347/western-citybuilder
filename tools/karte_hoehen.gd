extends SceneTree
## schreibt höhen und walddichte des tals für tools/karte_malen.py. aufruf:
## godot --headless --path . -s res://tools/karte_hoehen.gd -- <zieldatei>
## danach: python3 tools/karte_malen.py <zieldatei>

const Terrain = preload("res://world/terrain.gd")
const Survey = preload("res://sim/survey.gd")
const SIDE := 1024


func _initialize() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var terrain := Terrain.new()
	var data := PackedFloat32Array([SIDE, Survey.MAP_HALF])
	var step := Survey.MAP_HALF * 2.0 / SIDE
	for zi in SIDE:
		for xi in SIDE:
			data.append(terrain.height_at((xi + 0.5) * step - Survey.MAP_HALF, (zi + 0.5) * step - Survey.MAP_HALF))
	for zi in SIDE:
		for xi in SIDE:
			var i := zi * SIDE + xi + 2
			data.append(terrain.forest_at((xi + 0.5) * step - Survey.MAP_HALF, (zi + 0.5) * step - Survey.MAP_HALF, data[i]))
	for i in SIDE * 2:
		data.append(Terrain.creek_x((i + 0.5) * step / 2.0 - Survey.MAP_HALF))
	FileAccess.open(path, FileAccess.WRITE).store_buffer(data.to_byte_array())
	# proben, an denen ein test merkt, dass das gelände sich geändert hat und die karte neu gemalt werden muss
	var samples := []
	for i in 40:
		var at := Vector2.from_angle(i * 2.4) * (i * 170.0)
		samples.append([at.x, at.y, terrain.height_at(at.x, at.y)])
	DirAccess.make_dir_recursive_absolute("res://assets/map")
	FileAccess.open("res://assets/map/proben.json", FileAccess.WRITE).store_string(JSON.stringify({"samples": samples}))
	quit()
