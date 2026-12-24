extends RefCounted
## lager mit plätzen in kg (wagen, schuppen, kisten). mit `slot_count` > 0 gibt es zusätzlich eine grenze an stapeln:
## jede ware belegt so viele plätze, wie ihre menge stapel zu je `stack` füllt.

const Slots = preload("res://sim/slots.gd")

var capacity_kg: float
var counts := {}
## waren, die seit dem letzten tageswechsel ganz weg waren: was danach kam, ist frisch
var emptied := {}
## zahl der plätze, 0 = keine platzgrenze (betriebe, baustellen)
var slot_count := 0
## anordnung der stapel; null ohne plätze
var layout: Slots

var _goods: Dictionary


func _init(goods: Dictionary, capacity: float, slots: int = 0) -> void:
	_goods = goods
	capacity_kg = capacity
	slot_count = slots
	if slots > 0:
		layout = Slots.new(slots)
		layout.growable = true


func weight() -> float:
	var total := 0.0
	for good: String in counts:
		total += counts[good] * float(_goods[good].kg)
	return total


func count(good: String) -> int:
	return counts.get(good, 0)


# --- plätze ---

func stack_size(good: String) -> int:
	return maxi(int(_goods[good].get("stack", _goods[good].get("max", 1))), 1)


func _stacks_of(good: String, amount: int) -> int:
	return ceili(amount / float(stack_size(good)))


## wie viele plätze die waren gerade belegen.
func stacks() -> int:
	var total := 0
	for good: String in counts:
		total += _stacks_of(good, counts[good])
	return total


## plätze, die für anderes reserviert sind (beim körper die werkzeuge).
func reserved_slots() -> int:
	return 0


func free_slots() -> int:
	return maxi(slot_count - reserved_slots() - stacks(), 0)


## so viele stück dieser ware passen noch in die plätze: der rest des letzten stapels plus die freien plätze.
func _slot_room(good: String) -> int:
	if slot_count <= 0:
		return 1 << 30
	var held := count(good)
	var size := stack_size(good)
	return (_stacks_of(good, held) * size - held) + free_slots() * size


## die liste für den abgleich der plätze: jeder stapel einmal.
func wanted_ids() -> Array:
	var ids := []
	for good: String in counts:
		for i in _stacks_of(good, counts[good]):
			ids.append(good)
	return ids


func sync_slots() -> void:
	if layout != null:
		layout.sync(wanted_ids())


## die menge, die auf diesem platz liegt (0 = leer oder kein stapel von waren).
func amount_at(index: int) -> int:
	if layout == null or index < 0 or index >= layout.slots.size():
		return 0
	var good: String = layout.slots[index]
	if good == "" or not counts.has(good):
		return 0
	var before := 0
	for i in index:
		if layout.slots[i] == good:
			before += 1
	return clampi(count(good) - before * stack_size(good), 0, stack_size(good))


## legt den stapel von `index` in einen anderen behälter, auf den platz `target_slot`, wenn der frei ist.
## gibt zurück, wie viel wirklich umgezogen ist (nichts, wenn es dort nicht hineinpasst oder gar keine ware ist).
func move_stack(index: int, other: RefCounted, target_slot: int) -> int:
	sync_slots()
	var good := slot_good(index)
	var amount := amount_at(index)
	if good == "" or amount == 0 or other == self:
		return 0
	other.sync_slots()
	var before: Array = other.layout.slots.duplicate() if other.layout != null else []
	var moved: int = other.add(good, amount)
	if moved == 0:
		return 0
	remove(good, moved)
	if other.layout != null:
		other.sync_slots()
		var slots: Array = other.layout.slots
		if target_slot >= 0 and target_slot < slots.size() and slots[target_slot] == "":
			for i in slots.size():
				if slots[i] == good and (i >= before.size() or before[i] == ""):
					other.layout.move(i, target_slot)
					break
	sync_slots()
	return moved


## was auf diesem platz als ware liegt ("" = leer oder ein werkzeug).
func slot_good(index: int) -> String:
	if layout == null or index < 0 or index >= layout.slots.size():
		return ""
	var id: String = layout.slots[index]
	return id if counts.has(id) else ""


## gibt zurück, wie viel wirklich hineinging.
func add(good: String, amount: int) -> int:
	if not _goods.has(good):
		return 0
	var room := floori((capacity_kg - weight()) / float(_goods[good].kg) + 0.0001)
	var taken := clampi(amount, 0, maxi(mini(room, _slot_room(good)), 0))
	if taken > 0:
		counts[good] = count(good) + taken
	return taken


func remove(good: String, amount: int) -> int:
	var taken := clampi(amount, 0, count(good))
	if taken > 0:
		counts[good] -= taken
		if counts[good] == 0:
			counts.erase(good)
			emptied[good] = true
	return taken


func to_dict() -> Dictionary:
	return counts.duplicate()


func from_dict(data: Dictionary) -> void:
	counts = {}
	for good: String in data:
		if _goods.has(good) and int(data[good]) > 0:
			counts[good] = int(data[good])
