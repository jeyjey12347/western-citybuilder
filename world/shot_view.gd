extends Node3D
## was man von einem schuss sieht: schwarzpulverrauch, mündungsblitz, einschlag, löcher in der zielscheibe.
## liegt unter World, alle orte sind weltkoordinaten.

const Shapes = preload("res://world/shapes.gd")

const MAX_PUFFS := 8
const SMOKE_SECONDS := 3.0
const FLASH_SECONDS := 0.06
const CENTER_Y := 1.3
## vorderseite der scheibe vor der achse des pfostens
const FACE_Z := 0.09
const DISCS := [[0.5, Color(0.86, 0.8, 0.66)], [0.4, Color(0.2, 0.17, 0.15)], [0.3, Color(0.86, 0.8, 0.66)], [0.2, Color(0.2, 0.17, 0.15)], [0.1, Color(0.75, 0.16, 0.1)]]
const DUST := Color(0.55, 0.46, 0.33)

var state: RefCounted
## für die höhe, auf der eine scheibe steht
var view: Node3D

var _puffs: Array = []
var _light := OmniLight3D.new()
var _flash := 0.0
var _holes := {}
var _material: StandardMaterial3D


func _ready() -> void:
	_light.light_color = Color(1.0, 0.75, 0.4)
	_light.omni_range = 9.0
	_light.visible = false
	add_child(_light)


func puffs() -> int:
	return _puffs.size()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		_light.visible = _flash > 0.0
	for puff: Dictionary in _puffs.duplicate():
		puff.left -= delta
		if puff.left <= 0.0:
			puff.node.queue_free()
			_puffs.erase(puff)
	for site_id: int in _holes.keys():
		if not state.marks.has(site_id):
			_holes[site_id].queue_free()
			_holes.erase(site_id)


## rauch und blitz an der mündung.
func shot(muzzle: Vector3, aim: Vector3, smoke: float) -> void:
	_light.position = muzzle
	_light.light_energy = 4.0 * smoke
	_light.visible = true
	_flash = FLASH_SECONDS
	var wind := float(state.weather.look().wind)
	_puff(muzzle, aim, int(16 * smoke) + 5, SMOKE_SECONDS, 7.0, 0.5, 1.0, Color(0.88, 0.87, 0.84, 0.22), Vector3(0.6 + 3.0 * wind, 0.5, 0.2 + wind))


## staub, holzsplitter oder steinsplitter, wo die kugel stecken bleibt.
func impact(at: Vector3, aim: Vector3, color: Color = DUST) -> void:
	_puff(at, -aim + Vector3.UP * 0.6, 10, 0.7, 2.2, 0.08, 0.3, Color(color, 0.9), Vector3(0.0, -4.0, 0.0))


func _puff(at: Vector3, way: Vector3, amount: int, seconds: float, speed: float, small: float, large: float, color: Color, pull: Vector3) -> void:
	while _puffs.size() >= MAX_PUFFS:
		_puffs.pop_front().node.queue_free()
	var particles := GPUParticles3D.new()
	particles.position = at
	particles.amount = amount
	particles.lifetime = seconds
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.local_coords = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3(-14, -8, -14), Vector3(28, 16, 28))
	var process := ParticleProcessMaterial.new()
	process.direction = way.normalized()
	process.spread = 22.0
	process.initial_velocity_min = speed * 0.3
	process.initial_velocity_max = speed
	process.damping_min = 1.2
	process.damping_max = 2.0
	process.gravity = pull
	process.scale_min = small
	process.scale_max = large
	# die wolke geht erst auf, wenn sie von der mündung weg ist
	var grow := CurveTexture.new()
	grow.curve = Curve.new()
	grow.curve.add_point(Vector2(0.0, 0.12))
	grow.curve.add_point(Vector2(0.35, 0.75))
	grow.curve.add_point(Vector2(1.0, 1.0))
	process.scale_curve = grow
	process.color = color
	var ramp := GradientTexture1D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	ramp.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	process.color_ramp = ramp
	particles.process_material = process
	var quad := QuadMesh.new()
	quad.material = _soft()
	particles.draw_pass_1 = quad
	add_child(particles)
	particles.emitting = true
	_puffs.append({"node": particles, "left": seconds + 0.3})


func _soft() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_material.billboard_keep_scale = true
		_material.vertex_color_use_as_albedo = true
		_material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		var soft := GradientTexture2D.new()
		soft.width = 64
		soft.height = 64
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(0.5, 0.5)
		soft.fill_to = Vector2(0.5, 0.0)
		soft.gradient = Gradient.new()
		soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		_material.albedo_texture = soft
	return _material


# --- zielscheibe ---

## die ringe auf der scheibe; `node` ist der knoten des gebäudes.
static func draw_rings(node: Node3D) -> void:
	for i in DISCS.size():
		_disc(node, DISCS[i][0], Vector3(0.0, CENTER_Y, FACE_Z + 0.002 + i * 0.002), DISCS[i][1])


static func _disc(node: Node3D, radius: float, at: Vector3, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.002
	mesh.radial_segments = 28
	mesh.rings = 1
	var disc := MeshInstance3D.new()
	disc.mesh = mesh
	disc.material_override = Shapes.flat(color)
	disc.position = at
	disc.rotation.x = PI / 2.0
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(disc)


func _frame(site: RefCounted) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, site.yaw), Vector3(site.position.x, view.base_height(site.building, site.position, site.yaw), site.position.y))


func target_center(site: RefCounted) -> Vector3:
	return _frame(site) * Vector3(0.0, CENTER_Y, FACE_Z)


## wo auf der scheibe der einschlag liegt, in metern von der mitte; Vector2.INF von hinten.
func on_target(site: RefCounted, at: Vector3) -> Vector2:
	var here := _frame(site).affine_inverse() * at
	return Vector2(here.x, here.y - CENTER_Y) if here.z > 0.0 else Vector2.INF


func show_holes(site: RefCounted) -> void:
	if _holes.has(site.id):
		_holes[site.id].queue_free()
	var node := Node3D.new()
	node.transform = _frame(site)
	add_child(node)
	_holes[site.id] = node
	for at: Vector2 in state.marks.get(site.id, []):
		_disc(node, 0.014, Vector3(at.x, at.y + CENTER_Y, FACE_Z + 0.014), Color(0.02, 0.02, 0.02))
