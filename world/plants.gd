extends Node3D
## büsche, gras und blumen. nur schmuck: in kacheln gebündelt und weicht bauplätzen.

const Models = preload("res://world/models.gd")

const CELL := 25.0
## pflanzen wachsen am rand der sichtweite weich heran, statt aufzuspringen
const SHADER := """
shader_type spatial;
render_mode cull_disabled;

uniform vec3 albedo : source_color = vec3(1.0);
uniform bool per_plant = false;
uniform float fade_end = 100.0;
global uniform float snow_cover;

void vertex() {
	float gap = distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	VERTEX *= 1.0 - smoothstep(fade_end * 0.75, fade_end, gap);
	if (per_plant) {
		// gras und kraut versinken im schnee
		VERTEX.y *= 1.0 - 0.75 * snow_cover;
	}
}

void fragment() {
	ALBEDO = per_plant ? pow(COLOR.rgb, vec3(2.2)) : albedo;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	ALBEDO = mix(ALBEDO, vec3(0.79, 0.83, 0.9), snow_cover * 0.9 * smoothstep(0.15, 0.6, up));
}
"""

var triangles := 0

## kachel -> [{"at", "multimesh", "index", "transform", "hidden"}]
var _cells := {}
var _cleared := {}
## [{"nodes", "materials", "reach"}] je sorte
var _kinds: Array = []
var _shader := Shader.new()
var _factor := 1.0


func _init() -> void:
	_shader.code = SHADER


## sichtweite aller sorten als vielfaches ihrer grundweite.
func set_reach(factor: float) -> void:
	_factor = factor
	for kind: Dictionary in _kinds:
		var fade_end: float = kind.reach * factor
		for material: ShaderMaterial in kind.materials:
			material.set_shader_parameter("fade_end", fade_end)
		for node: MultiMeshInstance3D in kind.nodes:
			# die kachel selbst geht erst weg, wenn alles darin unsichtbar ist
			node.visibility_range_end = fade_end + CELL


func shortest_reach() -> float:
	return _kinds.map(func(k: Dictionary) -> float: return k.reach * _factor).min()


## abstand zwischen "unsichtbar geschrumpft" und "kachel abgeschaltet".
func smallest_margin() -> float:
	var margin := INF
	for kind: Dictionary in _kinds:
		for node: MultiMeshInstance3D in kind.nodes:
			margin = minf(margin, node.visibility_range_end - kind.materials[0].get_shader_parameter("fade_end"))
	return margin


## dasselbe netz mit dem weich ausblendenden material.
func _fading(model: ArrayMesh, per_plant: bool, materials: Array) -> ArrayMesh:
	var copy := ArrayMesh.new()
	for i in model.get_surface_count():
		copy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, model.surface_get_arrays(i))
		var material := ShaderMaterial.new()
		material.shader = _shader
		var source := model.surface_get_material(i) as BaseMaterial3D
		if source != null:
			material.set_shader_parameter("albedo", source.albedo_color)
		material.set_shader_parameter("per_plant", per_plant)
		copy.surface_set_material(i, material)
		materials.append(material)
	return copy


## dasselbe modell ohne ausblenden in der ferne, aber mit schnee auf den ästen (für die bäume der mitte).
func snowy(model: ArrayMesh) -> ArrayMesh:
	var materials := []
	var copy := _fading(model, false, materials)
	for material: ShaderMaterial in materials:
		material.set_shader_parameter("fade_end", 1000000.0)
	return copy


## eine sorte verteilen. draw_distance ist die grundweite bei sichtweite 100 %.
func scatter(model: ArrayMesh, transforms: Array, draw_distance: float, shadows: bool, shades: Array = []) -> void:
	var by_cell := {}
	for i in transforms.size():
		var key := _key(Vector2(transforms[i].origin.x, transforms[i].origin.z))
		if not by_cell.has(key):
			by_cell[key] = []
		by_cell[key].append(i)
	triangles += Models.triangles(model) * transforms.size()
	var kind := {"reach": draw_distance, "materials": [], "nodes": []}
	var fading := _fading(model, not shades.is_empty(), kind.materials)
	_kinds.append(kind)
	for key: Vector2i in by_cell:
		var middle := Vector3((key.x + 0.5) * CELL, 0.0, (key.y + 0.5) * CELL)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = not shades.is_empty()
		multimesh.mesh = fading
		multimesh.instance_count = by_cell[key].size()
		var node := MultiMeshInstance3D.new()
		node.multimesh = multimesh
		node.position = middle
		kind.nodes.append(node)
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
	set_reach(_factor)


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
