extends "res://sim/slots.gd"
## die plätze der figur: eine schnellleiste (die ersten 9) und der rucksack danach, zusammen 27.
## was in der leiste gewählt ist, hat die figur in der hand. werkzeuge liegen hier, waren auch (siehe inventory.gd).

const HOTBAR := 9
const BACKPACK := 18

var selected := 0


func _init() -> void:
	super(HOTBAR + BACKPACK)


## was gerade in der hand ist ("" = nichts).
func held() -> String:
	return slots[selected]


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
	var data := super()
	data["selected"] = selected
	return data


func from_dict(data: Dictionary) -> void:
	super(data)
	selected = 0
	var chosen: Variant = data.get("selected", 0)
	if typeof(chosen) in [TYPE_INT, TYPE_FLOAT] and int(chosen) >= 0 and int(chosen) < HOTBAR:
		selected = int(chosen)
