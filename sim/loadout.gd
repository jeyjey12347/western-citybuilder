extends RefCounted
## werkzeuge und waffen in plätzen: eine schnellleiste (die ersten 9) und der rucksack danach.
## was in der leiste gewählt ist, hat die figur in der hand. waren bleiben im gewichts-inventar.

const HOTBAR := 9
const BACKPACK := 18

var slots: Array = []
var selected := 0


func _init() -> void:
	_clear()


func _clear() -> void:
	slots = []
	slots.resize(HOTBAR + BACKPACK)
	slots.fill("")
	selected = 0


## was gerade in der hand ist ("" = nichts).
func held() -> String:
	return slots[selected]


func slot_of(id: String) -> int:
	return slots.find(id) if id != "" else -1


## legt neue gegenstände auf den ersten freien platz (zuerst die leiste) und räumt weg, was nicht mehr da ist.
func sync(owned: Array) -> void:
	for i in slots.size():
		if slots[i] != "" and not slots[i] in owned:
			slots[i] = ""
	var seen := {}
	for i in slots.size():
		if slots[i] == "":
			continue
		if seen.has(slots[i]):
			slots[i] = ""
		seen[slots[i]] = true
	for id: String in owned:
		if seen.has(id):
			continue
		var free := slots.find("")
		if free < 0:
			return
		slots[free] = id
		seen[id] = true


## tauscht zwei plätze (ein leerer platz nimmt den gegenstand einfach auf).
func move(from: int, to: int) -> void:
	if from == to or from < 0 or to < 0 or from >= slots.size() or to >= slots.size():
		return
	var item: String = slots[from]
	slots[from] = slots[to]
	slots[to] = item


func select(index: int) -> void:
	if index >= 0 and index < HOTBAR:
		selected = index


## ein platz weiter (+1) oder zurück (-1), am ende der leiste herum.
func scroll(step: int) -> void:
	selected = posmod(selected + step, HOTBAR)


## nimmt den gegenstand in die hand, wenn er in der leiste liegt.
func select_item(id: String) -> bool:
	var at := slot_of(id)
	if at < 0 or at >= HOTBAR:
		return false
	selected = at
	return true


func to_dict() -> Dictionary:
	return {"slots": slots.duplicate(), "selected": selected}


func from_dict(data: Dictionary) -> void:
	_clear()
	var saved: Variant = data.get("slots", [])
	if typeof(saved) == TYPE_ARRAY:
		for i in mini(saved.size(), slots.size()):
			if typeof(saved[i]) == TYPE_STRING:
				slots[i] = saved[i]
	var chosen: Variant = data.get("selected", 0)
	if typeof(chosen) in [TYPE_INT, TYPE_FLOAT] and int(chosen) >= 0 and int(chosen) < HOTBAR:
		selected = int(chosen)
