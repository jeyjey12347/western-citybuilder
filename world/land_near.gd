extends Node3D
## die nächste umgebung außerhalb der mitte, in zellen von 64 m: fester boden, bäume, steine, gras.
## und der wald in der ferne als einfache kegel in kacheln von 256 m.

const Terrain = preload("res://world/terrain.gd")
const LandPaint = preload("res://world/land_paint.gd")
const Jobs = preload("res://world/jobs.gd")
const Models = preload("res://world/models.gd")
const Plants = preload("res://world/plants.gd")
const Shapes = preload("res://world/shapes.gd")

const CELL := 64
## so lange darf das einbauen fertiger zellen je bild höchstens weitergehen
const BUDGET_USEC := 1000
const TREE_STEP := 8.0
const KINDS := ["pine_tree_1", "pine_tree_2", "pine_tree_3", "common_tree_1", "common_tree_2", "common_tree_3"]
const GRASS_PER_CELL := 620
## so weit reicht der feste boden mindestens, so weit stehen echte baummodelle
const GROUND_REACH := 100.0
const TREE_REACH := 110.0
const GRASS_REACH := 75.0
const WOOD_TILE := 256
const WOOD_REACH := 1900.0
## ferne bäume wachsen heran, wo die nahen modelle schrumpfen, und verschwinden weich in der ferne
const WOOD_SHADER := """
shader_type spatial;

uniform float near_end = 150.0;
uniform float far_end = 1900.0;

void vertex() {
	float gap = distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	VERTEX *= smoothstep(near_end * 0.75, near_end, gap) * (1.0 - smoothstep(far_end * 0.8, far_end, gap));
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 1.0;
}
"""

var terrain: Terrain
var paint: LandPaint
## ohne bild (tests ohne fenster) nur der feste boden
var visuals := true
var jobs := Jobs.new()

var _cells := {}
var _woods := {}
var _wanted := {}
var _last := Vector2.INF
var _models := {}
var _tree_materials: Array[ShaderMaterial] = []
var _grass_materials: Array[ShaderMaterial] = []
var _wood_material := ShaderMaterial.new()
var _cone: ArrayMesh
var _trunk := CylinderShape3D.new()
var _factor := 1.0


func setup(new_terrain: Terrain, new_paint: LandPaint, show_things: bool) -> void:
	terrain = new_terrain
	paint = new_paint
	visuals = show_things
	_trunk.radius = 0.3
	_trunk.height = 4.0
	if not visuals:
		return
	for kind: String in KINDS:
		_models[kind] = _fading(Models.mesh(kind), false, _tree_materials)
	for kind: String in ["grass_1", "grass_2"]:
		_models[kind] = _fading(Models.mesh(kind), true, _grass_materials)
	var shader := Shader.new()
	shader.code = WOOD_SHADER
	_wood_material.shader = shader
	_cone = _build_cone()
	set_reach(1.0)


func _exit_tree() -> void:
	jobs.finish()


func set_reach(factor: float) -> void:
	_factor = factor
	for material in _tree_materials:
		material.set_shader_parameter("fade_end", tree_reach())
	for material in _grass_materials:
		material.set_shader_parameter("fade_end", grass_reach())
	_wood_material.set_shader_parameter("near_end", tree_reach())
	_wood_material.set_shader_parameter("far_end", WOOD_REACH)
	_last = Vector2.INF


func tree_reach() -> float:
	return clampf(TREE_REACH * _factor, 80.0, 240.0)


func grass_reach() -> float:
	return minf(GRASS_REACH * _factor, tree_reach())


func settled() -> bool:
	return jobs.idle()


func cell_count() -> int:
	return _cells.size()


func has_ground(at: Vector2) -> bool:
	return Terrain.is_home(at.x, at.y) or _cells.has(_key(at))


static func _key(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.y / CELL))


static func _inside_home(corner: Vector2, size: float) -> bool:
	return corner.x >= -Terrain.HALF and corner.y >= -Terrain.HALF and corner.x + size <= Terrain.HALF and corner.y + size <= Terrain.HALF


