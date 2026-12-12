extends Node3D
## zeichnet den spielstand: liegende waren, baustellen, gebäude. hört auf state.changed.

const Shapes = preload("res://world/shapes.gd")
const WorldState = preload("res://sim/world_state.gd")
const TestMap = preload("res://world/test_map.gd")
const Placement = preload("res://sim/placement.gd")
const Site = preload("res://sim/site.gd")

const COLORS := {
	"holz": Color(0.5, 0.34, 0.19),
	"dach": Color(0.33, 0.22, 0.14),
	"stoff": Color(0.82, 0.77, 0.62),
	"stein": Color(0.55, 0.54, 0.52),
}
const GOOD_COLORS := {
	"stamm": Color(0.45, 0.3, 0.17), "brett": Color(0.72, 0.55, 0.32), "stein": Color(0.55, 0.54, 0.52),
	"plane": Color(0.82, 0.77, 0.62), "nagelpaket": Color(0.3, 0.3, 0.34), "verpflegung": Color(0.6, 0.45, 0.2),
	"saatgut": Color(0.55, 0.5, 0.25),
}
const GHOST_COLOR := Color(1.0, 0.82, 0.35, 0.28)

var item_nodes := {}
var site_nodes := {}

var _state: WorldState
var _map: TestMap


func setup(state: WorldState, map: TestMap) -> void:
	_state = state
	_map = map
	state.changed.connect(_on_changed)
	rebuild()


## alles neu zeichnen (nach dem laden).
func rebuild() -> void:
	for nodes: Dictionary in [item_nodes, site_nodes]:
		for node: Node in nodes.values():
			node.free()
		nodes.clear()
	for i in _state.trees.size():
		_map.set_tree_visible(i, not _state.is_felled(i))
	for i in _state.rocks.size():
		_map.set_rock_visible(i, _state.stones_left(i) > 0)
	for id: int in _state.items:
		_refresh_item(id)
	for id: int in _state.sites:
		_refresh_site(id)


func part_count(site_id: int) -> int:
	return site_nodes[site_id].get_meta("part_count") if site_nodes.has(site_id) else 0


func _on_changed(kind: String, id: int) -> void:
	match kind:
		"tree":
			_map.set_tree_visible(id, not _state.is_felled(id))
		"rock":
			_map.set_rock_visible(id, _state.stones_left(id) > 0)
		"item":
			_refresh_item(id)
		"site", "cart":
			_refresh_site(id)
		"station":
			_refresh_stock(id)


func _ground(x: float, z: float) -> float:
	return _map.terrain.height_at(x, z)


func _refresh_item(id: int) -> void:
	if item_nodes.has(id):
		item_nodes[id].free()
		item_nodes.erase(id)
	if not _state.items.has(id):
		return
	var item: Dictionary = _state.items[id]
	var node := Node3D.new()
	node.position = Vector3(item.x, _ground(item.x, item.z), item.z)
	add_child(node)
	var size := _draw_goods(node, item.good, item.count)
	var body := Shapes.body(node, Shapes.ITEM, {"kind": "item", "id": id})
	Shapes.collider(body, size, Vector3(0.0, size.y / 2.0, 0.0))
	item_nodes[id] = node


## zeichnet einen stapel und gibt seine aussenmasse zurück.
func _draw_goods(parent: Node3D, good: String, amount: int) -> Vector3:
	var color: Color = GOOD_COLORS.get(good, Color.GRAY)
	var shown := mini(amount, 12)
	match good:
		"stamm":
			for i in shown:
				Shapes.log_shape(parent, Vector3(0.34, 0.34, 2.4), Vector3((i % 4 - mini(shown - 1, 3) / 2.0) * 0.36, 0.17 + (i / 4) * 0.33, 0.0), color)
			return Vector3(0.36 * mini(shown, 4) + 0.1, 0.34 * (1 + (shown - 1) / 4) + 0.1, 2.4)
		"brett":
			for i in shown:
				Shapes.box(parent, Vector3(0.3, 0.06, 1.8), Vector3((i % 3 - 1) * 0.32, 0.04 + (i / 3) * 0.07, 0.0), color)
			return Vector3(1.0, 0.25 + 0.07 * (shown / 3), 1.8)
		"stein":
			for i in shown:
				Shapes.box(parent, Vector3(0.34, 0.26, 0.3), Vector3((i % 4) * 0.36 - 0.5, 0.13 + (i / 4) * 0.27, 0.0), color)
			return Vector3(1.4, 0.3 + 0.27 * (shown / 4), 0.5)
		_:
			Shapes.box(parent, Vector3(0.5, 0.35, 0.4), Vector3(0.0, 0.18, 0.0), color)
			return Vector3(0.6, 0.45, 0.5)


