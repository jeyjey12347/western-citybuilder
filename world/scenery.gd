extends Node3D
## alles jenseits der karte: weiterlaufender boden, wald am hang und berge am horizont.

const Terrain = preload("res://world/terrain.gd")

const OUTER := 440.0
const STEP := 8.0

var _noise := FastNoiseLite.new()


func build(terrain: Terrain, ground: Callable) -> void:
	_noise.seed = Terrain.SEED + 7
	_noise.frequency = 0.01
	_build_land(terrain, ground)
	_build_forest(terrain)
	_build_mountains()


func _height(terrain: Terrain, x: float, z: float) -> float:
	var h := terrain.height_at(clampf(x, -Terrain.HALF, Terrain.HALF), clampf(z, -Terrain.HALF, Terrain.HALF))
	var out := maxf(maxf(absf(x), absf(z)) - Terrain.HALF, 0.0)
	# am rand knapp darunter, damit nichts durchblitzt
	return h + _noise.get_noise_2d(x, z) * minf(out * 0.12, 14.0) - (0.4 if out <= 0.0 else 0.0)


func _build_land(terrain: Terrain, ground: Callable) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cells := int(OUTER * 2.0 / STEP)
	for zi in cells:
		for xi in cells:
			var x := -OUTER + xi * STEP
			var z := -OUTER + zi * STEP
			# die karte selbst bleibt frei
			if absf(x + STEP / 2.0) < Terrain.HALF - STEP and absf(z + STEP / 2.0) < Terrain.HALF - STEP:
				continue
			var corners := [Vector2(x, z), Vector2(x + STEP, z), Vector2(x, z + STEP), Vector2(x + STEP, z), Vector2(x + STEP, z + STEP), Vector2(x, z + STEP)]
			for c: Vector2 in corners:
				var h := _height(terrain, c.x, c.y)
				tool.set_color(ground.call(c.x, c.y, h))
				tool.add_vertex(Vector3(c.x, h, c.y))
	tool.generate_normals()
	_add(tool.commit())


func _build_forest(terrain: Terrain) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 2.0
	cone.height = 8.0
	cone.radial_segments = 6
	cone.rings = 1
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.15, 0.27, 0.19)
	material.roughness = 1.0
	cone.material = material
	var random := RandomNumberGenerator.new()
	random.seed = Terrain.SEED + 8
	var places: Array[Transform3D] = []
	while places.size() < 2600:
		var x := random.randf_range(-OUTER + 10.0, OUTER - 10.0)
		var z := random.randf_range(-OUTER + 10.0, OUTER - 10.0)
		if maxf(absf(x), absf(z)) < Terrain.HALF + 4.0 or absf(x - Terrain.creek_x(clampf(z, -150.0, 150.0))) < 10.0:
			continue
		if _noise.get_noise_2d(x * 2.0, z * 2.0) < -0.05:
			continue
		var size := random.randf_range(0.7, 1.4)
		places.append(Transform3D(Basis().scaled(Vector3(size, size, size)), Vector3(x, _height(terrain, x, z) + 3.6 * size, z)))
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = cone
	multimesh.instance_count = places.size()
	for i in places.size():
		multimesh.set_instance_transform(i, places[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(instance)


## zwei bergketten: unten wald, oben fels, schnee nur auf den höchsten gipfeln.
func _build_mountains() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var random := RandomNumberGenerator.new()
	random.seed = Terrain.SEED + 9
	for ring: Array in [[470.0, 30.0, 85.0, 90], [660.0, 70.0, 175.0, 80]]:
		var radius: float = ring[0]
		var count: int = ring[3]
		# kammlinie: große wellen plus zacken
		var crest: Array[Vector3] = []
		for i in count:
			var angle := TAU * i / count
			var swell := 0.5 + 0.5 * sin(angle * 5.0 + radius) * sin(angle * 2.0 + 1.3)
			var height: float = lerpf(ring[1], ring[2], clampf(swell + random.randf_range(-0.3, 0.3), 0.0, 1.0))
			var reach := radius + random.randf_range(-25.0, 25.0)
			crest.append(Vector3(cos(angle) * reach, height, sin(angle) * reach))
		for i in count:
			var a := crest[i]
			var b := crest[(i + 1) % count]
			# halbe höhe als zwischenkante, damit die hänge nicht glatt sind
			var mid_a := Vector3(a.x, 0.0, a.z) * ((radius - 45.0 + random.randf_range(-12.0, 12.0)) / radius) + Vector3(0.0, a.y * 0.45, 0.0)
			var next := Vector3(b.x, 0.0, b.z) * ((radius - 45.0) / radius) + Vector3(0.0, b.y * 0.45, 0.0)
			var foot_a := Vector3(a.x, 0.0, a.z) * ((radius - 90.0) / radius) + Vector3(0.0, -12.0, 0.0)
			var foot_b := Vector3(b.x, 0.0, b.z) * ((radius - 90.0) / radius) + Vector3(0.0, -12.0, 0.0)
			for face: Array in [[mid_a, a, b], [mid_a, b, next], [foot_a, mid_a, next], [foot_a, next, foot_b]]:
				var middle: Vector3 = (face[0] + face[1] + face[2]) / 3.0
				var color := Color(0.2, 0.3, 0.23).lerp(Color(0.4, 0.38, 0.38), smoothstep(30.0, 65.0, middle.y))
				color = color.lerp(Color(0.86, 0.88, 0.93), smoothstep(100.0, 130.0, middle.y))
				color = color.darkened(random.randf_range(0.0, 0.12))
				for v: Vector3 in face:
					tool.set_color(color)
					tool.add_vertex(v)
	tool.generate_normals()
	_add(tool.commit())


func _add(mesh: ArrayMesh) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
