extends Node3D
## die sichtbare landschaft bis zu den bergen: ein baum aus quadraten, nah fein (2 m), fern grob.

const Terrain = preload("res://world/terrain.gd")
const LandPaint = preload("res://world/land_paint.gd")
const GroundMaterial = preload("res://world/ground_material.gd")
const Jobs = preload("res://world/jobs.gd")

const CELLS := 32
const LEAF := 64.0
## so lange darf das einbauen fertiger quadrate je bild höchstens weitergehen
const BUDGET_USEC := 1000
const ROOT := 16384.0
## ein quadrat wird geteilt, wenn es näher ist als seine kantenlänge mal das hier
const DETAIL := 1.3
## so weit unter dem boden der mitte verschwindet das grobe netz
const SUNK := 8.0

var terrain: Terrain
var paint: LandPaint
var jobs := Jobs.new()

var _tiles := {}
var _wanted := {}
var _last := Vector2.INF
var _material: Material
var _indices := PackedInt32Array()


func setup(new_terrain: Terrain, new_paint: LandPaint, ground: Material = null) -> void:
	terrain = new_terrain
	paint = new_paint
	_material = ground if ground != null else GroundMaterial.new()
	_indices = _build_indices()


func _exit_tree() -> void:
	jobs.finish()


func tile_count() -> int:
	return _tiles.size()


## alles da, was gerade gebraucht wird?
func settled() -> bool:
	return jobs.idle() and _wanted.keys().all(func(key: Vector3) -> bool: return _tiles.has(key))


## schlüssel eines quadrats: ecke x, ecke z, kantenlänge.
static func wanted_tiles(at: Vector2) -> Dictionary:
	var result := {}
	var open: Array[Vector3] = [Vector3(-ROOT / 2.0, -ROOT / 2.0, ROOT)]
	while not open.is_empty():
		var tile: Vector3 = open.pop_back()
		var gap := Vector2(maxf(maxf(tile.x - at.x, at.x - tile.x - tile.z), 0.0), maxf(maxf(tile.y - at.y, at.y - tile.y - tile.z), 0.0)).length()
		if tile.z <= LEAF or gap >= tile.z * DETAIL:
			result[tile] = gap
			continue
		var half := tile.z / 2.0
		for corner: Vector2 in [Vector2.ZERO, Vector2(half, 0.0), Vector2(0.0, half), Vector2(half, half)]:
			open.append(Vector3(tile.x + corner.x, tile.y + corner.y, half))
	return result


func update(at: Vector2) -> void:
	if at.distance_to(_last) > 12.0:
		_last = at
		_wanted = wanted_tiles(at)
		jobs.keep_only(_wanted)
		var missing := _wanted.keys().filter(func(key: Vector3) -> bool: return not _tiles.has(key))
		missing.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _wanted[a] < _wanted[b])
		for key: Vector3 in missing:
			jobs.add(key, _compute.bind(key))
		_swap()
	var start := Time.get_ticks_usec()
	var fresh := false
	while Time.get_ticks_usec() - start < BUDGET_USEC:
		var ready := jobs.poll()
		if ready.is_empty():
			break
		_show(ready[0], ready[1])
		fresh = true
	if fresh:
		_swap()


## alte quadrate gehen erst, wenn alles neue an ihrer stelle da ist: nie ein loch, nie doppelt.
func _swap() -> void:
	for old: Vector3 in _tiles.keys():
		if _wanted.has(old):
			continue
		var covered := true
		var over: Array[Vector3] = []
		for key: Vector3 in _wanted:
			if key.x < old.x + old.z and old.x < key.x + key.z and key.y < old.y + old.z and old.y < key.y + key.z:
				over.append(key)
				covered = covered and _tiles.has(key)
		if covered:
			_tiles[old].queue_free()
			_tiles.erase(old)
			for key: Vector3 in over:
				_tiles[key].visible = true
		else:
			for key: Vector3 in over:
				if _tiles.has(key):
					_tiles[key].visible = false


func _show(key: Vector3, arrays: Array) -> void:
	if not _wanted.has(key) or _tiles.has(key):
		return
	var node := MeshInstance3D.new()
	node.mesh = GroundMaterial.from_arrays(arrays)
	node.material_override = _material
	node.position = Vector3(key.x, 0.0, key.y)
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# ferne berge werfen keine schatten, die man sieht
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key.z <= LEAF * 2.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_tiles[key] = node


## im nebenlauf: punkte, normalen, tönung und gewichte eines quadrats, mit schürze gegen ritzen.
func _compute(key: Vector3) -> Array:
	var side := CELLS + 1
	var step := key.z / CELLS
	var wide := side + 2
	var heights := PackedFloat32Array()
	heights.resize(wide * wide)
	for zi in wide:
		for xi in wide:
			heights[zi * wide + xi] = terrain.height_at(key.x + (xi - 1) * step, key.y + (zi - 1) * step)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var covers := PackedByteArray()
	vertices.resize(side * side + side * 4)
	normals.resize(side * side + side * 4)
	colors.resize(side * side + side * 4)
	covers.resize((side * side + side * 4) * 4)
	for zi in side:
		for xi in side:
			var w := (zi + 1) * wide + xi + 1
			var h := heights[w]
			var x := key.x + xi * step
			var z := key.y + zi * step
			var slope_x := (heights[w - 1] - heights[w + 1]) / (2.0 * step)
			var slope_z := (heights[w - wide] - heights[w + wide]) / (2.0 * step)
			var i := zi * side + xi
			normals[i] = Vector3(slope_x, 1.0, slope_z).normalized()
			var parts := paint.cover(x, z, h, sqrt(slope_x * slope_x + slope_z * slope_z), terrain.forest_at(x, z, h))
			colors[i] = parts[0]
			GroundMaterial.put(covers, i, parts[1])
			# die mitte hat ihr eigenes, feineres netz
			if absf(x) < Terrain.HALF - 3.0 and absf(z) < Terrain.HALF - 3.0:
				h -= SUNK
			vertices[i] = Vector3(xi * step, h, zi * step)
	var drop := step * 0.6 + 0.5
	for n in side:
		var edge := [n, (side - 1) * side + n, n * side, n * side + side - 1]
		for s in 4:
			var j := side * side + s * side + n
			vertices[j] = vertices[edge[s]] - Vector3(0.0, drop, 0.0)
			normals[j] = normals[edge[s]]
			colors[j] = colors[edge[s]]
			covers.encode_u32(j * 4, covers.decode_u32(edge[s] * 4))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = covers
	arrays[Mesh.ARRAY_INDEX] = _indices
	return arrays


func _build_indices() -> PackedInt32Array:
	var side := CELLS + 1
	var result := PackedInt32Array()
	for z in CELLS:
		for x in CELLS:
			var a := z * side + x
			result.append_array([a, a + 1, a + side, a + 1, a + side + 1, a + side])
	for n in CELLS:
		for s in 4:
			var top_a: int = [n, (side - 1) * side + n, n * side, n * side + side - 1][s]
			var top_b: int = [n + 1, (side - 1) * side + n + 1, (n + 1) * side, (n + 1) * side + side - 1][s]
			var low_a := side * side + s * side + n
			if s == 0 or s == 3:
				result.append_array([top_a, low_a, top_b, top_b, low_a, low_a + 1])
			else:
				result.append_array([top_a, top_b, low_a, top_b, low_a + 1, low_a])
	return result