func update(at: Vector2) -> void:
	if at.distance_to(_last) > 8.0:
		_last = at
		_plan(at)
	# ohne boden unter den füßen fällt man: dann sofort rechnen
	if not has_ground(at):
		_show_cell(_key(at), _compute_cell(_key(at)))
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < BUDGET_USEC:
		var ready := jobs.poll()
		if ready.is_empty():
			return
		if ready[0] is Vector3i:
			_show_wood(ready[0], ready[1])
		else:
			_show_cell(ready[0], ready[1])


func _plan(at: Vector2) -> void:
	var reach := maxf(tree_reach() + 10.0, GROUND_REACH) if visuals else GROUND_REACH
	_wanted = {}
	_collect(at, reach, CELL, func(key: Vector2i, gap: float) -> void: _wanted[key] = gap)
	if visuals:
		_collect(at, WOOD_REACH, WOOD_TILE, func(key: Vector2i, gap: float) -> void: _wanted[Vector3i(key.x, key.y, 1)] = gap + reach)
	for key: Vector2i in _cells.keys():
		# etwas luft, damit an einer grenze nichts hin und her springt
		if not _wanted.has(key) and _gap(at, key, CELL) > reach + 24.0:
			_cells[key].queue_free()
			_cells.erase(key)
	for key: Vector3i in _woods.keys():
		if not _wanted.has(key) and _gap(at, Vector2i(key.x, key.y), WOOD_TILE) > WOOD_REACH + 100.0:
			_woods[key].queue_free()
			_woods.erase(key)
	jobs.keep_only(_wanted)
	var missing := _wanted.keys().filter(func(key: Variant) -> bool: return not (_woods if key is Vector3i else _cells).has(key))
	missing.sort_custom(func(a: Variant, b: Variant) -> bool: return _wanted[a] < _wanted[b])
	for key: Variant in missing:
		jobs.add(key, (_compute_wood if key is Vector3i else _compute_cell).bind(key))


static func _gap(at: Vector2, key: Vector2i, size: float) -> float:
	var corner := Vector2(key) * size
	return Vector2(maxf(maxf(corner.x - at.x, at.x - corner.x - size), 0.0), maxf(maxf(corner.y - at.y, at.y - corner.y - size), 0.0)).length()


func _collect(at: Vector2, reach: float, size: float, use: Callable) -> void:
	var middle := Vector2i(floori(at.x / size), floori(at.y / size))
	var steps := ceili(reach / size)
	for z in range(middle.y - steps, middle.y + steps + 1):
		for x in range(middle.x - steps, middle.x + steps + 1):
			var key := Vector2i(x, z)
			var gap := _gap(at, key, size)
			if gap <= reach and not _inside_home(Vector2(key) * size, size):
				use.call(key, gap)


# --- was wo steht (rein, für jede zelle immer gleich) ---

static func _random(key: Vector2i, salt: int) -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector3i(key.x, key.y, Terrain.SEED + salt))
	return random


## bäume einer zelle: [ort, art, größe, drehung].
func trees_in(key: Vector2i) -> Array:
	var random := _random(key, 1)
	var result := []
	var rows := int(CELL / TREE_STEP)
	for zi in rows:
		for xi in rows:
			var x := key.x * CELL + (xi + random.randf()) * TREE_STEP
			var z := key.y * CELL + (zi + random.randf()) * TREE_STEP
			var chance := random.randf()
			var size := random.randf_range(0.75, 1.35)
			var turn := random.randf() * TAU
			if maxf(absf(x), absf(z)) < Terrain.HALF + 3.0:
				continue
			var h := terrain.height_at(x, z)
			if chance >= terrain.forest_at(x, z, h):
				continue
			# an felswänden hält sich nichts
			if absf(terrain.height_at(x + 2.0, z) - h) > 2.2 or absf(terrain.height_at(x, z + 2.0) - h) > 2.2:
				continue
			var leafy := absf(x - Terrain.creek_x(z)) < 40.0
			result.append([Vector3(x, h - 0.1, z), (3 if leafy else 0) + (xi + zi) % 3, size, turn])
	return result


