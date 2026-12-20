extends "res://sim/storage.gd"
## was die figur trägt: 30 kg am körper, dazu eine schwere last auf der schulter.
## die plätze sind zugleich die schnellleiste: die werkzeuge liegen immer darin, dazu die stapel der waren.

const Loadout = preload("res://sim/loadout.gd")

const BODY_KG := 30.0

## werkzeuge, die die figur immer besitzt
var tools: Array = []
var loadout: Loadout


func _init(catalog: RefCounted) -> void:
	super(catalog.goods, BODY_KG, Loadout.HOTBAR + Loadout.BACKPACK)
	tools = catalog.tools.duplicate()
	loadout = Loadout.new()
	layout = loadout


func reserved_slots() -> int:
	return tools.size()


func wanted_ids() -> Array:
	return tools + super()




## gewicht am körper, ohne die schulterlast.
func weight() -> float:
	var total := 0.0
	for good: String in counts:
		if not _goods[good].get("shoulder", false):
			total += counts[good] * float(_goods[good].kg)
	return total


func has_heavy_load() -> bool:
	for good: String in counts:
		if _goods[good].get("shoulder", false):
			return true
	return false


func add(good: String, amount: int) -> int:
	if not _goods.has(good):
		return 0
	var info: Dictionary = _goods[good]
	var room: int = info.max - count(good)
	if info.get("shoulder", false):
		if has_heavy_load():
			room = 0
	else:
		room = mini(room, floori((capacity_kg - weight()) / float(info.kg) + 0.0001))
	var taken := clampi(amount, 0, maxi(mini(room, _slot_room(good)), 0))
	if taken > 0:
		counts[good] = count(good) + taken
	return taken


## was auf diesem platz liegt und eine ware ist; ein werkzeug zählt nicht.
func amount_at(index: int) -> int:
	if index < 0 or index >= layout.slots.size() or layout.slots[index] in tools:
		return 0
	return super(index)
