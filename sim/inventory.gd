extends "res://sim/storage.gd"
## was die figur trägt: 30 kg am körper, dazu eine schwere last auf der schulter.

const BODY_KG := 30.0


func _init(catalog: RefCounted) -> void:
	super(catalog.goods, BODY_KG)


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
	var taken := clampi(amount, 0, maxi(room, 0))
	if taken > 0:
		counts[good] = count(good) + taken
	return taken