## größere steine: im canyon viele, sonst selten.
func stones_in(key: Vector2i) -> Array:
	var random := _random(key, 2)
	var result := []
	var middle := (Vector2(key) + Vector2(0.5, 0.5)) * CELL
	var count := random.randi_range(3, 7) if Terrain.canyon_near(middle.x, middle.y).x < 70.0 else (1 if random.randf() < 0.3 else 0)
	for i in count:
		var x := key.x * CELL + random.randf() * CELL
		var z := key.y * CELL + random.randf() * CELL
		if maxf(absf(x), absf(z)) < Terrain.HALF + 3.0 or absf(x - Terrain.creek_x(z)) < 7.0 or Vector2(x, z).distance_to(Terrain.MINE) < 25.0:
			continue
		var h := terrain.height_at(x, z)
		if absf(terrain.height_at(x + 1.5, z) - h) > 1.2 or absf(terrain.height_at(x, z + 1.5) - h) > 1.2:
			continue
		result.append([Vector3(x, h, z), random.randf_range(1.0, 2.6), random.randf() * TAU])
	return result


# --- nahe zellen ---

func _compute_cell(key: Vector2i) -> Dictionary:
	var side := CELL + 1
	var heights := PackedFloat32Array()
	heights.resize(side * side)
	for zi in side:
		for xi in side:
			heights[zi * side + xi] = terrain.height_at(key.x * CELL + xi, key.y * CELL + zi)
	var result := {"heights": heights, "trees": trees_in(key), "stones": stones_in(key), "grass": [PackedFloat32Array(), PackedFloat32Array()]}
	if visuals:
		_sow(key, heights, result.grass)
	return result


func _sow(key: Vector2i, heights: PackedFloat32Array, grass: Array) -> void:
	var random := _random(key, 3)
	var shades := [Color(0.4, 0.5, 0.2), Color(0.55, 0.55, 0.26), Color(0.66, 0.6, 0.32), Color(0.34, 0.46, 0.19)]
	var middle := (Vector2(key) + Vector2(0.5, 0.5)) * CELL
	var share := 1.0 - 0.7 * terrain.forest_at(middle.x, middle.y)
	for i in int(GRASS_PER_CELL * share):
		var lx := random.randf() * CELL
		var lz := random.randf() * CELL
		var x := key.x * CELL + lx
		var z := key.y * CELL + lz
		var size := random.randf_range(0.5, 1.0)
		var turn := random.randf() * TAU
		if maxf(absf(x), absf(z)) < Terrain.HALF or absf(x - Terrain.creek_x(z)) < 4.8 or paint.patch(x * 1.3, z * 1.3) < random.randf_range(-0.35, 0.25):
			continue
		var cell := int(lz) * (CELL + 1) + int(lx)
		if heights[cell] > 800.0 or absf(heights[cell + 1] - heights[cell]) > 0.9 or absf(heights[cell + CELL + 1] - heights[cell]) > 0.9:
			continue
		var stand := Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(size, size, size)), Vector3(lx, terrain.height_at(x, z), lz))
		_push(grass[i % 2], stand, shades[i % 4])


## eine pflanze im format, das ein multimesh am stück schluckt.
static func _push(buffer: PackedFloat32Array, at: Transform3D, color: Color) -> void:
	var b := at.basis
	buffer.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, at.origin.x, b.x.y, b.y.y, b.z.y, at.origin.y, b.x.z, b.y.z, b.z.z, at.origin.z, color.r, color.g, color.b, 1.0]))


func _show_cell(key: Vector2i, data: Dictionary) -> void:
	if _cells.has(key):
		return
	var cell := Node3D.new()
	cell.position = Vector3(key.x * CELL, 0.0, key.y * CELL)
	cell.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var ground := StaticBody3D.new()
	var shape := HeightMapShape3D.new()
	shape.map_width = CELL + 1
	shape.map_depth = CELL + 1
	shape.map_data = data.heights
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.position = Vector3(CELL / 2.0, 0.0, CELL / 2.0)
	ground.add_child(holder)
	cell.add_child(ground)
	if not data.trees.is_empty():
		var trunks := Shapes.body(cell, Shapes.WORLD, {"kind": "wild_tree"})
		for tree: Array in data.trees:
			var trunk := CollisionShape3D.new()
			trunk.shape = _trunk
			trunk.position = tree[0] - cell.position + Vector3(0.0, 2.0, 0.0)
			trunks.add_child(trunk)
	for stone: Array in data.stones:
		var body := Shapes.body(cell, Shapes.WORLD)
		body.position = stone[0] - cell.position
		body.rotation.y = stone[2]
		var size: float = stone[1]
		if visuals:
			var look := MeshInstance3D.new()
			look.mesh = Models.mesh("stone_4")
			look.scale = Vector3.ONE * size
			look.material_override = Shapes.flat(Color(0.45, 0.43, 0.4))
			body.add_child(look)
		Shapes.collider(body, Vector3(1.2, 0.95, 1.2) * size, Vector3(0.0, 0.4 * size, 0.0))
	if visuals:
		_dress(cell, data)
	add_child(cell)
	_cells[key] = cell


