extends Node3D
## testkarte für phase 1. alle formen sind platzhalter.

const Terrain = preload("res://world/terrain.gd")
const Shapes = preload("res://world/shapes.gd")

const TREE_TARGET := 600
const ROCK_TARGET := 70
const SPAWN_X := -6.0
const SPAWN_Z := 10.0

var terrain := Terrain.new()
var tree_positions: Array[Vector3] = []
var rock_positions: Array[Vector3] = []

var _tree_scales: Array[float] = []
var _tree_meshes: Array[MultiMesh] = []
var _tree_bodies: Array[StaticBody3D] = []
var _stumps: Array[MeshInstance3D] = []
var _rock_nodes: Array[StaticBody3D] = []


func spawn_point() -> Vector3:
	return Vector3(SPAWN_X, terrain.height_at(SPAWN_X, SPAWN_Z) + 0.1, SPAWN_Z)


## blick zum bach.
func spawn_yaw() -> float:
	return -PI / 2.0


func build() -> void:
	_build_ground()
	_build_water()
	_build_reeds()
	_build_walls()
	_build_trees()
	_build_rocks()
	_build_post(Vector2(SPAWN_X + 4.0, SPAWN_Z - 3.0))


func _build_ground() -> void:
	var side := Terrain.SIZE + 1
	var heights := PackedFloat32Array()
	heights.resize(side * side)
	for z in side:
		for x in side:
			heights[z * side + x] = terrain.height_at(x - Terrain.HALF, z - Terrain.HALF)

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	vertices.resize(side * side)
	normals.resize(side * side)
	colors.resize(side * side)
	for z in side:
		for x in side:
			var i := z * side + x
			var h := heights[i]
			var wx := x - Terrain.HALF
			var wz := z - Terrain.HALF
			vertices[i] = Vector3(wx, h, wz)
			var left := heights[i - 1] if x > 0 else h
			var right := heights[i + 1] if x < side - 1 else h
			var up := heights[i - side] if z > 0 else h
			var down := heights[i + side] if z < side - 1 else h
			normals[i] = Vector3(left - right, 2.0, up - down).normalized()
			colors[i] = _ground_color(wx, wz, h)
	for z in side - 1:
		for x in side - 1:
			var a := z * side + x
			indices.append_array([a, a + 1, a + side, a + 1, a + side + 1, a + side])

	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	_add_mesh(_array_mesh(vertices, normals, colors, indices), material, Vector3.ZERO)

	var shape := HeightMapShape3D.new()
	shape.map_width = side
	shape.map_depth = side
	shape.map_data = heights
	_add_body(shape, Vector3.ZERO)


func _ground_color(x: float, z: float, h: float) -> Color:
	var from_creek := absf(x - Terrain.creek_x(z))
	if from_creek < 4.5:
		return Color(0.55, 0.48, 0.34)
	var grass := Color(0.42, 0.52, 0.25).lerp(Color(0.62, 0.58, 0.3), clampf(0.5 + 0.35 * sin(x * 0.11) * cos(z * 0.07), 0.0, 1.0))
	return grass.lerp(Color(0.45, 0.4, 0.3), clampf((h - 5.0) / 10.0, 0.0, 1.0))


func _build_water() -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var rows := Terrain.SIZE / 2 + 1
	for i in rows:
		var z := -Terrain.HALF + i * 2.0
		for offset: float in [-3.6, 3.6]:
			vertices.append(Vector3(Terrain.creek_x(z) + offset, Terrain.WATER_LEVEL, z))
			normals.append(Vector3.UP)
			colors.append(Color(0.22, 0.42, 0.55, 0.75))
	for i in rows - 1:
		var a := i * 2
		indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.15
	_add_mesh(_array_mesh(vertices, normals, colors, indices), material, Vector3.ZERO)


## schilf am ufer, damit man den bach schon von weitem sieht.
func _build_reeds() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = Terrain.SEED + 1
	var blade := CylinderMesh.new()
	blade.top_radius = 0.0
	blade.bottom_radius = 0.09
	blade.height = 0.9
	blade.radial_segments = 4
	blade.rings = 1
	blade.material = _flat(Color(0.36, 0.45, 0.17))
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = blade
	multimesh.instance_count = 2400
	for i in multimesh.instance_count:
		var z := random.randf_range(-148.0, 148.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := Terrain.creek_x(z) + side * random.randf_range(3.3, 5.2)
		var size := random.randf_range(0.6, 1.3)
		var at := Vector3(x, terrain.height_at(x, z) + 0.4 * size, z)
		multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(size, size, size)), at))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(instance)


func _build_walls() -> void:
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.0 if side.x != 0.0 else 302.0, 80.0, 1.0 if side.z != 0.0 else 302.0)
		_add_body(shape, side * (Terrain.HALF - 0.5) + Vector3(0.0, 30.0, 0.0))


