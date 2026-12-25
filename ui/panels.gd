extends CanvasLayer
## fenster im spiel: inventar, baumenü, lager. das spiel steht, solange eines offen ist.

signal build_chosen(building_id: String)
signal closed
signal drive_requested
signal trade_requested(sell: Dictionary, buy: Dictionary, from_merchant: bool)
signal drop_requested(good: String, limit: int)
signal eat_requested(good: String)
signal travel_requested(id: String)

const Upkeep = preload("res://sim/upkeep.gd")
const Disease = preload("res://sim/disease.gd")
const WorldState = preload("res://sim/world_state.gd")
const Storage = preload("res://sim/storage.gd")
const Talk = preload("res://sim/talk.gd")
const Economy = preload("res://sim/economy.gd")
const Hardship = preload("res://sim/hardship.gd")
const Farming = preload("res://sim/farming.gd")
const Business = preload("res://sim/business.gd")
const Town = preload("res://sim/town.gd")
const Bank = preload("res://sim/bank.gd")
const Saloon = preload("res://sim/saloon.gd")
const Placer = preload("res://sim/placer.gd")
const Loadout = preload("res://sim/loadout.gd")
const SlotView = preload("res://ui/slot_view.gd")
const MapView = preload("res://ui/map_view.gd")
const Journey = preload("res://sim/journey.gd")
const ItemIcon = preload("res://ui/item_icon.gd")

## um so viel ändert ein druck die menge beim handeln, sonst um 1
## plätze des lagers: kleiner und in mehr spalten als die des körpers
const OTHER_SLOT := 46.0
const OTHER_COLUMNS := 14

const TRADE_STEPS := {"brett": 10, "stein": 5, "nagelpaket": 10, "verpflegung": 10, "brot": 8, "kohle": 2}
## schrittweite der vorratsziele; nur diese waren lassen sich herstellen
const WORN_ROWS := 6
const TARGET_STEPS := {"stamm": 2, "brett": 6, "stein": 4, "nagelpaket": 10, "mehl": 2, "brot": 8, "werkzeug": 1, "moebel": 1}

var is_open := false

var _state: WorldState
## bewohner (von main gesetzt)
var people: RefCounted
## fn() -> außentemperatur
var temperature: Callable
## fn() -> {"at", "yaw"} der figur, fn() -> spielminuten je minute (1 bei 24 minuten je tag), fn() -> uhrzeit
var traveller: Callable
var pace: Callable
var now: Callable
## die offene karte (behält ausschnitt und auswahl, solange sie offen ist)
var map_view: MapView
var _person := 0
var _answer := ""
## handel: was ausgewählt ist
var _sell := {}
var _buy := {}
var _merchant := false
var _root := Control.new()
var _title := Label.new()
var _slot_views: Array[SlotView] = []
## kurze meldung im lagerfenster (etwa "kein platz")
var _note := ""
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _buttons := {}
var _kind := ""
var _storage: Storage
var _storage_title := ""
var _drivable := false
## gebäude, dessen fenster offen ist
var _site := -1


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
	_answer = ""
	_open("inventory")


func open_build() -> void:
	_open("build")


func open_storage(storage: Storage, title_key: String, drivable: bool = false, site_id: int = -1) -> void:
	_site = site_id
	_storage = storage
	_storage_title = title_key
	_drivable = drivable
	_open("storage")


func open_station(site_id: int) -> void:
	_site = site_id
	_open("station")


func open_field(site_id: int) -> void:
	_site = site_id
	_open("field")


## grundstück oder betrieb eines bewohners.
func open_business(site_id: int) -> void:
	_site = site_id
	_open("business")


func open_bank(site_id: int) -> void:
	_site = site_id
	_answer = ""
	_open("bank")


func open_trade(from_merchant: bool) -> void:
	_merchant = from_merchant
	_sell = {}
	_buy = {}
	_answer = ""
	_open("trade")


func open_overview() -> void:
	_open("goods")


func open_map() -> void:
	if map_view != null:
		map_view.free()
	map_view = MapView.new()
	map_view.setup(_state, traveller)
	map_view.chosen.connect(func(_id: String) -> void: _refresh.call_deferred())
	map_view.look_at_world(traveller.call().at, MapView.START_ZOOM)
	_open("map")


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
	_note = ""
	is_open = true
	_root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


func _input(event: InputEvent) -> void:
	if not is_open or event.is_echo():
		return
	var same_key := (_kind == "inventory" and event.is_action_pressed("inventory")) or (_kind == "build" and event.is_action_pressed("build")) or (_kind == "map" and event.is_action_pressed("map"))
	if same_key or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	if map_view != null and map_view.get_parent() != null:
		map_view.get_parent().remove_child(map_view)
	if map_view != null and _kind != "map":
		map_view.free()
		map_view = null
	for child in _list.get_children():
		child.free()
	_slot_views.clear()
	_buttons.clear()
	_scroll.custom_minimum_size = Vector2(900, clampf(get_viewport().get_visible_rect().size.y - 240.0, 200.0, 700.0))
	match _kind:
		"inventory":
			_fill_inventory()
		"build":
			_fill_build()
		"storage":
			_fill_storage()
		"talk":
			_fill_talk()
		"station":
			_fill_station()
		"goods":
			_fill_goods()
		"field":
			_fill_field()
		"trade":
			_fill_trade()
		"business":
			_fill_business()
		"town":
			_fill_town()
		"bank":
			_fill_bank()
		"map":
			_fill_map()