func _dress(cell: Node3D, data: Dictionary) -> void:
	var buffers := {}
	for tree: Array in data.trees:
		var kind: String = KINDS[tree[1]]
		var size: float = tree[2] * (1.25 if tree[1] < 3 else 1.05)
		if not buffers.has(kind):
			buffers[kind] = PackedFloat32Array()
		var buffer: PackedFloat32Array = buffers[kind]
		_push(buffer, Transform3D(Basis(Vector3.UP, tree[3]).scaled(Vector3(size, size, size)), tree[0] - cell.position), Color.WHITE)
		buffers[kind] = buffer
	for kind: String in buffers:
		_plant(cell, _models[kind], buffers[kind], tree_reach(), true)
	for i in 2:
		_plant(cell, _models[["grass_1", "grass_2"][i]], data.grass[i], grass_reach(), false)


func _plant(parent: Node3D, mesh: Mesh, buffer: PackedFloat32Array, reach: float, shadows: bool) -> void:
	if buffer.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = buffer.size() / 16
	multimesh.buffer = buffer
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	node.visibility_range_end = reach + CELL
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(node)


func _fading(model: ArrayMesh, per_plant: bool, materials: Array[ShaderMaterial]) -> ArrayMesh:
	var shader := Shader.new()
	shader.code = Plants.SHADER
	var copy := ArrayMesh.new()
	for i in model.get_surface_count():
		copy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, model.surface_get_arrays(i))
		var material := ShaderMaterial.new()
		material.shader = shader
		var source := model.surface_get_material(i) as BaseMaterial3D
		if source != null:
			material.set_shader_parameter("albedo", source.albedo_color)
		material.set_shader_parameter("per_plant", per_plant)
		copy.surface_set_material(i, material)
		materials.append(material)
	return copy


# --- ferner wald ---

func _compute_wood(key: Vector3i) -> PackedFloat32Array:
	var buffer := PackedFloat32Array()
	var per_side := WOOD_TILE / CELL
	var corner := Vector3(key.x * WOOD_TILE, 0.0, key.y * WOOD_TILE)
	for zi in per_side:
		for xi in per_side:
			for tree: Array in trees_in(Vector2i(key.x * per_side + xi, key.y * per_side + zi)):
				var leafy: bool = tree[1] >= 3
				var size: float = tree[2]
				var shape := Vector3(2.1, 5.2, 2.1) if leafy else Vector3(1.6, 6.4, 1.6)
				var shade := 0.85 + 0.3 * fposmod(tree[3], 1.0)
				var color := (Color(0.32, 0.42, 0.18) if leafy else Color(0.17, 0.29, 0.18)) * shade
				_push(buffer, Transform3D(Basis(Vector3.UP, tree[3]).scaled(shape * size), tree[0] - corner), color)
	return buffer


func _show_wood(key: Vector3i, buffer: PackedFloat32Array) -> void:
	if _woods.has(key):
		return
	var tile := Node3D.new()
	tile.position = Vector3(key.x * WOOD_TILE, 0.0, key.y * WOOD_TILE)
	add_child(tile)
	_plant(tile, _cone, buffer, WOOD_REACH + WOOD_TILE, false)
	_woods[key] = tile


## sechsseitiger kegel, fuß bei 0, höhe 1, halbmesser 1.
func _build_cone() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := TAU * i / 6.0
		var b := TAU * (i + 1) / 6.0
		var n := Vector3(cos((a + b) / 2.0), 0.35, sin((a + b) / 2.0)).normalized()
		for v: Vector3 in [Vector3(cos(a), 0.08, sin(a)), Vector3(0.0, 1.0, 0.0), Vector3(cos(b), 0.08, sin(b))]:
			tool.set_normal(n)
			tool.set_color(Color.WHITE)
			tool.add_vertex(v)
	tool.set_material(_wood_material)
	var mesh := tool.commit()
	return mesh
