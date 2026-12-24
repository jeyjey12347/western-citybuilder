extends Node3D
## zeichnet die bewohner in der nähe der kamera, gebündelt je körperteil.

const Population = preload("res://sim/population.gd")

const NEAR_RANGE := 60.0
const MID_RANGE := 200.0
const NEAR_MAX := 60
const MID_MAX := 120
const LABELS := 6
const LABEL_RANGE := 9.0

## [maße, lage zur figurmitte am boden, farbe]
const BODY := {
	"torso": [Vector3(0.46, 0.66, 0.28), Vector3(0.0, 1.08, 0.0), Color.WHITE],
	"head": [Vector3(0.28, 0.3, 0.28), Vector3(0.0, 1.57, 0.0), Color(0.84, 0.66, 0.52)],
	"hat": [Vector3(0.54, 0.08, 0.54), Vector3(0.0, 1.74, 0.0), Color(0.28, 0.2, 0.13)],
	"leg_left": [Vector3(0.17, 0.74, 0.2), Vector3(-0.12, 0.37, 0.0), Color(0.24, 0.2, 0.18)],
	"leg_right": [Vector3(0.17, 0.74, 0.2), Vector3(0.12, 0.37, 0.0), Color(0.24, 0.2, 0.18)],
}
const COATS := [Color(0.55, 0.24, 0.18), Color(0.22, 0.34, 0.5), Color(0.34, 0.42, 0.24), Color(0.62, 0.5, 0.3), Color(0.4, 0.28, 0.42), Color(0.5, 0.48, 0.45)]

var people: Population
var height_at: Callable
## sichtweite aus den einstellungen
var range_factor := 1.0
var near_count := 0
var mid_count := 0
## wie viele gerade sichtbar etwas tragen
var load_count := 0

var _meshes := {}
var _loads: MultiMesh
## geschobene handkarren: ladefläche und zwei räder
var _beds: MultiMesh
var _wheels: MultiMesh
var cart_count := 0
var _labels: Array[Label3D] = []
var _near: Array = []
var _mid: Array = []
var _since_sort := 1.0
var _walked := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for part: String in BODY:
		_meshes[part] = _batch(BODY[part][0])
	_loads = _batch(Vector3(0.24, 0.24, 1.5))
	_beds = _batch(Vector3(0.95, 0.14, 1.5))
	_wheels = _batch(Vector3(0.08, 0.62, 0.62))
	for i in LABELS:
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		# immer gleich gross, sonst füllt ein name von nahem den bildschirm
		label.fixed_size = true
		label.pixel_size = 0.0011
		label.font_size = 28
		label.outline_size = 10
		label.visible = false
		add_child(label)
		_labels.append(label)


## alle gleichen kästen in einem zeichenaufruf.
func _batch(size: Vector3) -> MultiMesh:
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	box.material = material
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = box
	# doppelt so viele wie figuren, weil ein karren zwei räder hat
	multimesh.instance_count = (NEAR_MAX + MID_MAX) * 2
	multimesh.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	# die figuren wandern, deshalb eine grosszügige hülle statt ständiger neuberechnung
	node.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 80, 400))
	add_child(node)
	return multimesh


func clear() -> void:
	_near = []
	_mid = []
	_since_sort = 1.0


## wo jemand gerade zu sehen ist: zwischen den rechenschritten geglättet.
func shown_position(r: RefCounted) -> Vector2:
	return r.previous.lerp(r.position, clampf(people.total_minutes - r.clock, 0.0, 1.0))


## wer als fuhrmann unterwegs ist, ist nicht im dorf.
static func hidden(r: RefCounted) -> bool:
	return r.away >= 0


## wer im haus schläft, ist nicht zu sehen.
func indoors(r: RefCounted) -> bool:
	return r.activity == "schlafen" and r.home >= 0 and r.position.distance_to(r.previous) < 0.05 and r.position.distance_to(people.door(r)) < 0.5


func _sort(eye: Vector2) -> void:
	var near := []
	var mid := []
	for r: RefCounted in people.residents.values():
		var gap: float = eye.distance_squared_to(r.position)
		if gap > pow(MID_RANGE * range_factor, 2.0) or hidden(r) or indoors(r):
			continue
		(near if gap <= NEAR_RANGE * NEAR_RANGE else mid).append([gap, r])
	var closest := func(a: Array, b: Array) -> bool: return a[0] < b[0]
	near.sort_custom(closest)
	mid.sort_custom(closest)
	_near = near.slice(0, NEAR_MAX).map(func(e: Array) -> RefCounted: return e[1])
	_mid = mid.slice(0, MID_MAX).map(func(e: Array) -> RefCounted: return e[1])


