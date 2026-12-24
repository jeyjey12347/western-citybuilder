extends Node3D
## zeichnet das vieh auf den koppeln: platzhalter-tiere aus kästen, die langsam über die weide gehen.

const Shapes = preload("res://world/shapes.gd")
const WorldState = preload("res://sim/world_state.gd")
const TestMap = preload("res://world/test_map.gd")
const Placement = preload("res://sim/placement.gd")

## länge, breite, höhe des rumpfs, die beinlänge und die farben
const LOOKS := {
	"rind": {"size": Vector3(1.9, 0.7, 0.7), "legs": 0.6, "coat": Color(0.45, 0.28, 0.17), "head": Color(0.3, 0.19, 0.12), "speed": 0.7},
	"schaf": {"size": Vector3(0.95, 0.5, 0.5), "legs": 0.35, "coat": Color(0.9, 0.88, 0.8), "head": Color(0.25, 0.22, 0.2), "speed": 0.8},
}
const DOG := {"size": Vector3(0.7, 0.25, 0.25), "legs": 0.3, "coat": Color(0.12, 0.11, 0.1), "head": Color(0.85, 0.83, 0.78), "speed": 2.2}
## mehr tiere als das werden nicht einzeln gezeichnet
const MAX_SHOWN := 24
const SHOW_DISTANCE := 220.0
## wie weit vom rand des zauns die tiere bleiben
const MARGIN := 3.0

var viewer: Callable = func() -> Vector3: return Vector3.ZERO
var hour: Callable = func() -> float: return 12.0

var _state: WorldState
var _map: TestMap
## koppel -> art -> liste von {"node", "at", "target", "wait"}
var _herds := {}
## koppel -> ist die herde gerade im pferch?
var _penned := {}
var _rng := RandomNumberGenerator.new()


func setup(state: WorldState, map: TestMap) -> void:
	_state = state
	_map = map
	_rng.seed = 1865
	rebuild()


func rebuild() -> void:
	for child in get_children():
		child.free()
	_herds.clear()


## wie viele tiere dieser art gerade gezeichnet sind.
func shown(site_id: int, species: String) -> int:
	return _herds.get(site_id, {}).get(species, []).size()


func _process(delta: float) -> void:
	var eye: Vector3 = viewer.call()
	for site: RefCounted in _state.livestock.herd_sites(_state):
		if not site.complete():
			continue
		var near := Vector2(eye.x, eye.z).distance_to(site.position) < SHOW_DISTANCE
		_sync(site, near)
		if near:
			_walk(site, delta)


func _sync(site: RefCounted, visible_now: bool) -> void:
	var herds: Dictionary = _herds.get_or_add(site.id, {})
	var half := _half(site)
	for species: String in _state.livestock.ids() + ["hund"]:
		var list: Array = herds.get_or_add(species, [])
		var wanted := mini(_state.livestock.count(site.herd, species), MAX_SHOWN) if species != "hund" else int(site.herd.get("dog", false))
		while list.size() > wanted:
			list.pop_back().node.free()
		while list.size() < wanted:
			var at := _random_spot(half)
			var node := _make_animal(species)
			add_child(node)
			list.append({"node": node, "at": at, "target": at, "wait": _rng.randf_range(0.0, 5.0)})
		for animal: Dictionary in list:
			animal.node.visible = visible_now


func _half(site: RefCounted) -> Vector2:
	var size: Array = _state.catalog.buildings[site.building].size
	return Vector2(float(size[0]), float(size[1])) / 2.0 - Vector2(MARGIN, MARGIN)


func _random_spot(half: Vector2) -> Vector2:
	return Vector2(_rng.randf_range(-half.x, half.x), _rng.randf_range(-half.y, half.y))


func _is_night() -> bool:
	var now: float = hour.call()
	return now >= 20.0 or now < 6.0


## nachts schläft die herde im pferch, wenn einer da ist; der hund bleibt draußen.
func _goal(site: RefCounted, pen: RefCounted, half: Vector2) -> Vector2:
	if pen == null:
		return _random_spot(half)
	var size: Array = _state.catalog.buildings[pen.building].size
	var inside := _random_spot(Vector2(float(size[0]), float(size[1])) / 2.0 - Vector2(1.5, 1.5))
	return Placement.to_local(Placement.to_world(inside, pen.position, pen.yaw), site.position, site.yaw)


func _walk(site: RefCounted, delta: float) -> void:
	var half := _half(site)
	var pen: RefCounted = _state.predators.pen_of(_state, site) if _is_night() else null
	var moved_in: bool = _penned.get(site.id, false) != (pen != null)
	_penned[site.id] = pen != null
	for species: String in _herds.get(site.id, {}):
		var speed: float = _look(species).speed
		for animal: Dictionary in _herds[site.id][species]:
			if moved_in and species != "hund":
				animal.target = _goal(site, pen, half)
				animal.wait = 0.0
			if animal.wait > 0.0:
				animal.wait -= delta
			else:
				var to: Vector2 = animal.target - animal.at
				if to.length() < 0.2:
					animal.wait = _rng.randf_range(3.0, 10.0)
					animal.target = _goal(site, pen if species != "hund" else null, half)
				else:
					animal.at += to.normalized() * minf(speed * delta, to.length())
					animal.node.rotation.y = atan2(-to.y, to.x) - site.yaw
			var world: Vector2 = Placement.to_world(animal.at, site.position, site.yaw)
			animal.node.position = Vector3(world.x, _map.terrain.height_at(world.x, world.y), world.y)


func _look(species: String) -> Dictionary:
	return DOG if species == "hund" else LOOKS[species]


func _make_animal(species: String) -> Node3D:
	var look := _look(species)
	var size: Vector3 = look.size
	var legs: float = look.legs
	var node := Node3D.new()
	Shapes.box(node, size, Vector3(0.0, legs + size.y * 0.5, 0.0), look.coat)
	Shapes.box(node, Vector3(0.35, 0.3, 0.3), Vector3(size.x * 0.5 + 0.15, legs + size.y * 0.8, 0.0), look.head, 25.0)
	Shapes.box(node, Vector3(0.12, 0.12, size.z * 0.8), Vector3(0.0, legs * 0.5, 0.0), look.head)
	Shapes.box(node, Vector3(size.x * 0.8, legs, 0.1), Vector3(0.0, legs * 0.5, 0.0), look.head)
	return node
