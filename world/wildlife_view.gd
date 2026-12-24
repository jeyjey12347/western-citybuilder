extends Node3D
## zeichnet das wild (platzhalter-tiere aus kästen) und die erlegten tiere zum aufbrechen.

const Shapes = preload("res://world/shapes.gd")
const WorldState = preload("res://sim/world_state.gd")
const TestMap = preload("res://world/test_map.gd")

## länge, breite, höhe des rumpfs und das fell
const LOOKS := {
	"wapiti": {"size": Vector3(2.0, 0.75, 0.75), "legs": 0.85, "coat": Color(0.5, 0.36, 0.22), "head": Color(0.3, 0.2, 0.12)},
	"maultierhirsch": {"size": Vector3(1.3, 0.5, 0.5), "legs": 0.6, "coat": Color(0.55, 0.46, 0.36), "head": Color(0.4, 0.33, 0.26)},
	"gabelbock": {"size": Vector3(1.2, 0.45, 0.45), "legs": 0.5, "coat": Color(0.72, 0.52, 0.3), "head": Color(0.9, 0.86, 0.78)},
}
const PREDATOR_LOOKS := {
	"wolf": {"size": Vector3(1.1, 0.35, 0.35), "legs": 0.4, "coat": Color(0.45, 0.45, 0.45), "head": Color(0.3, 0.3, 0.3)},
	"puma": {"size": Vector3(1.2, 0.35, 0.35), "legs": 0.35, "coat": Color(0.72, 0.55, 0.36), "head": Color(0.62, 0.45, 0.3)},
	"baer": {"size": Vector3(1.8, 0.85, 0.85), "legs": 0.5, "coat": Color(0.33, 0.22, 0.13), "head": Color(0.25, 0.16, 0.1)},
}
## weiter weg als das braucht man die tiere nicht zu zeichnen
const SHOW_DISTANCE := 260.0

var animal_nodes := {}
var carcass_nodes := {}
## rudel -> liste von knoten
var predator_nodes := {}
var viewer: Callable = func() -> Vector3: return Vector3.ZERO

var _state: WorldState
var _map: TestMap
var _last := {}


func setup(state: WorldState, map: TestMap) -> void:
	_state = state
	_map = map
	state.changed.connect(_on_changed)
	rebuild()


func rebuild() -> void:
	for nodes: Dictionary in [animal_nodes, carcass_nodes]:
		for node: Node in nodes.values():
			node.free()
		nodes.clear()
	for list: Array in predator_nodes.values():
		for node: Node in list:
			node.free()
	predator_nodes.clear()
	_last.clear()
	for id: int in _state.carcasses:
		_refresh_carcass(id)


func _on_changed(kind: String, id: int) -> void:
	if kind == "carcass":
		_refresh_carcass(id)


func _process(_delta: float) -> void:
	var wildlife := _state.wildlife
	var eye: Vector3 = viewer.call()
	_show_predators(eye)
	for id: int in animal_nodes.keys():
		if not wildlife.animals.has(id):
			animal_nodes[id].free()
			animal_nodes.erase(id)
			_last.erase(id)
	for id: int in wildlife.animals:
		var at := wildlife.position_of(id)
		if not animal_nodes.has(id):
			animal_nodes[id] = _make_animal(wildlife.animals[id].species)
			add_child(animal_nodes[id])
			_last[id] = at
		var node: Node3D = animal_nodes[id]
		node.visible = Vector2(eye.x, eye.z).distance_to(at) < SHOW_DISTANCE
		node.position = Vector3(at.x, _map.terrain.height_at(at.x, at.y), at.y)
		var moved: Vector2 = at - _last[id]
		if moved.length() > 0.002:
			node.rotation.y = atan2(-moved.y, moved.x)
		_last[id] = at


## die raubtiere: je rudel so viele tiere, wie noch leben.
func _show_predators(eye: Vector3) -> void:
	var predators := _state.predators
	for id: int in predator_nodes.keys():
		if not predators.packs.has(id):
			for node: Node in predator_nodes[id]:
				node.free()
			predator_nodes.erase(id)
	for id: int in predators.packs:
		var pack: Dictionary = predators.packs[id]
		var list: Array = predator_nodes.get_or_add(id, [])
		while list.size() > int(pack.members):
			list.pop_back().free()
		while list.size() < int(pack.members):
			var made := _make_animal(pack.species)
			add_child(made)
			list.append(made)
		for index in list.size():
			var node: Node3D = list[index]
			var at := predators.member_at(pack, index)
			var moved := at - Vector2(node.position.x, node.position.z)
			node.visible = Vector2(eye.x, eye.z).distance_to(at) < SHOW_DISTANCE
			node.position = Vector3(at.x, _map.terrain.height_at(at.x, at.y), at.y)
			if moved.length() > 0.002:
				node.rotation.y = atan2(-moved.y, moved.x)


func _look(species: String) -> Dictionary:
	return LOOKS.get(species, PREDATOR_LOOKS.get(species, {}))


func _make_animal(species: String) -> Node3D:
	var look := _look(species)
	var size: Vector3 = look.size
	var node := Node3D.new()
	var legs: float = look.legs
	Shapes.box(node, size, Vector3(0.0, legs + size.y * 0.5, 0.0), look.coat)
	# hals und kopf nach vorn (die laufrichtung ist +x)
	Shapes.box(node, Vector3(0.35, 0.3, 0.3), Vector3(size.x * 0.5 + 0.15, legs + size.y * 0.9, 0.0), look.head, 35.0)
	Shapes.box(node, Vector3(0.12, 0.12, size.z * 0.8), Vector3(0.0, legs * 0.5, 0.0), look.head)
	Shapes.box(node, Vector3(size.x * 0.8, legs, 0.1), Vector3(0.0, legs * 0.5, 0.0), look.head)
	return node


func _refresh_carcass(id: int) -> void:
	if carcass_nodes.has(id):
		carcass_nodes[id].free()
		carcass_nodes.erase(id)
	if not _state.carcasses.has(id):
		return
	var carcass: Dictionary = _state.carcasses[id]
	var look := _look(carcass.species)
	var size: Vector3 = look.size
	var node := Node3D.new()
	node.position = Vector3(carcass.x, _map.terrain.height_at(carcass.x, carcass.z), carcass.z)
	node.rotation.y = float(id % 7)
	add_child(node)
	# das tier liegt auf der seite
	Shapes.box(node, Vector3(size.x, size.z, size.y), Vector3(0.0, size.z * 0.5, 0.0), look.coat)
	Shapes.box(node, Vector3(0.35, 0.3, 0.3), Vector3(size.x * 0.5 + 0.1, 0.2, 0.0), look.head)
	var body := Shapes.body(node, Shapes.ITEM, {"kind": "carcass", "id": id})
	Shapes.collider(body, Vector3(size.x + 0.4, size.z + 0.2, size.y + 0.2), Vector3(0.0, (size.z + 0.2) * 0.5, 0.0))
	carcass_nodes[id] = node