func _process(delta: float) -> void:
	if people == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := Vector2(to_local(camera.global_position).x, to_local(camera.global_position).z)
	_since_sort += delta
	_walked += delta * 7.0
	# wer nah oder fern ist, ändert sich langsam
	if _since_sort > 0.25 or people.count() != _near.size() + _mid.size() and people.count() <= NEAR_MAX:
		_since_sort = 0.0
		_sort(eye)
	var slot := 0
	load_count = 0
	cart_count = 0
	for r: RefCounted in _near:
		_draw(slot, r, true)
		slot += 1
	for r: RefCounted in _mid:
		_draw(slot, r, false)
		slot += 1
	near_count = _near.size()
	mid_count = _mid.size()
	for part: String in _meshes:
		_meshes[part].visible_instance_count = slot
	_loads.visible_instance_count = load_count
	_beds.visible_instance_count = cart_count
	_wheels.visible_instance_count = cart_count * 2
	_name_tags(eye)


func _draw(slot: int, r: RefCounted, animated: bool) -> void:
	var at := shown_position(r)
	var ground: float = height_at.call(at.x, at.y)
	var heading: Vector2 = r.position - r.previous
	var yaw: float = atan2(heading.x, heading.y) if heading.length_squared() > 0.001 else r.id * 2.4
	var turn := Basis(Vector3.UP, yaw)
	var origin := Vector3(at.x, ground, at.y)
	var moving := animated and heading.length_squared() > 0.01
	var coat: Color = COATS[r.id % COATS.size()]
	var pushing: bool = r.cart >= 0 and not r.haul.get("to_cart", false)
	if pushing:
		# der karren fährt vor der person her
		_beds.set_instance_transform(cart_count, Transform3D(turn, origin + turn * Vector3(0.0, 0.62, 1.25)))
		_beds.set_instance_color(cart_count, Color(0.45, 0.31, 0.18))
		for side in 2:
			_wheels.set_instance_transform(cart_count * 2 + side, Transform3D(turn, origin + turn * Vector3(-0.56 + 1.12 * side, 0.31, 1.3)))
			_wheels.set_instance_color(cart_count * 2 + side, Color(0.25, 0.17, 0.1))
		cart_count += 1
	if r.carrying != "":
		# auf der schulter oder auf dem karren
		var spot := Vector3(0.0, 0.83, 1.25) if pushing else Vector3(0.28, 1.52, 0.0)
		_loads.set_instance_transform(load_count, Transform3D(turn, origin + turn * spot))
		_loads.set_instance_color(load_count, Color(0.56, 0.55, 0.53) if r.carrying == "stein" else Color(0.5, 0.34, 0.2))
		load_count += 1
	for part: String in BODY:
		var offset: Vector3 = BODY[part][1]
		var basis := turn
		if moving and part.begins_with("leg"):
			var swing := sin(_walked + r.id) * (0.5 if part == "leg_left" else -0.5)
			basis = turn * Basis(Vector3.RIGHT, swing)
			# das bein pendelt um die hüfte
			offset = Vector3(offset.x, 0.74, 0.0) + Basis(Vector3.RIGHT, swing) * Vector3(0.0, -0.37, 0.0)
		_meshes[part].set_instance_transform(slot, Transform3D(basis, origin + turn * offset))
		_meshes[part].set_instance_color(slot, coat if part == "torso" else BODY[part][2])


func _name_tags(eye: Vector2) -> void:
	for i in LABELS:
		var shown := i < _near.size() and eye.distance_to(_near[i].position) < LABEL_RANGE
		_labels[i].visible = shown
		if not shown:
			continue
		var at := shown_position(_near[i])
		_labels[i].text = _near[i].first
		_labels[i].position = Vector3(at.x, height_at.call(at.x, at.y) + 2.05, at.y)


## wen trifft der blick? gibt {"id", "distance"} oder {} zurück.
func pick(eye: Vector3, forward: Vector3, reach: float) -> Dictionary:
	var best := {}
	for r: RefCounted in _near:
		if not people.residents.has(r.id):
			continue
		var at := shown_position(r)
		var ground: float = height_at.call(at.x, at.y)
		var along := (Vector3(at.x, ground + 1.0, at.y) - eye).dot(forward)
		if along < 0.0 or along > reach:
			continue
		var point := eye + forward * along
		if Vector2(point.x, point.z).distance_to(at) > 0.45 or point.y < ground or point.y > ground + 1.9:
			continue
		if best.is_empty() or along < best.distance:
			best = {"id": r.id, "distance": along}
	return best
