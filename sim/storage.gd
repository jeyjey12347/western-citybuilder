extends RefCounted
## lager mit plätzen in kg (wagen, schuppen).

var capacity_kg: float
var counts := {}

var _goods: Dictionary


func _init(goods: Dictionary, capacity: float) -> void:
	_goods = goods
	capacity_kg = capacity


func weight() -> float:
	var total := 0.0
	for good: String in counts:
		total += counts[good] * float(_goods[good].kg)
	return total


func count(good: String) -> int:
	return counts.get(good, 0)


## gibt zurück, wie viel wirklich hineinging.
func add(good: String, amount: int) -> int:
	if not _goods.has(good):
		return 0
	var room := floori((capacity_kg - weight()) / float(_goods[good].kg) + 0.0001)
	var taken := clampi(amount, 0, maxi(room, 0))
	if taken > 0:
		counts[good] = count(good) + taken
	return taken


func remove(good: String, amount: int) -> int:
	var taken := clampi(amount, 0, count(good))
	if taken > 0:
		counts[good] -= taken
		if counts[good] == 0:
			counts.erase(good)
	return taken


func to_dict() -> Dictionary:
	return counts.duplicate()


func from_dict(data: Dictionary) -> void:
	counts = {}
	for good: String in data:
		if _goods.has(good) and int(data[good]) > 0:
			counts[good] = int(data[good])