func _build_trees() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = Terrain.SEED
	var spawn := Vector2(SPAWN_X, SPAWN_Z)
	var attempts := 0
	while tree_positions.size() < TREE_TARGET and attempts < TREE_TARGET * 20:
		attempts += 1
		var x := random.randf_range(-145.0, 145.0)
		var z := random.randf_range(-145.0, 145.0)
		if absf(x - Terrain.creek_x(z)) < 8.0 or Vector2(x, z).distance_to(spawn) < 22.0:
			continue
		# im talboden stehen weniger bäume als an den hängen
		if absf(x) < 65.0 and random.randf() < 0.75:
			continue
		tree_positions.append(Vector3(x, terrain.height_at(x, z) - 0.1, z))
		_tree_scales.append(random.randf_range(0.75, 1.35))

	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.28
	trunk.height = 3.0
	trunk.radial_segments = 6
	trunk.rings = 1
	trunk.material = Shapes.flat(Color(0.35, 0.24, 0.15))
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 1.7
	crown.height = 5.0
	crown.radial_segments = 7
	crown.rings = 1
	crown.material = Shapes.flat(Color(0.17, 0.32, 0.2))
	_tree_meshes = [_add_multimesh(trunk, 1.5), _add_multimesh(crown, 4.8)]

	var trunk_shape := CylinderShape3D.new()
	trunk_shape.radius = 0.3
	trunk_shape.height = 4.0
	for i in tree_positions.size():
		var body := Shapes.body(self, Shapes.WORLD, {"kind": "tree", "id": i})
		body.position = tree_positions[i]
		var collider := CollisionShape3D.new()
		collider.shape = trunk_shape
		collider.position.y = 2.0
		body.add_child(collider)
		_tree_bodies.append(body)
		var stump := Shapes.cylinder(self, 0.3, 0.45, tree_positions[i] + Vector3(0.0, 0.2, 0.0), Color(0.45, 0.32, 0.2))
		stump.visible = false
		_stumps.append(stump)


func _add_multimesh(mesh: Mesh, lift: float) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = tree_positions.size()
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	instance.set_meta("lift", lift)
	multimesh.set_meta("lift", lift)
	add_child(instance)
	for i in tree_positions.size():
		multimesh.set_instance_transform(i, _tree_transform(i, lift))
	return multimesh


func _tree_transform(i: int, lift: float) -> Transform3D:
	var size := _tree_scales[i]
	return Transform3D(Basis().scaled(Vector3(size, size, size)), tree_positions[i] + Vector3(0.0, lift * size, 0.0))


func tree_visible(id: int) -> bool:
	return not _stumps[id].visible


func set_tree_visible(id: int, standing: bool) -> void:
	_stumps[id].visible = not standing
	for multimesh in _tree_meshes:
		var lift: float = multimesh.get_meta("lift")
		var hidden := Transform3D(Basis().scaled(Vector3.ZERO), tree_positions[id])
		multimesh.set_instance_transform(id, _tree_transform(id, lift) if standing else hidden)
	_tree_bodies[id].collision_layer = Shapes.WORLD if standing else 0


func _build_rocks() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = Terrain.SEED + 2
	var spawn := Vector2(SPAWN_X, SPAWN_Z)
	var attempts := 0
	while rock_positions.size() < ROCK_TARGET and attempts < ROCK_TARGET * 30:
		attempts += 1
		var x := random.randf_range(-130.0, 130.0)
		var z := random.randf_range(-140.0, 140.0)
		# die ersten paar liegen nah am start, damit man sie findet
		if rock_positions.size() < 6:
			x = SPAWN_X - random.randf_range(8.0, 30.0)
			z = SPAWN_Z + random.randf_range(-30.0, 30.0)
		var at := Vector2(x, z)
		if absf(x - Terrain.creek_x(z)) < 6.0 or at.distance_to(spawn) < 10.0:
			continue
		if tree_positions.any(func(p: Vector3) -> bool: return Vector2(p.x, p.z).distance_to(at) < 3.0):
			continue
		rock_positions.append(Vector3(x, terrain.height_at(x, z), z))
	for i in rock_positions.size():
		var body := Shapes.body(self, Shapes.WORLD, {"kind": "rock", "id": i})
		body.position = rock_positions[i]
		body.rotation.y = random.randf_range(0.0, TAU)
		Shapes.box(body, Vector3(1.3, 0.8, 1.0), Vector3(0.0, 0.3, 0.0), Color(0.5, 0.49, 0.47), 8.0)
		Shapes.box(body, Vector3(0.7, 0.6, 0.8), Vector3(0.6, 0.2, 0.25), Color(0.56, 0.55, 0.52), -12.0)
		Shapes.collider(body, Vector3(1.6, 0.9, 1.1), Vector3(0.15, 0.35, 0.05))
		_rock_nodes.append(body)


func set_rock_visible(id: int, there: bool) -> void:
	_rock_nodes[id].visible = there
	_rock_nodes[id].collision_layer = Shapes.WORLD if there else 0


## messpfosten: fünf abschnitte zu je 0,5 m.
func _build_post(at: Vector2) -> void:
	var base := Vector3(at.x, terrain.height_at(at.x, at.y), at.y)
	for i in 5:
		var color := Color(0.85, 0.2, 0.15) if i % 2 == 0 else Color(0.92, 0.9, 0.85)
		_add_box(Vector3(0.15, 0.5, 0.15), base + Vector3(0.0, 0.25 + i * 0.5, 0.0), color)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.15, 2.5, 0.15)
	_add_body(shape, base + Vector3(0.0, 1.25, 0.0))


func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material


func _array_mesh(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_mesh(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
	return instance


func _add_box(size: Vector3, at: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	_add_mesh(box, _flat(color), at)


func _add_body(shape: Shape3D, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
