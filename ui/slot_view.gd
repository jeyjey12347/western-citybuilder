extends Panel
## ein platz der leiste oder des rucksacks. in der leiste unten nur zur anzeige, im inventar mit ziehen und ablegen.

const ItemIcon = preload("res://ui/item_icon.gd")

const SIZE := 58.0

signal dropped(from: int, to: int)

var index := 0
var item := ""
var selected := false
## 0–1 zustand eines werkzeugs, unter 0 = kein balken
var wear := -1.0
## beschriftung oben links (die taste, mit der man den platz wählt)
var number := ""
var draggable := false
## für das ziehen: name des gegenstands
var display_name := ""


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(slot_index: int, can_drag: bool) -> void:
	index = slot_index
	draggable = can_drag
	mouse_filter = Control.MOUSE_FILTER_STOP if can_drag else Control.MOUSE_FILTER_IGNORE


func show_item(id: String, label: String, chosen: bool, condition: float) -> void:
	if id == item and chosen == selected and absf(condition - wear) < 0.005 and label == display_name:
		return
	item = id
	display_name = label
	selected = chosen
	wear = condition
	tooltip_text = label
	queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	draw_rect(box, Color(0.1, 0.08, 0.06, 0.78))
	draw_rect(box, Color(0.97, 0.82, 0.38) if selected else Color(0.45, 0.38, 0.28), false, 3.0 if selected else 1.5)
	ItemIcon.paint(self, Rect2(Vector2(7, 7), size - Vector2(14, 14)), item)
	if number != "":
		draw_string(ThemeDB.fallback_font, Vector2(5, 15), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.85))
	if item != "" and wear >= 0.0:
		draw_rect(Rect2(Vector2(6, size.y - 8), Vector2(size.x - 12, 4)), Color(0, 0, 0, 0.6))
		var color := Color(0.85, 0.3, 0.2) if wear < 0.25 else Color(0.5, 0.8, 0.35)
		draw_rect(Rect2(Vector2(6, size.y - 8), Vector2((size.x - 12) * clampf(wear, 0.0, 1.0), 4)), color)


func _get_drag_data(_at: Vector2) -> Variant:
	if not draggable or item == "":
		return null
	var preview := Control.new()
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(SIZE, SIZE)
	icon.size = icon.custom_minimum_size
	icon.position = -icon.size / 2.0
	icon.draw.connect(func() -> void: ItemIcon.paint(icon, Rect2(Vector2(7, 7), icon.size - Vector2(14, 14)), item))
	preview.add_child(icon)
	set_drag_preview(preview)
	return {"slot": index}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return draggable and typeof(data) == TYPE_DICTIONARY and data.has("slot")


func _drop_data(_at: Vector2, data: Variant) -> void:
	dropped.emit(int(data.slot), index)
