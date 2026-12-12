extends CanvasLayer
## fenster im spiel: inventar, baumenü, lager. das spiel steht, solange eines offen ist.

signal build_chosen(building_id: String)
signal closed
signal drive_requested
signal drop_requested(good: String, limit: int)
signal eat_requested(good: String)

const WorldState = preload("res://sim/world_state.gd")
const Storage = preload("res://sim/storage.gd")
const Talk = preload("res://sim/talk.gd")

const ORDERS := ["faellen", "holen", "bauen"]

var is_open := false

var _state: WorldState
## bewohner (von main gesetzt)
var people: RefCounted
## fn() -> außentemperatur
var temperature: Callable
var _person := 0
var _answer := ""
var _root := Control.new()
var _title := Label.new()
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _buttons := {}
var _kind := ""
var _storage: Storage
var _storage_title := ""
var _drivable := false


func _init() -> void:
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(state: WorldState) -> void:
	_state = state
	var theme := Theme.new()
	theme.default_font_size = 24
	_root.theme = theme
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.04, 0.03, 0.82)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 40)
	box.add_child(_title)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	_scroll.add_child(_list)
	var back := Button.new()
	back.text = "MENU_BACK"
	back.custom_minimum_size = Vector2(320, 48)
	back.pressed.connect(close)
	box.add_child(back)


func open_inventory() -> void:
	_open("inventory")


func open_build() -> void:
	_open("build")


func open_storage(storage: Storage, title_key: String, drivable: bool = false) -> void:
	_storage = storage
	_storage_title = title_key
	_drivable = drivable
	_open("storage")


func open_talk(id: int) -> void:
	_person = id
	var r: RefCounted = people.residents[id]
	r.last_talk = int(people.total_minutes / 1440.0)
	_answer = Talk.greeting(people, r)
	_open("talk")


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


## drückt den knopf mit diesem namen (auch für tests).
func press(key: String) -> void:
	if _buttons.has(key):
		_buttons[key].pressed.emit()


func _open(kind: String) -> void:
	_kind = kind
	is_open = true
	_root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


func _input(event: InputEvent) -> void:
	if not is_open or event.is_echo():
		return
	var same_key := (_kind == "inventory" and event.is_action_pressed("inventory")) or (_kind == "build" and event.is_action_pressed("build"))
	if same_key or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	for child in _list.get_children():
		child.free()
	_buttons.clear()
	_scroll.custom_minimum_size = Vector2(900, clampf(get_viewport().get_visible_rect().size.y - 240.0, 200.0, 640.0))
	match _kind:
		"inventory":
			_fill_inventory()
		"build":
			_fill_build()
		"storage":
			_fill_storage()
		"talk":
			_fill_talk()