## links das blatt, rechts die ziele.
func _fill_map() -> void:
	_title.text = tr("PANEL_MAP")
	var room := get_viewport().get_visible_rect().size
	var side := clampf(minf(room.y - 210.0, room.x - 460.0), 300.0, 1000.0)
	_scroll.custom_minimum_size = Vector2(side + 400.0, side)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_list.add_child(row)
	map_view.custom_minimum_size = Vector2(side, side)
	row.add_child(map_view)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 370.0
	column.add_theme_constant_override("separation", 10)
	row.add_child(column)
	var me: Dictionary = traveller.call()
	var names := {"horse": tr("MAP_horse")}
	_map_text(column, tr("MAP_SHARE").format({"percent": roundi(_state.survey.share() * 100.0)}))
	for goal: Dictionary in Journey.goals(_state):
		names[goal.id] = goal_name(goal)
		_button(column, "goal:" + goal.id, names[goal.id], map_view.choose.bind(goal.id))
		_buttons["goal:" + goal.id].disabled = goal.id == map_view.selected
	map_view.set_names(names)
	map_view.refresh()
	var picked := Journey.goal(_state, map_view.selected)
	if picked.is_empty():
		_map_text(column, tr("MAP_HINT"))
		return
	var far: float = me.at.distance_to(picked.at)
	var mounted := Journey.with_horse(_state, me.at)
	var hours := Journey.estimate(_state, me.at.distance_to(picked.stand), mounted, now.call(), pace.call()) / 60.0
	_map_text(column, tr("MAP_WAY").format({"far": ("%.1f" % (far / 1000.0)).replace(".", ","), "how": tr("MAP_RIDE" if mounted else "MAP_WALK"), "time": _duration(hours)}))
	var trouble := Journey.problem(_state, me.at, picked.stand)
	if trouble != "":
		_map_text(column, tr(trouble))
		return
	if hours > 10.0:
		_map_text(column, tr("MAP_FOOD").format({"count": _meals()}))
	_button(column, "travel", "MAP_TRAVEL", func() -> void:
		var id: String = map_view.selected
		close()
		travel_requested.emit(id))


