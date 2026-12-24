extends Node3D
## die karte: gelände, bach, wald und felsen. modelle aus assets/ (cc0).

const Terrain = preload("res://world/terrain.gd")
const Shapes = preload("res://world/shapes.gd")
const Models = preload("res://world/models.gd")
const Plants = preload("res://world/plants.gd")
const Scenery = preload("res://world/scenery.gd")
const GroundMaterial = preload("res://world/ground_material.gd")
const LandPaint = preload("res://world/land_paint.gd")

const PINES := ["pine_tree_1", "pine_tree_2", "pine_tree_3"]
## laubbäume stehen am bach (pappeln, espen)
const BROADLEAF := ["common_tree_1", "common_tree_2", "common_tree_3"]
const BROADLEAF_REACH := 24.0
const TREE_CELL := 75.0
## gefällte bäume: erst nur der stumpf, ab SPROUT_AT wächst ein setzling, der stumpf verschwindet bei STUMP_GONE_AT.
const SPROUT_AT := 0.1
const SAPLING_SIZE := 0.12
const STUMP_GONE_AT := 0.6

const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled;

varying vec3 world;
global uniform float creek_ice;
global uniform float snow_cover;
global uniform float creek_flood;

void vertex() {
	// bei hochwasser steigt der bach und tritt über die ufer (UV.x: linkes und rechtes ufer)
	VERTEX.x += (UV.x * 2.0 - 1.0) * 8.4 * creek_flood;
	VERTEX.y += 0.75 * creek_flood;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float a = sin(world.z * 2.1 + TIME * 1.7 + sin(world.x * 1.3)) * 0.5;
	float b = sin(world.x * 3.4 - TIME * 1.2 + world.z * 0.9) * 0.5;
	// eis wächst vom ufer her in schollen zu
	float cell = sin(world.x * 0.9 + sin(world.z * 0.7) * 1.4) * sin(world.z * 0.55 + sin(world.x * 0.8)) * 0.5 + 0.5;
	float ice = smoothstep(cell * 0.7, cell * 0.7 + 0.3, creek_ice * 1.05) * smoothstep(0.0, 0.05, creek_ice);
	vec3 ripple = normalize(vec3(b * 0.12 * (1.0 - ice), 1.0, a * 0.12 * (1.0 - ice)));
	NORMAL = normalize((VIEW_MATRIX * vec4(ripple, 0.0)).xyz);
	float glint = smoothstep(0.82, 1.0, sin(world.z * 0.8 + TIME * 1.4 + a * 3.0) * sin(world.x * 2.7 + b * 2.0));
	ALBEDO = mix(vec3(0.05, 0.17, 0.23), vec3(0.45, 0.62, 0.7), glint * 0.5);
	// hochwasser führt erde mit
	ALBEDO = mix(ALBEDO, vec3(0.17, 0.11, 0.055), creek_flood * 0.85);
	ALBEDO = mix(ALBEDO, mix(vec3(0.42, 0.55, 0.62), vec3(0.8, 0.84, 0.9), snow_cover * 0.85), ice);
	ROUGHNESS = mix(mix(0.08, 0.4, creek_flood), 0.45, ice);
	METALLIC = 0.2 * (1.0 - ice) * (1.0 - creek_flood);
	SPECULAR = mix(0.5, 0.25, creek_flood);
	// über den ufern läuft es unregelmäßig aus statt an einer geraden kante
	float bank = min(UV.x, 1.0 - UV.x) * 2.0;
	float ragged = sin(world.z * 0.9 + sin(world.x * 0.6) * 1.5) * 0.06 + sin(world.z * 2.7 + world.x) * 0.03 + 0.1;
	float runs_out = mix(1.0, smoothstep(ragged, ragged + 0.14, bank), smoothstep(0.0, 0.15, creek_flood));
	ALPHA = mix(0.86, 1.0, ice) * runs_out;
}
"""

const TREE_TARGET := 600
const ROCK_TARGET := 70
const SPAWN_X := -6.0
const SPAWN_Z := 10.0

var terrain := Terrain.new()
var tree_positions: Array[Vector3] = []
var rock_positions: Array[Vector3] = []

var plants := Plants.new()
var paint := LandPaint.new()
## für sich allein mit wänden und kulisse; im spiel liegt das ganze tal darum (world/valley.gd)
var standalone := true
var water_material := ShaderMaterial.new()
## boden der mitte und des ganzen tals
var ground_material := GroundMaterial.new()
var ground: MeshInstance3D

var _tree_scales: Array[float] = []
## je baum: [multimesh, platz darin, stellung]
var _tree_slots: Array = []
var _tree_growth: Array[float] = []
var _tree_scale_now: Array[float] = []
var _patches := FastNoiseLite.new()
var _tree_bodies: Array[StaticBody3D] = []
var _stumps: Array[MeshInstance3D] = []
var _rock_nodes: Array[StaticBody3D] = []


func spawn_point() -> Vector3:
	return Vector3(SPAWN_X, terrain.height_at(SPAWN_X, SPAWN_Z) + 0.1, SPAWN_Z)


## blick zum bach.
func spawn_yaw() -> float:
	return -PI / 2.0


func build() -> void:
	_patches.seed = Terrain.SEED + 5
	_patches.frequency = 0.05
	_build_ground()
	_build_water()
	add_child(plants)
	_build_reeds()
	if standalone:
		_build_walls()
	_build_trees()
	_build_rocks()
	_build_cover()
	if standalone:
		var scenery := Scenery.new()
		add_child(scenery)
		scenery.build(terrain, paint.home)
	_build_post(Vector2(SPAWN_X + 4.0, SPAWN_Z - 3.0))
	_build_gold_marker()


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
	var covers := PackedByteArray()
	var indices := PackedInt32Array()
	vertices.resize(side * side)
	normals.resize(side * side)
	colors.resize(side * side)
	covers.resize(side * side * 4)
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
			var parts := paint.cover(wx, wz, h, 0.0, 0.0)
			colors[i] = parts[0]
			GroundMaterial.put(covers, i, parts[1])
	for z in side - 1:
		for x in side - 1:
			var a := z * side + x
			indices.append_array([a, a + 1, a + side, a + 1, a + side + 1, a + side])

	ground = _add_mesh(GroundMaterial.mesh(vertices, normals, colors, covers, indices), ground_material, Vector3.ZERO)

	var shape := HeightMapShape3D.new()
	shape.map_width = side
	shape.map_depth = side
	shape.map_data = heights
	_add_body(shape, Vector3.ZERO)


func _build_water() -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var banks := PackedVector2Array()
	var indices := PackedInt32Array()
	var rows := Terrain.SIZE / 2 + 1
	for i in rows:
		var z := -Terrain.HALF + i * 2.0
		for offset: float in [-3.6, 3.6]:
			vertices.append(Vector3(Terrain.creek_x(z) + offset, Terrain.WATER_LEVEL, z))
			normals.append(Vector3.UP)
			banks.append(Vector2(0.0 if offset < 0.0 else 1.0, 0.0))
	for i in rows - 1:
		var a := i * 2
		indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var shader := Shader.new()
	shader.code = WATER_SHADER
	water_material.shader = shader
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = banks
	arrays[Mesh.ARRAY_INDEX] = indices
	var water := ArrayMesh.new()
	water.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_add_mesh(water, water_material, Vector3.ZERO)


## schilf am ufer, damit man den bach schon von weitem sieht.
func _build_reeds() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = Terrain.SEED + 1
	var places: Array = []
	for i in 1500:
		var z := random.randf_range(-148.0, 148.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := Terrain.creek_x(z) + side * random.randf_range(3.2, 4.8)
		places.append(_plant(random, x, z, 1.2, 2.3))
	plants.scatter(Models.mesh("grass_2"), places, 160.0, false, [Color(0.45, 0.52, 0.2), Color(0.55, 0.55, 0.25), Color(0.36, 0.45, 0.18)])


func _plant(random: RandomNumberGenerator, x: float, z: float, smallest: float, largest: float) -> Transform3D:
	var size := random.randf_range(smallest, largest)
	return Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3(size, size, size)), Vector3(x, terrain.height_at(x, z), z))


## gras in büscheln, blumen auf den wiesen, büsche am bach und im wald.
func _build_cover() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = Terrain.SEED + 3
	var grass := [[], []]
	var total := 0
	while total < 17000:
		var x := random.randf_range(-140.0, 140.0)
		var z := random.randf_range(-145.0, 145.0)
		if absf(x - Terrain.creek_x(z)) < 4.8 or _patches.get_noise_2d(x * 1.3, z * 1.3) < random.randf_range(-0.35, 0.25):
			continue
		grass[total % 2].append(_plant(random, x, z, 0.5, 1.0))
		total += 1
	var shades := [Color(0.4, 0.5, 0.2), Color(0.55, 0.55, 0.26), Color(0.66, 0.6, 0.32), Color(0.34, 0.46, 0.19)]
	for kind in 2:
		plants.scatter(Models.mesh(["grass_1", "grass_2"][kind]), grass[kind], 75.0, false, shades)

	var flowers := [[], [], []]
	for patch in 110:
		var cx := random.randf_range(-90.0, 90.0)
		var cz := random.randf_range(-140.0, 140.0)
		var kind := patch % 3
		for i in random.randi_range(5, 12):
			var x := cx + random.randfn(0.0, 1.6)
			var z := cz + random.randfn(0.0, 1.6)
			if absf(x - Terrain.creek_x(z)) > 4.8:
				flowers[kind].append(_plant(random, x, z, 0.22, 0.36))
	for kind in 3:
		plants.scatter(Models.mesh("flower_%d" % (kind + 1)), flowers[kind], 60.0, false)

	var bushes := [[], [], []]
	var spawn := Vector2(SPAWN_X, SPAWN_Z)
	var placed := 0
	while placed < 420:
		var x := random.randf_range(-140.0, 140.0)
		var z := random.randf_range(-145.0, 145.0)
		if placed % 2 == 0:
			x = Terrain.creek_x(z) + (1.0 if placed % 4 == 0 else -1.0) * random.randf_range(5.5, 11.0)
		elif absf(x) < 55.0 and random.randf() < 0.85:
			continue
		if absf(x - Terrain.creek_x(z)) < 5.0 or Vector2(x, z).distance_to(spawn) < 16.0:
			continue
		bushes[placed % 3].append(_plant(random, x, z, 0.28, 0.6))
		placed += 1
	for kind in 3:
		plants.scatter(Models.mesh("bush_%d" % (kind + 1)), bushes[kind], 220.0, true)


func set_view_distance(factor: float) -> void:
	plants.set_reach(factor)


func clear_plants(owner_id: int, centre: Vector2, size: Vector2, yaw: float) -> void:
	plants.clear(owner_id, centre, size, yaw)


func restore_plants(owner_id: int) -> void:
	plants.restore(owner_id)


func a_grass_spot() -> Vector2:
	return plants.any_spot()


func grass_at(spot: Vector2, radius: float) -> int:
	return plants.count_at(spot, radius)


## alle pflanzen auf der karte zusammen, auch die gerade nicht gezeichneten.
func plant_triangles() -> int:
	var count := plants.triangles
	for i in tree_positions.size():
		count += Models.triangles(_tree_slots[i][0].mesh)
	return count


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

	_plant_trees()

	var trunk_shape := CylinderShape3D.new()
	trunk_shape.radius = 0.3
	trunk_shape.height = 4.0
	var stump_model := Models.mesh("tree_stump_1")
	for i in tree_positions.size():
		var body := Shapes.body(self, Shapes.WORLD, {"kind": "tree", "id": i})
		body.position = tree_positions[i]
		var collider := CollisionShape3D.new()
		collider.shape = trunk_shape
		collider.position.y = 2.0
		body.add_child(collider)
		_tree_bodies.append(body)
		var stump := MeshInstance3D.new()
		stump.mesh = stump_model
		stump.position = tree_positions[i]
		stump.scale = Vector3.ONE * 0.55 * _tree_scales[i]
		stump.visible = false
		add_child(stump)
		_stumps.append(stump)


func _tree_kind(i: int) -> String:
	var at := tree_positions[i]
	var near_water := absf(at.x - Terrain.creek_x(at.z)) < BROADLEAF_REACH
	return (BROADLEAF if near_water else PINES)[i % 3]


func tree_kinds() -> Array:
	var found := {}
	for i in tree_positions.size():
		found[_tree_kind(i)] = true
	return found.keys()


## gebündelt je baumart und kachel, damit nicht sichtbarer wald nicht gezeichnet wird.
func _plant_trees() -> void:
	var groups := {}
	for i in tree_positions.size():
		var at := tree_positions[i]
		var key := [_tree_kind(i), floori(at.x / TREE_CELL), floori(at.z / TREE_CELL)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(i)
	_tree_slots.resize(tree_positions.size())
	_tree_growth.resize(tree_positions.size())
	_tree_growth.fill(1.0)
	_tree_scale_now.resize(tree_positions.size())
	_tree_scale_now.fill(1.0)
	var models := {}
	for key: Array in groups:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		if not models.has(key[0]):
			models[key[0]] = plants.snowy(Models.mesh(key[0]))
		multimesh.mesh = models[key[0]]
		multimesh.instance_count = groups[key].size()
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(instance)
		var slot := 0
		for i: int in groups[key]:
			var size := _tree_scales[i] * (1.25 if key[0].begins_with("pine") else 1.05)
			var stand := Transform3D(Basis(Vector3.UP, i * 2.39996).scaled(Vector3(size, size, size)), tree_positions[i])
			multimesh.set_instance_transform(slot, stand)
			_tree_slots[i] = [multimesh, slot, stand]
			slot += 1


## ausgewachsen und im weg.
func tree_visible(id: int) -> bool:
	return _tree_growth[id] >= 1.0


func tree_growth(id: int) -> float:
	return _tree_growth[id]


func stump_visible(id: int) -> bool:
	return _stumps[id].visible


func tree_collision(id: int) -> int:
	return _tree_bodies[id].collision_layer


## die größe, in der der baum gerade gezeichnet wird, im verhältnis zum ausgewachsenen.
func tree_scale(id: int) -> float:
	return _tree_scale_now[id]


func standing_trees() -> int:
	return range(tree_positions.size()).filter(tree_visible).size()


func set_tree_visible(id: int, standing: bool) -> void:
	set_tree_growth(id, 1.0 if standing else 0.0)


## größe eines nachwachsenden baums, 0 (nichts) bis 1.
static func size_at(growth: float) -> float:
	if growth >= 1.0:
		return 1.0
	if growth <= SPROUT_AT:
		return 0.0
	var t := (growth - SPROUT_AT) / (1.0 - SPROUT_AT)
	return lerpf(SAPLING_SIZE, 1.0, t * t * (3.0 - 2.0 * t))


## 0 = frisch gefällt (nur der stumpf), dann wächst ein setzling, 1 = ausgewachsen.
func set_tree_growth(id: int, growth: float) -> void:
	growth = clampf(growth, 0.0, 1.0)
	_tree_growth[id] = growth
	var scale_now := size_at(growth)
	_tree_scale_now[id] = scale_now
	_stumps[id].visible = growth < STUMP_GONE_AT
	var slot: Array = _tree_slots[id]
	var shown: Transform3D = slot[2]
	shown.basis = shown.basis.scaled(Vector3.ONE * scale_now)
	slot[0].set_instance_transform(slot[1], shown if scale_now > 0.0 else Transform3D(Basis().scaled(Vector3.ZERO), tree_positions[id]))
	_tree_bodies[id].collision_layer = Shapes.WORLD if growth >= 1.0 else 0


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
		_stone(body, "stone_4" if i % 2 == 0 else "stone_5", Vector3(0.0, 0.1, 0.0), 1.05)
		_stone(body, "stone_2", Vector3(0.7, 0.05, 0.3), 0.8)
		Shapes.collider(body, Vector3(1.6, 0.9, 1.1), Vector3(0.15, 0.35, 0.05))
		_rock_nodes.append(body)


func _stone(body: Node3D, model: String, at: Vector3, size: float) -> void:
	var stone := MeshInstance3D.new()
	stone.mesh = Models.mesh(model)
	stone.position = at
	stone.scale = Vector3.ONE * size
	# das paket ist fast weiss, hier gedeckter fels
	stone.material_override = Shapes.flat(Color(0.45, 0.43, 0.4))
	body.add_child(stone)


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


## platzhalter: ein gelb-weiß gestrichener pfahl und helle kiesflecken im ufer des goldfundes.
func _build_gold_marker() -> void:
	var field: Dictionary = Terrain.gold_field()
	var at: Vector2 = field.at + Vector2(7.0, 0.0)
	var base := Vector3(at.x, terrain.height_at(at.x, at.y), at.y)
	for i in 5:
		var color := Color(0.95, 0.75, 0.1) if i % 2 == 0 else Color(0.92, 0.9, 0.85)
		_add_box(Vector3(0.15, 0.5, 0.15), base + Vector3(0.0, 0.25 + i * 0.5, 0.0), color)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.15, 2.5, 0.15)
	_add_body(shape, base + Vector3(0.0, 1.25, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = Terrain.SEED + 9
	for i in 24:
		var spot: Vector2 = field.at + Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(-14.0, 14.0))
		_add_box(Vector3(rng.randf_range(0.4, 1.0), 0.06, rng.randf_range(0.4, 1.0)), Vector3(spot.x, terrain.height_at(spot.x, spot.y) + 0.03, spot.y), Color(0.78, 0.7, 0.5))


func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material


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
