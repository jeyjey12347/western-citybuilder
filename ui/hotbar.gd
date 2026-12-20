extends HBoxContainer
## die schnellleiste unten: neun plätze, der gewählte ist hervorgehoben.

const SlotView = preload("res://ui/slot_view.gd")
const Loadout = preload("res://sim/loadout.gd")
const ItemIcon = preload("res://ui/item_icon.gd")

var _slots: Array[SlotView] = []
var _selected := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	for i in Loadout.HOTBAR:
		var slot := SlotView.new()
		slot.setup(i, false)
		slot.number = str(i + 1)
		_slots.append(slot)
		add_child(slot)


## zeigt die plätze. `condition` gibt für ein werkzeug seinen zustand 0–1 zurück (sonst -1).
func show_loadout(loadout: Loadout, tools: Array, condition: Callable, amount_at: Callable = Callable()) -> void:
	_selected = loadout.selected
	for i in Loadout.HOTBAR:
		var id: String = loadout.slots[i]
		var label := tr(ItemIcon.name_key(id, tools)) if id != "" else ""
		_slots[i].show_item(id, label, i == _selected, float(condition.call(id)) if id != "" else -1.0, int(amount_at.call(i)) if amount_at.is_valid() else 0)


func item_at(index: int) -> String:
	return _slots[index].item


func selected_index() -> int:
	return _selected


## name des gewählten gegenstands (leer, wenn die hand leer ist).
func selected_name() -> String:
	return _slots[_selected].display_name
