extends Node3D
## büsche, gras und blumen. nur schmuck: in kacheln gebündelt und weicht bauplätzen.

const Models = preload("res://world/models.gd")

const CELL := 25.0

var triangles := 0

## kachel -> [{"at", "multimesh", "index", "transform", "hidden"}]
var _cells := {}
var _cleared := {}


## eine sorte verteilen. weiter als draw_distance wird sie nicht gezeichnet.
func scatter(model: ArrayMesh, transforms: Array, draw_distance: float, shadows: bool, material: Material = null, shades: Array = []) -> void:
	var by_cell := {}
	for i in transforms.size():
		var key := _key(Vector2(transforms[i].origin.x, transforms[i].origin.z))
		if not by_cell.has(key):
			by_cell[key] = []
		by_cell[key].append(i)
	triangles += Models.triangles(model) * transforms.size()
	for key: Vector2i in by_cell:
		var middle := Vector3((key.x + 0.5) * CELL, 0.0, (key.y + 0.5) * CELL)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = not shades.is_empty()
		multimesh.mesh = model
		multimesh.instance_count = by_cell[key].size()
		var node := MultiMeshInstance3D.new()
		node.multimesh = multimesh
		node.position = middle
		node.material_override = material
		node.visibility_range_end = draw_distance
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(node)
		if not _cells.has(key):
			_cells[key] = []
		var slot := 0
		for i: int in by_cell[key]:
			var local: Transform3D = transforms[i]
			local.origin -= middle
			multimesh.set_instance_transform(slot, local)
			if not shades.is_empty():
				multimesh.set_instance_color(slot, shades[i % shades.size()])
			_cells[key].append({"at": Vector2(transforms[i].origin.x, transforms[i].origin.z), "multimesh": multimesh, "index": slot, "transform": local, "hidden": false})
			slot += 1


func _key(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.y / CELL))


## alles in einem gedrehten rechteck ausblenden, gemerkt unter "owner".
func clear(owner_id: int, centre: Vector2, size: Vector2, yaw: float) -> void:
	if _cleared.has(owner_id):
		return
	var gone := []
	var reach := size.length() / 2.0 + 1.0
	for x in range(_key(centre - Vector2(reach, reach)).x, _key(centre + Vector2(reach, reach)).x + 1):
		for z in range(_key(centre - Vector2(reach, reach)).y, _key(centre + Vector2(reach, reach)).y + 1):
			for entry: Dictionary in _cells.get(Vector2i(x, z), []):
				var gap: Vector2 = entry.at - centre
				var local := Vector2(cos(yaw) * gap.x - sin(yaw) * gap.y, sin(yaw) * gap.x + cos(yaw) * gap.y)
				if entry.hidden or absf(local.x) > size.x / 2.0 + 0.4 or absf(local.y) > size.y / 2.0 + 0.4:
					continue
				entry.hidden = true
				entry.multimesh.set_instance_transform(entry.index, Transform3D(Basis().scaled(Vector3.ZERO), entry.transform.origin))
				gone.append(entry)
	_cleared[owner_id] = gone


func restore(owner_id: int) -> void:
	for entry: Dictionary in _cleared.get(owner_id, []):
		entry.hidden = false
		entry.multimesh.set_instance_transform(entry.index, entry.transform)
	_cleared.erase(owner_id)


func cleared_owners() -> Array:
	return _cleared.keys()


func count_at(spot: Vector2, radius: float) -> int:
	var count := 0
	for x in range(_key(spot - Vector2(radius, radius)).x, _key(spot + Vector2(radius, radius)).x + 1):
		for z in range(_key(spot - Vector2(radius, radius)).y, _key(spot + Vector2(radius, radius)).y + 1):
			for entry: Dictionary in _cells.get(Vector2i(x, z), []):
				if not entry.hidden and entry.at.distance_to(spot) <= radius:
					count += 1
	return count


func any_spot() -> Vector2:
	for key: Vector2i in _cells:
		if absi(key.x) < 2 and absi(key.y) < 2 and not _cells[key].is_empty():
			return _cells[key][0].at
	return Vector2.ZERO