func _refresh_site(id: int) -> void:
	if site_nodes.has(id):
		site_nodes[id].free()
		site_nodes.erase(id)
	if not _state.sites.has(id):
		return
	var site: Site = _state.sites[id]
	var building: Dictionary = _state.catalog.buildings[site.building]
	var node := Node3D.new()
	node.position = Vector3(site.position.x, base_height(site.building, site.position, site.yaw), site.position.y)
	node.rotation.y = site.yaw
	add_child(node)
	site_nodes[id] = node
	node.set_meta("part_count", site.placed.size())

	# ein karren, den gerade jemand schiebt, steht nicht an seinem platz
	if site.in_use:
		return
	var done := site.complete()
	for i: int in site.placed:
		var target := {"kind": "part", "site": id, "part": i}
		if done:
			target = {"kind": "building", "site": id}
		var body := Shapes.body(node, Shapes.WORLD, target)
		for entry: Dictionary in site.parts[i].boxes:
			draw_box(node, entry, COLORS.get(entry.color, Color.GRAY))
			Shapes.collider(body, _vector(entry.size), _vector(entry.at), entry.tilt)
	if done:
		if building.get("fire", false):
			_add_fire(node)
		_refresh_stock(id)
		return

	for i: int in site.available():
		var ghost := Shapes.body(node, Shapes.GHOST, {"kind": "ghost", "site": id, "part": i})
		for entry: Dictionary in site.parts[i].boxes:
			draw_box(node, entry, GHOST_COLOR)
			Shapes.collider(ghost, _vector(entry.size) + Vector3(0.12, 0.12, 0.12), _vector(entry.at), entry.tilt)
	_add_stakes(node, building.size)
	_add_pile(node, id, site, building.size)


## was bei einem betrieb liegt: rohstoff rechts, fertiges links.
func _refresh_stock(id: int) -> void:
	if not site_nodes.has(id) or not _state.sites.has(id):
		return
	var site: Site = _state.sites[id]
	var node: Node3D = site_nodes[id]
	var old := node.get_node_or_null("stock")
	if old != null:
		old.free()
	if site.input == null:
		return
	var stock := Node3D.new()
	stock.name = "stock"
	node.add_child(stock)
	var size: Array = _state.catalog.buildings[site.building].size
	for side: Array in [[1.0, site.input], [-1.0, site.output]]:
		var z := 1.4
		for good: String in side[1].counts:
			var holder := Node3D.new()
			holder.position = Vector3(side[0] * (size[0] / 2.0 + 0.8), 0.0, z)
			stock.add_child(holder)
			var extent := _draw_goods(holder, good, side[1].counts[good])
			var body := Shapes.body(holder, Shapes.ITEM, {"kind": "building", "site": id})
			Shapes.collider(body, extent, Vector3(0.0, extent.y / 2.0, 0.0))
			z -= extent.z + 0.3


## grundhöhe eines gebäudes: mittel der ecken und der mitte.
func base_height(building_id: String, at: Vector2, yaw: float) -> float:
	var size: Array = _state.catalog.buildings[building_id].size
	var total := _ground(at.x, at.y)
	for corner in Placement.corners(Vector2(size[0], size[1]), at, yaw):
		total += _ground(corner.x, corner.y)
	return total / 5.0


func draw_box(parent: Node3D, entry: Dictionary, color: Color) -> void:
	if entry.shape == "log":
		Shapes.log_shape(parent, _vector(entry.size), _vector(entry.at), color)
	else:
		Shapes.box(parent, _vector(entry.size), _vector(entry.at), color, entry.tilt)


func _vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


func _add_stakes(node: Node3D, size: Array) -> void:
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			Shapes.box(node, Vector3(0.08, 0.6, 0.08), Vector3(x * size[0], 0.3, z * size[1]), Color(0.85, 0.2, 0.15))


func _add_pile(node: Node3D, id: int, site: Site, size: Array) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(size[0] / 2.0 + 0.9, 0.0, 0.0)
	node.add_child(holder)
	# der lagerplatz bleibt auch leer sichtbar, damit man weiss, wohin das material kommt
	Shapes.box(holder, Vector3(1.5, 0.04, 2.6), Vector3(0.0, 0.02, 0.0), Color(0.4, 0.32, 0.22))
	var height := 0.1
	for good: String in site.pile:
		var layer := Node3D.new()
		layer.position.y = height - 0.1
		holder.add_child(layer)
		height += _draw_goods(layer, good, site.pile[good]).y
	var body := Shapes.body(holder, Shapes.ITEM, {"kind": "pile", "site": id})
	Shapes.collider(body, Vector3(1.5, height, 2.6), Vector3(0.0, height / 2.0, 0.0))


func _add_fire(node: Node3D) -> void:
	Shapes.cylinder(node, 0.18, 0.45, Vector3(0.0, 0.45, 0.0), Color(1.0, 0.55, 0.1))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.65, 0.3)
	light.omni_range = 14.0
	light.light_energy = 2.0
	light.position.y = 1.0
	node.add_child(light)