func _line(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_list.add_child(row)
	return row


func _button(parent: Node, key: String, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(220, 42)
	button.pressed.connect(action)
	parent.add_child(button)
	_buttons[key] = button


func _good_line(good: String, amount: int) -> HBoxContainer:
	return _line("%d × %s" % [amount, tr("GOOD_" + good)])


func _fill_inventory() -> void:
	_title.text = tr("PANEL_INVENTORY")
	var inventory := _state.inventory
	_line(tr("PANEL_WEIGHT").format({"kg": "%.1f" % inventory.weight(), "max": "%d" % inventory.capacity_kg, "money": _state.money}))
	for good: String in inventory.counts:
		var row := _good_line(good, inventory.count(good))
		if _state.catalog.goods[good].has("food"):
			_button(row, "eat:" + good, "PANEL_EAT", func() -> void:
				eat_requested.emit(good)
				_refresh.call_deferred())
		if inventory.count(good) > 1:
			_drop_button(row, "drop:" + good, "PANEL_DROP_ONE", good, 1)
			_drop_button(row, "dropall:" + good, "PANEL_DROP_ALL", good, -1)
		else:
			_drop_button(row, "drop:" + good, "PANEL_DROP", good, -1)
	if inventory.counts.is_empty():
		_line(tr("PANEL_EMPTY"))
	_line(tr("PANEL_NEEDS"))
	for key: String in _state.needs.values:
		_line("    %s  %d" % [tr("NEED_" + key), ceili(_state.needs.values[key])])
	_line(tr("PANEL_TOOLS"))
	for tool: String in _state.tools:
		_line("    %s  %d %%" % [tr("TOOL_" + tool), ceili(_state.tools[tool])])


func _drop_button(row: Node, key: String, text: String, good: String, limit: int) -> void:
	_button(row, key, text, func() -> void:
		drop_requested.emit(good, limit)
		_refresh.call_deferred())
	_buttons[key].custom_minimum_size.x = 160


func _fill_build() -> void:
	_title.text = tr("PANEL_BUILD")
	for id: String in _state.catalog.buildings:
		var materials: Array[String] = []
		var needed: Dictionary = _state.catalog.materials(id)
		for good: String in needed:
			materials.append("%d × %s" % [needed[good], tr("GOOD_" + good)])
		var row := _line("%s  (%s)" % [tr("BUILDING_" + id), ", ".join(materials)])
		_button(row, "build:" + id, "PANEL_CHOOSE", func() -> void:
			close()
			build_chosen.emit(id))


func _fill_talk() -> void:
	var r: RefCounted = people.residents.get(_person)
	if r == null:
		close()
		return
	_title.text = r.full_name()
	var traits: Array[String] = []
	for id: String in r.traits:
		traits.append(people.trait_data(id).name)
	_text(tr("TALK_ABOUT").format({"age": r.age, "traits": ", ".join(traits)}))
	_text(r.story)
	_text(tr("TALK_STATE").format({"happy": roundi(people.satisfaction(r)), "opinion": "%+d" % r.opinion if r.opinion != 0 else "0"}))
	_text("„%s“" % _answer)
	var questions := _row_of_buttons()
	_button(questions, "ask:mood", "TALK_HOW", func() -> void: _say(Talk.mood(people, r, temperature.call())))
	_button(questions, "ask:town", "TALK_TOWN", func() -> void: _say(Talk.town(people)))
	if r.order != "":
		_text(tr("TALK_BUSY").format({"order": tr("ORDER_" + r.order)}))
	else:
		_text(tr("TALK_HIRE").format({"wage": people.WAGE}))
		var orders := _row_of_buttons()
		for order: String in ORDERS:
			_button(orders, "hire:" + order, "ORDER_" + order, func() -> void:
				var problem: String = people.hire(r.id, order)
				_say(tr(problem) if problem != "" else tr("TALK_HIRED")))
	if not r.request.is_empty():
		_text(tr("TALK_REQUEST").format({"amount": r.request.amount, "good": tr("GOOD_" + r.request.good)}))
		var reply := _row_of_buttons()
		_button(reply, "request:yes", "TALK_GIVE", func() -> void:
			var problem: String = people.fulfil(r.id)
			_say(tr(problem) if problem != "" else tr("TALK_THANKS")))
		_button(reply, "request:no", "TALK_REFUSE", func() -> void:
			people.decline(r.id)
			_say(tr("TALK_PITY")))


func _say(text: String) -> void:
	_answer = text
	_refresh.call_deferred()


func _text(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 860
	_list.add_child(label)


func _row_of_buttons() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_list.add_child(row)
	return row


func _fill_storage() -> void:
	_title.text = tr(_storage_title)
	_line(tr("PANEL_LOAD").format({"kg": "%.0f" % _storage.weight(), "max": "%.0f" % _storage.capacity_kg}))
	for good: String in _storage.counts.keys():
		var row := _good_line(good, _storage.count(good))
		_button(row, "take:" + good, "PANEL_TAKE", func() -> void:
			if _state.withdraw(_storage, good, _storage.count(good)) == 0:
				_line(tr("MSG_HANDS_FULL"))
			else:
				_refresh.call_deferred())
	if not _state.inventory.counts.is_empty():
		_line(tr("PANEL_CARRIED"))
	for good: String in _state.inventory.counts.keys():
		var row := _good_line(good, _state.inventory.count(good))
		_button(row, "put:" + good, "PANEL_STORE", func() -> void:
			_state.store(_storage, good, _state.inventory.count(good))
			_refresh.call_deferred())
	if _drivable:
		var row := _line("")
		_button(row, "drive", "PANEL_DRIVE", func() -> void:
			close()
			drive_requested.emit())
