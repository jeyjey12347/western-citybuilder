extends RefCounted
## lädt die freien modelle aus assets/ und backt jedes zu einem einzigen netz zusammen.

const FOLDER := "res://assets/nature/"

static var _cache := {}


static func mesh(name: String) -> ArrayMesh:
	if not _cache.has(name):
		var scene: Node = (load(FOLDER + name + ".glb") as PackedScene).instantiate()
		var parts := {}
		_collect(scene, Transform3D.IDENTITY, parts)
		scene.free()
		var result := ArrayMesh.new()
		for material: Material in parts:
			(parts[material] as SurfaceTool).commit(result)
			result.surface_set_material(result.get_surface_count() - 1, material)
		_cache[name] = result
	return _cache[name]


static func triangles(model: ArrayMesh) -> int:
	var count := 0
	for i in model.get_surface_count():
		var arrays := model.surface_get_arrays(i)
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		count += (indices.size() if indices != null and indices.size() > 0 else arrays[Mesh.ARRAY_VERTEX].size()) / 3
	return count


static func _collect(node: Node, parent: Transform3D, parts: Dictionary) -> void:
	var here := parent * (node as Node3D).transform if node is Node3D else parent
	if node is MeshInstance3D:
		for i in node.mesh.get_surface_count():
			var material: Material = node.get_active_material(i)
			if not parts.has(material):
				parts[material] = SurfaceTool.new()
			(parts[material] as SurfaceTool).append_from(node.mesh, i, here)
	for child in node.get_children():
		_collect(child, here, parts)
