extends Node3D
## das ganze tal um die mitte herum: landschaft in kacheln, fester boden, bach und besondere orte.

const Terrain = preload("res://world/terrain.gd")
const LandPaint = preload("res://world/land_paint.gd")
const LandTiles = preload("res://world/land_tiles.gd")
const LandNear = preload("res://world/land_near.gd")
const Shapes = preload("res://world/shapes.gd")

const WATER_PIECE := 500.0
const WATER_STEP := 5.0

## null ohne fenster
var tiles: LandTiles
var near := LandNear.new()
## ohne fenster (tests) wird nur der feste boden geladen
var visuals := true
var _growing := 0


func setup(terrain: Terrain, paint: LandPaint, water: Material, show_things: bool, ground: Material = null) -> void:
	visuals = show_things
	near.setup(terrain, paint, visuals)
	add_child(near)
	_build_mine(terrain)
	if not visuals:
		return
	tiles = LandTiles.new()
	tiles.setup(terrain, paint, ground)
	add_child(tiles)
	_build_water(water)


## verbindet das gelände mit dem spielstand: was gefällt, abgebaut und bebaut ist.
func connect_state(state: RefCounted, catalog: RefCounted, day_fraction: Callable) -> void:
	near.growth_of = func(key: String) -> float: return state.wild_growth(key, day_fraction.call())
	near.stones_of = state.wild_stones_left
	near.felled_keys = func() -> Array: return state.wild_felled.keys()
	near.footprints = func() -> Array:
		var result := []
		for site: RefCounted in state.sites.values():
			if not Terrain.is_home(site.position.x, site.position.y):
				var size: Array = catalog.buildings[site.building].size
				result.append([site.position, Vector2(size[0], size[1]), site.yaw])
		return result
	state.wild_trees_near = near.trees_near
	state.wild_rocks_near = near.stones_near
	state.wild_changed.connect(near.refresh)


func update(at: Vector2) -> void:
	near.update(at)
	_growing += 1
	if _growing >= 300:
		_growing = 0
		near.refresh_growing()
	if visuals:
		tiles.update(at)


func settled() -> bool:
	return near.settled() and (not visuals or tiles.settled())


func set_view_distance(factor: float) -> void:
	if visuals:
		near.set_reach(factor)


## der bach außerhalb der mitte, in stücken, damit nur gezeichnet wird, was man sieht.
func _build_water(material: Material) -> void:
	var from := -Terrain.WORLD_HALF - 500.0
	while from < Terrain.WORLD_HALF + 500.0:
		var to := from + WATER_PIECE
		for part: Vector2 in [Vector2(from, minf(to, -Terrain.HALF)), Vector2(maxf(from, Terrain.HALF), to)]:
			if part.y - part.x >= WATER_STEP:
				_water_piece(part.x, part.y, material)
		from = to


func _water_piece(from: float, to: float, material: Material) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var banks := PackedVector2Array()
	var indices := PackedInt32Array()
	var rows := ceili((to - from) / WATER_STEP) + 1
	var middle := Vector3(Terrain.creek_x((from + to) / 2.0), 0.0, from)
	for i in rows:
		var z := minf(from + i * WATER_STEP, to)
		for offset: float in [-3.6, 3.6]:
			vertices.append(Vector3(Terrain.creek_x(z) + offset, Terrain.WATER_LEVEL, z) - middle)
			normals.append(Vector3.UP)
			banks.append(Vector2(0.0 if offset < 0.0 else 1.0, 0.0))
	for i in rows - 1:
		var a := i * 2
		indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = banks
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = middle
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)


## platzhalter: das zugenagelte mundloch des alten stollens, davor schutt.
func _build_mine(terrain: Terrain) -> void:
	var at := Terrain.MINE
	var mine := Shapes.body(self, Shapes.WORLD)
	mine.position = Vector3(at.x - 13.0, terrain.height_at(at.x, at.y), at.y)
	var wood := Color(0.36, 0.25, 0.15)
	Shapes.box(mine, Vector3(12.0, 4.6, 8.0), Vector3(-6.1, 1.9, 0.0), Color(0.42, 0.38, 0.34))
	Shapes.box(mine, Vector3(0.2, 2.4, 2.2), Vector3(0.0, 1.2, 0.0), Color(0.05, 0.04, 0.04))
	for z: float in [-1.25, 1.25]:
		Shapes.box(mine, Vector3(0.35, 2.7, 0.35), Vector3(0.1, 1.35, z), wood)
	Shapes.box(mine, Vector3(0.4, 0.35, 3.2), Vector3(0.1, 2.75, 0.0), wood)
	for i in 3:
		Shapes.box(mine, Vector3(0.08, 0.22, 2.6), Vector3(0.22, 0.6 + i * 0.7, 0.0), wood.lightened(0.1))
	for spot: Vector3 in [Vector3(4.0, 0.3, 3.5), Vector3(5.0, 0.2, 4.4), Vector3(3.2, 0.25, 4.8)]:
		Shapes.box(mine, Vector3(1.6, 0.8, 1.4), spot, Color(0.4, 0.37, 0.33), 12.0)
	Shapes.collider(mine, Vector3(12.4, 4.6, 8.0), Vector3(-6.0, 1.9, 0.0))