func _map_text(parent: Node, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 360.0
	parent.add_child(label)


func goal_name(goal: Dictionary) -> String:
	return tr("MAP_own").format({"building": tr("BUILDING_" + goal.building)}) if goal.building != "" else tr("MAP_" + goal.id)


## mahlzeiten in den händen und in den satteltaschen.
func _meals() -> int:
	var total := 0
	for good: String in Journey.FOOD:
		total += _state.inventory.count(good) + _state.horse.bags.count(good)
	return total


func _duration(hours: float) -> String:
	if hours < 24.0:
		return tr("MAP_HOURS").format({"hours": maxi(roundi(hours), 1)})
	return tr("MAP_DAYS").format({"days": ("%.1f" % (hours / 24.0)).replace(".", ",")})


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


## rucksack (zwei reihen) und leiste (eine reihe) als raster; alles darin lässt sich frei verschieben.
func _fill_slots(with_hint: bool = true) -> void:
	_state.sync_loadout()
	if with_hint:
		var hint := _line(tr("PANEL_SLOTS_HINT"))
		(hint.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for part in [["PANEL_SLOTS_BACKPACK", Loadout.HOTBAR, Loadout.HOTBAR + Loadout.BACKPACK], ["PANEL_SLOTS_BAR", 0, Loadout.HOTBAR]]:
		_line(tr(part[0]))
		_slot_grid("player", _state.inventory, part[1], part[2])


## ein raster aus den plätzen `from` bis `to` (ohne `to`) eines behälters.
func _slot_grid(box: String, container: Storage, from: int, to: int) -> void:
	var grid := GridContainer.new()
	# das lager zeigt viele kleine plätze, damit wagen und schuppen mit dem körper auf einen bildschirm passen
	var small := box == "other"
	grid.columns = OTHER_COLUMNS if small else Loadout.HOTBAR
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	_list.add_child(grid)
	var tools: Array = _state.catalog.tools
	var chosen: int = _state.loadout.selected if box == "player" else -1
	for i: int in range(from, to):
		var slot := SlotView.new()
		slot.setup(i, true, box)
		if small:
			slot.custom_minimum_size = Vector2(OTHER_SLOT, OTHER_SLOT)
			slot.size = slot.custom_minimum_size
		if box == "player" and i < Loadout.HOTBAR:
			slot.number = str(i + 1)
		var id: String = container.layout.slots[i]
		slot.show_item(id, tr(ItemIcon.name_key(id, tools)) if id != "" else "", i == chosen, _state.tools.get(id, 100.0) / 100.0 if id in tools else -1.0, container.amount_at(i))
		slot.dropped.connect(slot_drop)
		slot.quick.connect(slot_quick)
		grid.add_child(slot)
		_slot_views.append(slot)


## plätze, die der körper zeigt.
func slot_count() -> int:
	return _slot_views.filter(func(v: SlotView) -> bool: return v.box == "player").size()


## plätze der kiste, des wagens oder des lagers, falls eines offen ist.
func other_slot_count() -> int:
	return _slot_views.filter(func(v: SlotView) -> bool: return v.box == "other").size()


func _container(box: String) -> Storage:
	if box == "player":
		return _state.inventory
	return _storage if _kind == "storage" and _storage != null and _storage.layout != null else null


## legt den stapel von platz `from` auf platz `to` (tauscht, wenn dort schon etwas liegt). die behälter sind
## "player" (körper) und "other" (das offene lager); zwischen beiden zieht der stapel um, soweit er passt.
func slot_drop(from: int, to: int, from_box: String = "player", to_box: String = "player") -> void:
	var source := _container(from_box)
	var target := _container(to_box)
	if source == null or target == null:
		return
	_note = ""
	if source == target:
		source.layout.move(from, to)
	elif source.slot_good(from) == "":
		_note = tr("PANEL_STAY_WITH_YOU")
	elif source.move_stack(from, target, to) == 0:
		_note = tr("PANEL_NO_ROOM")
	else:
		_state.changed.emit("inventory", 0)
	_refresh.call_deferred()


## doppelklick: der stapel wandert auf den ersten freien platz auf der anderen seite.
func slot_quick(box: String, index: int) -> void:
	if _kind != "storage" or _container("other") == null:
		return
	slot_drop(index, -1, box, "other" if box == "player" else "player")


func _good_line(good: String, amount: int) -> HBoxContainer:
	return _line("%d × %s" % [amount, tr("GOOD_" + good)])


func _fill_inventory() -> void:
	_title.text = tr("PANEL_INVENTORY")
	var inventory := _state.inventory
	_fill_slots()
	_line(tr("PANEL_WEIGHT").format({"kg": "%.1f" % inventory.weight(), "max": "%d" % inventory.capacity_kg, "money": Economy.text(_state.money)}))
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
	if _answer != "" and _kind == "inventory":
		_line(_answer)
	_line(tr("PANEL_NEEDS"))
	for key: String in _state.needs.values:
		_line("    %s  %d" % [tr("NEED_" + key), ceili(_state.needs.values[key])])
	if inventory.count("werkzeug") > 0:
		_button(_row_of_buttons(), "repair", "PANEL_REPAIR", func() -> void:
			var tool := _state.repair()
			_refresh.call_deferred()
			if tool != "":
				_answer = tr("MSG_REPAIRED").format({"tool": tr("TOOL_" + tool)}))
	_button(_row_of_buttons(), "goods", "PANEL_GOODS", func() -> void:
		_kind = "goods"
		_refresh.call_deferred())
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
		var needs := "  (%s)" % ", ".join(materials) if not materials.is_empty() else ""
		var row := _line(tr("BUILDING_" + id) + needs)
		_button(row, "build:" + id, "PANEL_CHOOSE", func() -> void:
			close()
			build_chosen.emit(id))


func _fill_talk() -> void:
	var r: RefCounted = people.residents.get(_person)
	if r == null:
		close()
		return
	_title.text = r.full_name()
	_line(tr("TALK_SAVINGS").format({"money": Economy.text(people.residents[_person].money)}))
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
	var own := Business.site_of(_state, r.id)
	if own >= 0:
		_text(tr("TALK_OWNER").format({"building": tr("BUILDING_" + _state.sites[own].building)}))
	elif r.order != "":
		_text(tr("TALK_BUSY").format({"order": tr("ORDER_" + r.order)}))
	else:
		_text(tr("TALK_HIRE").format({"wage": Economy.text(_state.wage())}))
		if "waschen" in people.orders():
			_text(tr("TALK_HIRE_MINE").format({"wage": Economy.text(_state.wage_for("waschen"))}))
		var orders := HFlowContainer.new()
		orders.custom_minimum_size.x = 860
		orders.add_theme_constant_override("h_separation", 12)
		orders.add_theme_constant_override("v_separation", 8)
		_list.add_child(orders)
		for order: String in people.orders():
			_button(orders, "hire:" + order, "ORDER_" + order, func() -> void:
				var problem: String = people.hire(r.id, order)
				_say(tr(problem) if problem != "" else tr("TALK_HIRED")))
	if r.standing != "":
		_text(tr("TALK_STANDING").format({"order": tr("ORDER_" + r.standing)}))
		_button(_row_of_buttons(), "standing:off", "TALK_STANDING_OFF", func() -> void:
			people.set_standing(r.id, false)
			_refresh.call_deferred())
	elif r.order != "" and own < 0:
		_button(_row_of_buttons(), "standing:on", "TALK_STANDING_ON", func() -> void:
			people.set_standing(r.id, true)
			_refresh.call_deferred())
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


## welche waren die träger in dieses lager bringen.
func _fill_accept() -> void:
	_line(tr("PANEL_PORTERS"))
	var sells: Array = _state.catalog.buildings[_state.sites[_site].building].get("sells", [])
	for good: String in _state.catalog.goods:
		if not sells.is_empty() and not good in sells:
			continue
		var row := _line("    " + tr("GOOD_" + good))
		_button(row, "accept:" + good, "PANEL_ACCEPT_YES" if _state.accepts(_site, good) else "PANEL_ACCEPT_NO", func() -> void:
			_state.set_accept(_site, good, not _state.accepts(_site, good))
			_refresh.call_deferred())


func _fill_shop() -> void:
	var data: Dictionary = _state.catalog.buildings[_state.sites[_site].building]
	if data.has("pour"):
		_text(tr("PANEL_SALOON_NOTE"))
		_text(tr("PANEL_SALOON_PRICES").format({"price": Economy.text(Saloon.glass_price(_state))}))
		_line(tr("PANEL_SHOP_SALES").format({"today": Economy.text(_state.ledger.today.get("saloon", 0.0)), "yesterday": Economy.text(_state.ledger.yesterday.get("saloon", 0.0))}))
		return
	_text(tr("PANEL_SHOP_NOTE"))
	var list: Array[String] = []
	for good: String in _state.catalog.buildings[_state.sites[_site].building].sells:
		list.append("%s %s $" % [tr("GOOD_" + good), Economy.text(_state.price(good))])
	_text(tr("PANEL_SHOP_PRICES").format({"list": " · ".join(list)}))
	_line(tr("PANEL_SHOP_SALES").format({"today": Economy.text(_state.ledger.today.get("laden", 0.0)), "yesterday": Economy.text(_state.ledger.yesterday.get("laden", 0.0))}))


## am planwagen: nach bozeman fahren und festlegen, was die träger tun.
func _fill_wagon_trade() -> void:
	if _state.wagon_away:
		_line(tr("PANEL_WAGON_AWAY").format({"days": maxi(int(_state.trip.back) - _state.day, 1)}))
	_button(_row_of_buttons(), "unload", "PANEL_UNLOAD_ON" if _state.wagon_unload else "PANEL_UNLOAD_OFF", func() -> void:
		_state.wagon_unload = not _state.wagon_unload
		_refresh.call_deferred())
	_buttons["unload"].custom_minimum_size.x = 460
	_line(tr("PANEL_LOAD_LIST"))
	for good: String in _state.catalog.goods:
		if Economy.base(_state, good) <= 0.0:
			continue
		var row := _line("    " + tr("GOOD_" + good))
		_button(row, "load:" + good, "PANEL_LOAD_YES" if _state.wagon_load.has(good) else "PANEL_LOAD_NO", func() -> void:
			_state.set_wagon_load(good, not _state.wagon_load.has(good))
			_refresh.call_deferred())


func _fill_trade() -> void:
	_title.text = tr("PANEL_TRADE_MERCHANT" if _merchant else "PANEL_TRADE_BOZEMAN")
	var wagon := _state.wagon_storage
	_line(tr("PANEL_CASH").format({"money": Economy.text(_state.money)}))
	_line(tr("PANEL_LOAD").format({"kg": "%.0f" % wagon.weight(), "max": "%.0f" % wagon.capacity_kg}))
	var income := Economy.revenue(_state, _sell)
	var spent := Economy.cost(_state, _buy)
	_line(tr("PANEL_SUM").format({"revenue": Economy.text(income), "cost": Economy.text(spent), "rest": Economy.text(_state.money + income - spent)}))
	if _answer != "":
		_line(_answer)
	_button(_row_of_buttons(), "deal", "PANEL_DEAL" if _merchant else "PANEL_DEPART", func() -> void:
		var trouble := Economy.problem(_state, _sell, _buy, _merchant)
		if trouble != "":
			_answer = tr(trouble)
			_refresh.call_deferred()
			return
		close()
		trade_requested.emit(_sell, _buy, _merchant))
	_line(tr("PANEL_SELL"))
	var anything := false
	for good: String in wagon.counts:
		if Economy.base(_state, good) <= 0.0:
			continue
		anything = true
		var row := _line("    " + tr("PANEL_SELL_ROW").format({"good": tr("GOOD_" + good), "have": wagon.count(good), "price": Economy.text(_state.sell_price(good))}))
		_amount_buttons(row, "sell", _sell, good, wagon.count(good))
	if not anything:
		_line("    " + tr("PANEL_SELL_EMPTY"))
	_line(tr("PANEL_BUY"))
	for good: String in _state.catalog.goods:
		if not _state.catalog.goods[good].get("import", false) or not _state.available(good):
			continue
		var stock: int = _state.merchant.get("stock", {}).get(good, 0) if _merchant else 999
		if stock == 0 and not _buy.has(good):
			continue
		var key := "PANEL_BUY_ROW_STOCK" if _merchant else "PANEL_BUY_ROW"
		var row := _line("    " + tr(key).format({"good": tr("GOOD_" + good), "price": Economy.text(_state.buy_price(good)), "stock": stock}))
		_amount_buttons(row, "buy", _buy, good, stock)


func _amount_buttons(row: Node, kind: String, chosen: Dictionary, good: String, most: int) -> void:
	var label := Label.new()
	label.text = str(chosen.get(good, 0))
	label.custom_minimum_size.x = 60
	row.add_child(label)
	var step: int = TRADE_STEPS.get(good, 1)
	for side: Array in [["-", "−", -step], ["+", "+", step]]:
		var key: String = kind + side[0] + ":" + good
		_button(row, key, side[1], func() -> void:
			var amount := clampi(chosen.get(good, 0) + side[2], 0, most)
			if amount > 0:
				chosen[good] = amount
			else:
				chosen.erase(good)
			_answer = ""
			_refresh.call_deferred())
		_buttons[key].custom_minimum_size.x = 60


func _fill_station() -> void:
	if _state.station(_site).is_empty():
		close()
		return
	var site: RefCounted = _state.sites[_site]
	var data := _state.station(_site)
	var job: Dictionary = _state.catalog.jobs[_state.recipe(_site).job]
	_title.text = tr("BUILDING_" + site.building)
	if data.recipes.size() > 1:
		var choice := _row_of_buttons()
		var shown := 0
		var chosen: String = site.recipe if site.recipe != "" else data.recipes[0].job
		for entry: Dictionary in data.recipes:
			var id: String = entry.job
			if not site.herd.is_empty() and not Disease.offered(_state, _site, id):
				continue
			# nicht mehr als vier nebeneinander, sonst läuft die reihe aus dem fenster
			if shown > 0 and shown % 4 == 0:
				choice = _row_of_buttons()
			shown += 1
			var label := tr("JOB_" + id)
			_button(choice, "recipe:" + id, tr("PANEL_CHOSEN").format({"job": label}) if id == chosen else label, func() -> void:
				_state.set_recipe(_site, id)
				_refresh.call_deferred())
	if not site.herd.is_empty():
		_fill_herd(site)
	if Placer.bound(_state, _site):
		_fill_gold_note()
	elif _state.livestock.blocked(_state, _site, _state.recipe(_site).job):
		_text(tr("PANEL_WAIT_" + _state.recipe(_site).job))
	elif _state.paused(_site):
		_text(tr("PANEL_PAUSED"))
	var goods := _state.station_inputs(_site).keys()
	for good: String in site.input.counts:
		if not good in goods:
			goods.append(good)
	for good: String in goods:
		var row := _line(tr("PANEL_STATION_IN").format({"count": site.input.count(good), "good": tr("GOOD_" + good), "max": int(data.input_max)}))
		if _state.inventory.count(good) > 0:
			_button(row, "supply", "PANEL_SUPPLY", func() -> void:
				_state.supply(_site)
				_refresh.call_deferred())
	var made: Array = job.outputs.keys()
	for good: String in site.output.counts:
		if not good in made:
			made.append(good)
	for good: String in made:
		_line(tr("PANEL_STATION_OUT").format({"count": site.output.count(good), "good": tr("GOOD_" + good), "max": int(data.output_max)}))
	_collect_button(site)


## zahlen ohne überflüssige nullen: 9 und 3,6.
func _number(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return ("%.1f" % value).replace(".", ",")


## die herde einer koppel: weide, tiere kaufen und verkaufen, wolle, heu.
func _fill_herd(site: RefCounted) -> void:
	var stock := _state.livestock
	var herd: Dictionary = site.herd
	_line(tr("PANEL_HERD_PASTURE").format({"load": _number(stock.load_of(herd)), "cap": int(stock.capacity(_state, _site))}))
	for id: String in stock.ids():
		var row := _line(tr("PANEL_HERD_COUNT").format({"count": stock.count(herd, id), "animals": tr("ANIMALS_" + id)}))
		_button(row, "buy:" + id, tr("PANEL_HERD_BUY").format({"animal": tr("ANIMAL_" + id), "price": Economy.text(stock.price(_state, id))}), func() -> void:
			_note = ""
			if stock.buy(_state, _site, id, 1) == 0:
				_note = tr("PANEL_HERD_NO_BUY")
			_refresh.call_deferred())
		if stock.count(herd, id) > 0:
			_button(row, "sell:" + id, tr("PANEL_HERD_SELL").format({"animal": tr("ANIMAL_" + id), "price": Economy.text(stock.price(_state, id) * stock.sell_share * Disease.sale_share(_state, herd, id))}), func() -> void:
				_note = "" if stock.sell(_state, _site, id, 1) > 0 else tr("PANEL_QUARANTINE")
				_refresh.call_deferred())
	_fill_disease(herd)
	if stock.count(herd, "schaf") > 0:
		_line(tr("PANEL_HERD_WOOL").format({"wool": _number(float(herd.wool))}))
	var hay_row := _line(tr("PANEL_HERD_HAY").format({"hay": stock.hay_on_hand(site), "need": ceili(stock.daily_hay(_state, herd) * _state.catalog.days_per_season)}))
	if _state.inventory.count("heu") > 0:
		_button(hay_row, "hay", "PANEL_HERD_HAY_PUT", func() -> void:
			_state.put_hay(_site)
			_refresh.call_deferred())
	_text(tr("PANEL_HERD_WINTER"))
	var names: Array[String] = []
	for guard: String in _state.predators.guards(_state, site):
		names.append(tr("GUARD_" + guard))
	var guard_row := _line(tr("PANEL_GUARDS").format({"list": ", ".join(names) if not names.is_empty() else tr("PANEL_GUARDS_NONE")}))
	if not herd.get("dog", false):
		_button(guard_row, "dog", tr("PANEL_DOG_BUY").format({"price": Economy.text(_state.dog_price())}), func() -> void:
			_note = "" if _state.buy_dog(_site) else tr("PANEL_HERD_NO_BUY")
			_refresh.call_deferred())
	_text(tr("PANEL_QUIET" if _state.predators.is_quiet(_state, _site) else "PANEL_GUARDS_HINT"))
	if _note != "":
		_text(_note)


## was den tieren fehlt und was zu tun ist.
func _fill_disease(herd: Dictionary) -> void:
	if Disease.visible(herd):
		_line(tr("PANEL_SCAB").format({"share": ceili(float(herd.scab) * 100.0), "packs": Disease.packs(_state, herd)}))
	if int(herd.bath) > 0:
		_line(tr("PANEL_BATH").format({"done": mini(int(herd.bath), int(herd.schaf)), "all": int(herd.schaf)}))
	elif int(herd.dips) > 0:
		var values: Dictionary = _state.livestock.disease
		var first := int(herd.dip_day) + int(values.dip_first) - _state.day
		if first > 0:
			_line(tr("PANEL_DIP_WAIT").format({"days": first}))
		else:
			_line(tr("PANEL_DIP_NOW").format({"days": int(herd.dip_day) + int(values.dip_last) - _state.day}))
	if int(herd.dead) > 0:
		_line(tr("PANEL_BLACKLEG").format({"count": int(herd.dead)}))
	elif int(herd.rind) > 0 and _state.day < int(herd.soil):
		_line(tr("PANEL_SOIL"))
	if int(herd.rind) > 0 and _state.day < int(herd.shots):
		_line(tr("PANEL_SHOTS").format({"days": int(herd.shots) - _state.day}))


## was die goldwäsche über den fund sagt: restgold, ertrag, frost.
func _fill_gold_note() -> void:
	if Placer.left_of(_state, _site) <= 0:
		_text(tr("PANEL_GOLD_EMPTY"))
		return
	_line(tr("PANEL_GOLD_LEFT").format({"left": Placer.left_of(_state, _site), "total": Placer.total_of(_state, _site)}))
	if Placer.halted(_state, _site):
		_text(tr("PANEL_GOLD_FROZEN"))
	else:
		_line(tr("PANEL_GOLD_RATE").format({"rate": Economy.text(Placer.per_day(_state, _site))}))


func _collect_button(site: RefCounted) -> void:
	if site.output.counts.is_empty():
		return
	_button(_row_of_buttons(), "collect", "PANEL_TAKE", func() -> void:
		if _state.collect(_site) == 0:
			_line(tr("MSG_HANDS_FULL"))
		else:
			_refresh.call_deferred())


func _fill_field() -> void:
	if not _state.sites.has(_site) or _state.sites[_site].field.is_empty():
		close()
		return
	var site: RefCounted = _state.sites[_site]
	var field: Dictionary = site.field
	_title.text = tr("BUILDING_feld")
	_line(tr("FIELD_STATE").format({"stage": tr("FIELD_" + field.stage)}))
	var task := _state.field_task(_site)
	_text(tr("FIELD_NEXT").format({"task": tr("JOB_" + task)}) if task != "" else tr("FIELD_WAIT_" + field.stage))
	_line(tr("FIELD_CROP").format({"good": tr("GOOD_" + field.crop)}))
	if field.stage == "gesaet":
		var water := float(field.get("water", Farming.FRESH_WATER))
		_line(tr("FIELD_WATER_" + ("parched" if water < Farming.THIRSTY else "dry" if water < Farming.WATER_BELOW else "wet")))
		_text(tr("FIELD_DITCH" if Farming.has_ditch(_state, site) else "FIELD_NO_DITCH"))
	if field.stage in ["gesaet", "reif"]:
		_line(tr("FIELD_HARVEST").format({"count": Farming.harvest(field), "full": Farming.YIELD}))
	if field.stage in ["brach", "gepfluegt"]:
		var choice := _row_of_buttons()
		for crop: String in Farming.CROPS:
			_button(choice, "crop:" + crop, "GOOD_" + crop, func() -> void:
				field.crop = crop
				_refresh.call_deferred())
	var seed_row := _line(tr("FIELD_SEED").format({"count": site.input.count("saatgut")}))
	if _state.inventory.count("saatgut") > 0 and not _state.station_inputs(_site).is_empty():
		_button(seed_row, "supply", "PANEL_SUPPLY", func() -> void:
			_state.supply(_site)
			_refresh.call_deferred())
	for good: String in site.output.counts:
		_good_line(good, site.output.count(good))
	_collect_button(site)
	_button(_row_of_buttons(), "abandon", "FIELD_ABANDON", func() -> void:
		var id := _site
		close()
		_state.remove_field(id))


## alles auf einen blick: waren mit zielen, leute, betriebe.
func _fill_goods() -> void:
	_title.text = tr("PANEL_GOODS")
	var all := _state.goods_overview()
	for r: RefCounted in people.residents.values():
		if r.carrying != "":
			var entry: Dictionary = all.get_or_add(r.carrying, {})
			entry["unterwegs"] = entry.get("unterwegs", 0) + r.carried
	if people.eaters() > 0 and not _state.has_meal():
		_text(tr("PANEL_NOTHING_TO_EAT"))
	if people.growth_note != "":
		_text(tr("GROWTH_HELD_" + people.growth_note))
	var need := Hardship.wood_today(_state, people)
	if need > 0.0:
		_line(tr("PANEL_WOOD").format({"need": ("%.1f" % need).replace(".", ","), "stock": _state.stock("stamm")}))
	_line(tr("PANEL_CASH").format({"money": Economy.text(_state.money)}))
	_line(tr("PANEL_INDEX").format({"year": _state.year(), "percent": roundi(_state.price_index() * 100.0), "wage": Economy.text(_state.wage())}))
	_button(_row_of_buttons(), "town", "PANEL_TOWN", func() -> void:
		_kind = "town"
		_refresh.call_deferred())
	for entry: Array in [["PANEL_TODAY", _state.ledger.today], ["PANEL_YESTERDAY", _state.ledger.yesterday]]:
		var list: Array[String] = []
		for kind: String in entry[1]:
			var amount: float = entry[1][kind]
			list.append(tr("LEDGER_" + kind).format({"money": ("+" if amount > 0.0 else "") + Economy.text(amount)}))
		_text("    " + tr("PANEL_LEDGER").format({"day": tr(entry[0]), "list": " · ".join(list) if not list.is_empty() else tr("PANEL_NOTHING")}))
	_line(tr("PANEL_WARES"))
	for good: String in _state.catalog.goods:
		if not all.has(good) and not TARGET_STEPS.has(good):
			continue
		var total := 0
		var places: Array[String] = []
		for place: String in ["lager", "kiste", "betrieb", "boden", "baustelle", "unterwegs", "hand", "satteltaschen", "wagen"]:
			if all.get(good, {}).has(place):
				total += all[good][place]
				places.append("%s %d" % [tr("PLACE_" + place), all[good][place]])
		var row := _line("%d × %s" % [total, tr("GOOD_" + good)])
		if TARGET_STEPS.has(good):
			_target_buttons(row, good)
		if Economy.base(_state, good) > 0.0:
			places.push_front(tr("PANEL_PRICE").format({"price": Economy.text(_state.price(good)), "sell": Economy.text(_state.sell_price(good))}))
		if not places.is_empty():
			_text("        " + " · ".join(places))
	_fill_workers()
	_fill_places()


func _target_buttons(row: Node, good: String) -> void:
	var target: int = _state.targets.get(good, 0)
	var label := Label.new()
	label.text = tr("PANEL_TARGET").format({"amount": target}) if target > 0 else tr("PANEL_ON_DEMAND" if _state.catalog.goods[good].get("on_demand", false) else "PANEL_NO_TARGET")
	label.custom_minimum_size.x = 160
	row.add_child(label)
	for side: Array in [["less:", "−", -1], ["more:", "+", 1]]:
		_button(row, side[0] + good, side[1], func() -> void:
			_state.set_target(good, maxi(target + side[2] * TARGET_STEPS[good], 0))
			_refresh.call_deferred())
		_buttons[side[0] + good].custom_minimum_size.x = 60


func _fill_workers() -> void:
	_line(tr("PANEL_WORKERS"))
	for r: RefCounted in people.residents.values():
		if r.test:
			continue
		var order: String = r.standing if r.standing != "" else r.order
		var key := "PANEL_WORKER_STANDING" if r.standing != "" else "PANEL_WORKER"
		var own := Business.site_of(_state, r.id) >= 0
		if own:
			order = "betrieb"
		var row := _line("    " + tr(key).format({"name": r.full_name(), "order": tr("ORDER_" + order) if order != "" else tr("PANEL_IDLE")}))
		if order != "" and not own:
			_button(row, "standing:%d" % r.id, "TALK_STANDING_OFF" if r.standing != "" else "TALK_STANDING_ON", func() -> void:
				people.set_standing(r.id, r.standing == "")
				_refresh.call_deferred())
			_buttons["standing:%d" % r.id].custom_minimum_size.x = 340


func _fill_places() -> void:
	_line(tr("PANEL_PLACES"))
	for site: RefCounted in _state.sites.values():
		var status := ""
		if not site.field.is_empty():
			var task := _state.field_task(site.id)
			status = tr("JOB_" + task) if task != "" else tr("FIELD_" + site.field.stage)
		elif not _state.station(site.id).is_empty():
			status = tr("STATUS_" + _status(site))
		else:
			continue
		var title := tr("BUILDING_" + site.building)
		if _state.is_private(site.id):
			title = tr("PANEL_OWNED").format({"building": title, "name": _owner_name(site)})
		_line("    " + tr("PANEL_STATUS").format({"name": title, "status": status}))
	_fill_worn()


## was ausgebessert werden will, das schlimmste zuerst.
func _fill_worn() -> void:
	var worn: Array = _state.near_sites().filter(func(s: RefCounted) -> bool: return Upkeep.wants_mending(s))
	if worn.is_empty():
		return
	worn.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.condition < b.condition)
	_line(tr("PANEL_WORN"))
	for site: RefCounted in worn.slice(0, WORN_ROWS):
		_line("    " + tr("PANEL_WORN_ROW").format({"name": tr("BUILDING_" + site.building), "condition": floori(site.condition), "count": Upkeep.pieces(site), "good": tr("GOOD_" + Upkeep.good_for(site)), "note": tr("PANEL_UNSAFE") if site.condition < Upkeep.UNSAFE else ""}))
	if worn.size() > WORN_ROWS:
		_line("    " + tr("PANEL_WORN_MORE").format({"count": worn.size() - WORN_ROWS}))


func _status(site: RefCounted) -> String:
	if _state.paused(site.id):
		return "paused"
	if _state.station_ready(site.id):
		return "ready"
	var needed := _state.station_inputs(site.id)
	for good: String in needed:
		if site.input.count(good) < int(needed[good]):
			return "input"
	return "full"


func _fill_storage() -> void:
	_title.text = tr(_storage_title)
	_line(tr("PANEL_LOAD").format({"kg": "%.0f" % _storage.weight(), "max": "%.0f" % _storage.capacity_kg}))
	if _storage == _state.wagon_storage:
		# ganz oben, damit man nicht an allen waren vorbeiblättern muss
		_button(_row_of_buttons(), "bozeman", "PANEL_BOZEMAN", func() -> void:
			# erst nach dem klick: das neue fenster löscht diesen knopf
			open_trade.call_deferred(false))
	if _storage == _state.horse.bags:
		_fill_horse()
	if _storage.layout != null:
		_fill_storage_slots()
	else:
		_fill_storage_list()
	if _site >= 0 and _state.is_shop(_state.sites[_site]):
		_fill_shop()
	if _site >= 0 and _storage != _state.chest_of(_site):
		_fill_accept()
	if _storage == _state.wagon_storage:
		_fill_wagon_trade()
	if _drivable:
		var row := _line("")
		_button(row, "drive", "PANEL_DRIVE", func() -> void:
			close()
			drive_requested.emit())


## zustand des pferds und füttern aus der hand.
func _fill_horse() -> void:
	var horse := _state.horse
	_line(tr("PANEL_HORSE_TRUST").format({"trust": roundi(horse.trust), "how": tr("HORSE_TRUSTS" if horse.trust >= 70.0 else ("HORSE_KNOWS" if horse.obeys() else "HORSE_SHY"))}))
	var row := _line(tr("PANEL_HORSE_FOOD").format({"food": roundi(horse.food)}))
	if _state.inventory.count("heu") > 0:
		_button(row, "feed", "PANEL_HORSE_FEED", func() -> void:
			_note = "" if _state.feed_horse() else tr("PANEL_HORSE_FULL")
			_refresh.call_deferred())
	_text(tr("PANEL_HORSE_HINT"))
	if _note != "":
		_text(_note)


## lager ohne plätze (läden): jede ware als zeile mit knöpfen.
func _fill_storage_list() -> void:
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


## lager mit plätzen (kiste, wagen, schuppen): oben das lager, darunter der körper; stapel werden hinübergezogen.
func _fill_storage_slots() -> void:
	_storage.sync_slots()
	_line(tr("PANEL_SLOTS_USED").format({"used": _storage.stacks(), "max": _storage.slot_count}))
	var hint := _line(tr("PANEL_STORAGE_HINT"))
	(hint.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _note != "":
		_line(_note)
	_slot_grid("other", _storage, 0, _storage.layout.slots.size())
	_line(tr("PANEL_CARRIED"))
	_fill_slots(false)


func _owner_name(site: RefCounted) -> String:
	var owner: RefCounted = people.residents.get(int(site.business.owner))
	return owner.full_name() if owner != null else ""


func _fill_business() -> void:
	if not _state.sites.has(_site):
		close()
		return
	if _state.is_private(_site):
		_fill_owned(_state.sites[_site])
	else:
		_fill_plot(_state.sites[_site])


## ein freies grundstück: angebot wählen und sehen, warum noch keiner kommt.
func _fill_plot(site: RefCounted) -> void:
	if not _state.catalog.buildings[site.building].get("plot", false):
		close()
		return
	_title.text = tr("BUILDING_grundstueck")
	_text(tr("PLOT_NOTE"))
	var choice := _row_of_buttons()
	for deal: String in Business.DEALS:
		var label := tr("PLOT_" + deal).format({"money": Economy.text(Business.rent(_state) if deal == "pacht" else Business.lot_price(_state))})
		_button(choice, "offer:" + deal, tr("PANEL_CHOSEN").format({"job": label}) if site.business.offer == deal else label, func() -> void:
			Business.set_offer(_state, _site, deal)
			_refresh.call_deferred())
	var lacking: Array[String] = []
	for entry: String in Business.obstacles(_state, people):
		if entry == "people":
			lacking.append(tr("PLOT_PEOPLE").format({"count": people.eaters(), "need": int(_state.catalog.business.village)}))
		else:
			lacking.append(tr("PLOT_BUILDING").format({"building": tr("BUILDING_" + entry)}))
	if not lacking.is_empty():
		_text(tr("PLOT_WAITING").format({"list": ", ".join(lacking)}))
	else:
		var trade := Business.best_trade(_state, people)
		_text(tr("PLOT_SOON").format({"building": tr("BUILDING_" + trade)}) if trade != "" else tr("PLOT_NO_DEMAND"))
	_button(_row_of_buttons(), "abandon", "PLOT_ABANDON", func() -> void:
		var id := _site
		close()
		_state.abandon(id))


## der betrieb eines bewohners: was läuft, was fehlt und was man kaufen kann.
func _fill_owned(site: RefCounted) -> void:
	_title.text = tr("BUILDING_" + site.building)
	var deal: String = site.business.deal
	_text(tr("BIZ_OWNER").format({"name": _owner_name(site)}) + " · " + tr("BIZ_" + deal).format({"money": Economy.text(Business.rent(_state))}))
	_line(tr("BIZ_CASH").format({"money": Economy.text(site.business.cash)}))
	var shop: bool = _state.is_shop(site)
	if not site.complete():
		var missing: Array[String] = []
		var needed: Dictionary = site.missing()
		for good: String in needed:
			if needed[good] > 0:
				missing.append("%d × %s" % [needed[good], tr("GOOD_" + good)])
		_text(tr("BIZ_BUILDING").format({"done": site.placed.size(), "all": site.parts.size()}))
		if not missing.is_empty():
			_text(tr("BIZ_MISSING").format({"list": ", ".join(missing)}))
		return
	if shop:
		_text(tr("BIZ_SHOP"))
	else:
		var waiting: Array[String] = []
		var inputs: Dictionary = _state.station_inputs(site.id)
		for good: String in inputs:
			if site.input.count(good) < int(inputs[good]):
				waiting.append(tr("GOOD_" + good))
		_text(tr("BIZ_WAITING").format({"list": ", ".join(waiting)}) if not waiting.is_empty() else tr("BIZ_WORKING"))
		_text(tr("BIZ_SALES").format({"money": Economy.text(site.business.sales)}))
	var stored: RefCounted = Business.shelf(_state, site.id)
	for good: String in stored.counts.keys():
		var row := _line(tr("BIZ_GOOD").format({"count": stored.count(good), "good": tr("GOOD_" + good), "price": Economy.text(Business.price(_state, site.id, good))}))
		_button(row, "buy:" + good, "BIZ_BUY", func() -> void:
			if Business.buy(_state, _site, good) == 0:
				_line(tr("BIZ_CANNOT_BUY"))
			else:
				_refresh.call_deferred())


## steuern einstellen und sehen, was die stadtkasse hat. ein rathaus gibt es noch nicht.
func _fill_town() -> void:
	_title.text = tr("PANEL_TOWN")
	_text(tr("TOWN_NOTE"))
	_line(tr("TOWN_CASH").format({"money": Economy.text(_state.town.cash)}))
	var last: Dictionary = _state.town.last
	_line(tr("TOWN_LAST").format({"grund": Economy.text(last.grund), "gewerbe": Economy.text(last.gewerbe), "kopf": Economy.text(last.kopf)}))
	var length: int = _state.catalog.days_per_season
	_line(tr("TOWN_NEXT").format({"days": length - _state.day % length}))
	_line(tr("TOWN_RATES"))
	for kind: String in Town.KINDS:
		var row := _line("    " + tr("TOWN_RATE_" + kind).format({"rate": Economy.text(Town.rate(_state, kind))}))
		for side: Array in [["rate-:", "−", -1], ["rate+:", "+", 1]]:
			_button(row, side[0] + kind, side[1], func() -> void:
				Town.set_rate(_state, people, kind, Town.rate(_state, kind) + side[2] * Town.step(_state, kind))
				_refresh.call_deferred())
			_buttons[side[0] + kind].custom_minimum_size.x = 60
	_text(tr("TOWN_OPINION"))
	_button(_row_of_buttons(), "wages", "TOWN_WAGES_ON" if _state.town.wages else "TOWN_WAGES_OFF", func() -> void:
		_state.town.wages = not _state.town.wages
		_refresh.call_deferred())
	_buttons["wages"].custom_minimum_size.x = 520


## einlagen und der kredit.
func _fill_bank() -> void:
	if not _state.sites.has(_site):
		close()
		return
	_title.text = tr("BUILDING_bank")
	var bank: Dictionary = _state.bank
	_line(tr("PANEL_CASH").format({"money": Economy.text(_state.money)}))
	_line(tr("BANK_DEPOSIT").format({"money": Economy.text(bank.deposit), "rate": Economy.text(float(_state.catalog.bank.deposit_rate))}))
	var deposits := _row_of_buttons()
	_bank_button(deposits, "deposit:10", "BANK_IN", func() -> String: return Bank.deposit(_state, 10.0))
	_bank_button(deposits, "deposit:all", "BANK_IN_ALL", func() -> String: return Bank.deposit(_state, _state.money))
	_bank_button(deposits, "withdraw:10", "BANK_OUT", func() -> String: return Bank.withdraw(_state, 10.0))
	_bank_button(deposits, "withdraw:all", "BANK_OUT_ALL", func() -> String: return Bank.withdraw(_state, bank.deposit))
	if bank.loan > 0.0:
		_line(tr("BANK_LOAN").format({"money": Economy.text(bank.loan), "rate": Economy.text(bank.rate)}))
		var left: int = int(_state.catalog.bank.foreclose_days) - (_state.day - int(bank.paid_day))
		_text(tr("BANK_DUE").format({"days": maxi(left, 0)}))
	else:
		_line(tr("BANK_NO_DEBT"))
	if bank.seized:
		_text(tr("BANK_LOCKED"))
	else:
		_text(tr("BANK_OFFER").format({"rate": Economy.text(Bank.loan_rate(_state, people)), "limit": Economy.text(Bank.limit(_state))}))
	var loans := _row_of_buttons()
	_bank_button(loans, "borrow:10", "BANK_BORROW", func() -> String: return Bank.borrow(_state, people, 10.0))
	_bank_button(loans, "borrow:all", "BANK_BORROW_ALL", func() -> String: return Bank.borrow(_state, people, floorf(Bank.limit(_state) * 100.0) / 100.0))
	_bank_button(loans, "repay:10", "BANK_REPAY", func() -> String: return Bank.repay(_state, 10.0))
	_bank_button(loans, "repay:all", "BANK_REPAY_ALL", func() -> String: return Bank.repay(_state, bank.loan))
	_button(_row_of_buttons(), "auto", "BANK_AUTO_ON" if bank.get("auto", false) else "BANK_AUTO_OFF", func() -> void:
		_state.bank.auto = not _state.bank.get("auto", false)
		_refresh.call_deferred())
	_buttons["auto"].custom_minimum_size.x = 520
	_text(tr("BANK_AUTO_NOTE"))
	if _answer != "":
		_text(_answer)


func _bank_button(row: Node, key: String, label: String, action: Callable) -> void:
	_button(row, key, label, func() -> void:
		var problem: String = action.call()
		_answer = tr(problem) if problem != "" else ""
		_refresh.call_deferred())
