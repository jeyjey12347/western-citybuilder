extends RefCounted
## kleine helfer für platzhalter-formen und antippbare körper.

## kollisionsebenen
const WORLD := 1
const ITEM := 2
const GHOST := 4

static var _materials := {}


static func flat(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 1.0
		if color.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_materials[color] = material
	return _materials[color]


static func box(parent: Node3D, size: Vector3, at: Vector3, color: Color, tilt_degrees: float = 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _instance(parent, mesh, at, color, Vector3(0.0, 0.0, deg_to_rad(tilt_degrees)))


## runder stamm entlang der längsten waagrechten seite eines quaders.
static func log_shape(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var along_x := size.x >= size.z
	var mesh := CylinderMesh.new()
	mesh.top_radius = size.y / 2.0
	mesh.bottom_radius = size.y / 2.0
	mesh.height = size.x if along_x else size.z
	mesh.radial_segments = 8
	mesh.rings = 1
	var turn := Vector3(0.0, 0.0, PI / 2.0) if along_x else Vector3(PI / 2.0, 0.0, 0.0)
	return _instance(parent, mesh, at, color, turn)


static func cylinder(parent: Node3D, radius: float, height: float, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	return _instance(parent, mesh, at, color, Vector3.ZERO)


static func _instance(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, turn: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = flat(color)
	instance.position = at
	instance.rotation = turn
	parent.add_child(instance)
	return instance


## körper mit box-kollision; meta "target" beschreibt, was man da ansieht.
static func body(parent: Node3D, layer: int, target: Dictionary = {}) -> StaticBody3D:
	var node := StaticBody3D.new()
	node.collision_layer = layer
	node.collision_mask = 0
	if not target.is_empty():
		node.set_meta("target", target)
	parent.add_child(node)
	return node


static func collider(body_node: Node3D, size: Vector3, at: Vector3, tilt_degrees: float = 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = at
	node.rotation.z = deg_to_rad(tilt_degrees)
	body_node.add_child(node)
