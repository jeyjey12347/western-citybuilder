extends CanvasLayer
## pause mit einstellungen und tastenbelegung. läuft weiter, während das spiel steht.

signal settings_changed
signal opened
signal closed
signal save_requested(slot: String)
signal load_requested(slot: String)
signal test_requested(kind: String)

const Settings = preload("res://core/settings.gd")
const Economy = preload("res://sim/economy.gd")
const TEST_AIDS := ["material", "money", "season", "weather", "disaster", "fire", "age", "sick", "range", "merchant", "tenant", "treasury", "taxes", "residents", "village", "tutorial", "skip_tutorial", "hunt", "predators", "travel", "load", "clear"]
const Bindings = preload("res://core/input_bindings.gd")
const SaveGame = preload("res://sim/save_game.gd")
const GameClock = preload("res://sim/game_clock.gd")

var is_open := false
var page := "main"
## in der ansicht von oben bleibt der mauszeiger sichtbar
var keep_mouse_free := false
var test_buttons := {}
var capturing := ""
## name der einstellung -> bedienelement
var controls := {}
## seite -> zurück-knopf
var back_buttons := {}
var save_folder := "user://saves"
## platz -> knopf auf der offenen speichern- oder laden-seite
var slot_buttons := {}

var _settings: Settings
var _root := Control.new()
var _pages := {}
var _key_buttons := {}
var _lists: Array[ScrollContainer] = []
var _slot_grids := {}
var _refreshing := false


func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(settings: Settings) -> void:
	_settings = settings
	var theme := Theme.new()
	theme.default_font_size = 24
	_root.theme = theme
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.04, 0.03, 0.9)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	_build_main()
	_build_settings()
	_build_keys()
	_build_slots("save", "MENU_SAVE")
	_build_slots("load", "MENU_LOAD")
	refresh()


func open() -> void:
	opened.emit()
	is_open = true
	_root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_page("main")


func close() -> void:
	is_open = false
	capturing = ""
	_root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func back() -> void:
	if page == "main":
		close()
	else:
		show_page("main")


func show_page(name: String) -> void:
	page = name
	capturing = ""
	_fit_lists()
	for key: String in _pages:
		_pages[key].visible = key == name
	refresh()


## die listen füllen die bildhöhe, ohne die knöpfe darunter zu verdrängen.
func _fit_lists() -> void:
	var height := clampf(get_viewport().get_visible_rect().size.y - 240.0, 200.0, 680.0)
	for list in _lists:
		list.custom_minimum_size.y = height


func start_capture(action: String) -> void:
	refresh()
	capturing = action
	_key_buttons[action].text = "KEY_PRESS"


## setzt nur das zurück, was auf der offenen seite steht.
func reset_defaults() -> void:
	if page == "keys":
		_settings.bindings.reset()
		_settings.bindings.apply()
	else:
		_settings.reset_values()
		_settings.resolution = Settings.first_run_resolution(DisplayServer.screen_get_size())
	refresh()
	settings_changed.emit()


func refresh() -> void:
	_refreshing = true
	controls.resolution.select(Settings.RESOLUTIONS.find(_settings.resolution))
	controls.fps_limit.select(Settings.FPS_LIMITS.find(_settings.fps_limit))
	for name: String in Settings.FLAGS:
		controls[name].button_pressed = _settings.get(name)
	for name: String in Settings.RANGES:
		controls[name].value = _settings.get(name)
		_show_value(name)
	for action: String in _key_buttons:
		_key_buttons[action].text = _settings.bindings.label(action)
	_refresh_slots()
	_refreshing = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _settings != null and not is_open:
		open()


func _input(event: InputEvent) -> void:
	# falls das fenster die maus beim start nicht fangen konnte.
	# nie, solange ein fenster offen ist (dann steht das spiel) oder der zeiger gebraucht wird.
	if not is_open and not get_tree().paused and not keep_mouse_free and event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if capturing != "":
		_capture(event)
		return
	if event.is_echo():
		return
	if event.is_action_pressed("pause") or (is_open and event.is_action_pressed("ui_cancel")):
		if is_open:
			back()
		else:
			open()
		get_viewport().set_input_as_handled()


func _capture(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event.is_echo():
		return
	var code := Bindings.code_from_event(event)
	if code == "":
		return
	get_viewport().set_input_as_handled()
	var action := capturing
	capturing = ""
	if code == "key:%d" % KEY_ESCAPE:
		refresh()
		return
	_settings.bindings.rebind(action, code)
	_settings.bindings.apply()
	refresh()
	settings_changed.emit()


func _new_page(name: String, title: String) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	var heading := Label.new()
	heading.text = title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 40)
	box.add_child(heading)
	_pages[name] = center
	return box


func _scroll_grid(box: VBoxContainer) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(880, 520)
	_lists.append(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	return grid


func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 48)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _row(grid: GridContainer, text: String, control: Control) -> void:
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(label)
	grid.add_child(control)


func _build_main() -> void:
	var box := _new_page("main", "MENU_PAUSE")
	_button(box, "MENU_RESUME", close)
	_button(box, "MENU_SAVE", show_page.bind("save"))
	_button(box, "MENU_LOAD", show_page.bind("load"))
	_button(box, "MENU_SETTINGS", show_page.bind("settings"))
	_button(box, "MENU_KEYS", show_page.bind("keys"))
	_button(box, "MENU_TESTAID", show_page.bind("testaid"))
	_button(box, "MENU_QUIT", func() -> void: get_tree().quit())
	_build_testaid()


## hilfen zum ausprobieren, solange das spiel entsteht.
func _build_testaid() -> void:
	var box := _new_page("testaid", "MENU_TESTAID")
	# zwei spalten, sonst ragt die liste aus dem bild
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	box.add_child(grid)
	for kind: String in TEST_AIDS:
		test_buttons[kind] = _button(grid, "TEST_" + kind, func() -> void:
			test_requested.emit(kind)
			close())
	_button(box, "MENU_BACK", back)


func _build_settings() -> void:
	var box := _new_page("settings", "MENU_SETTINGS")
	var grid := _scroll_grid(box)

	var resolution := OptionButton.new()
	for size in Settings.RESOLUTIONS:
		resolution.add_item("%d × %d" % [size.x, size.y])
	resolution.item_selected.connect(func(i: int) -> void: _change("resolution", Settings.RESOLUTIONS[i]))
	_add_control(grid, "resolution", "SET_RESOLUTION", resolution)
	_add_check(grid, "fullscreen", "SET_FULLSCREEN")
	_add_slider(grid, "render_scale", "SET_RENDER_SCALE", 0.05)
	_add_slider(grid, "view_distance", "SET_VIEW_DISTANCE", 0.25)

	var fps := OptionButton.new()
	for limit in Settings.FPS_LIMITS:
		fps.add_item("SET_UNLIMITED" if limit == 0 else str(limit))
	fps.item_selected.connect(func(i: int) -> void: _change("fps_limit", Settings.FPS_LIMITS[i]))
	_add_control(grid, "fps_limit", "SET_FPS_LIMIT", fps)
	_add_check(grid, "vsync", "SET_VSYNC")
	_add_check(grid, "shadows", "SET_SHADOWS")
	_add_check(grid, "ground_detail", "SET_GROUND_DETAIL")
	_add_slider(grid, "ui_scale", "SET_UI_SCALE", 0.05)
	_add_slider(grid, "fov", "SET_FOV", 1.0)
	_add_slider(grid, "day_length", "SET_DAY_LENGTH", 1.0)
	_add_slider(grid, "mouse_sensitivity", "SET_MOUSE", 0.05)
	_add_check(grid, "invert_y", "SET_INVERT_Y")
	_add_check(grid, "tutorial", "SET_TUTORIAL")

	_button(box, "MENU_DEFAULTS", reset_defaults)
	back_buttons["settings"] = _button(box, "MENU_BACK", show_page.bind("main"))


func _build_keys() -> void:
	var box := _new_page("keys", "MENU_KEYS")
	var grid := _scroll_grid(box)
	for action: String in _settings.bindings.actions():
		var button := Button.new()
		button.custom_minimum_size = Vector2(360, 40)
		button.pressed.connect(start_capture.bind(action))
		_key_buttons[action] = button
		_row(grid, "ACTION_" + action, button)
	_button(box, "MENU_DEFAULTS", reset_defaults)
	back_buttons["keys"] = _button(box, "MENU_BACK", show_page.bind("main"))


func _build_slots(name: String, title: String) -> void:
	var box := _new_page(name, title)
	_slot_grids[name] = _scroll_grid(box)
	back_buttons[name] = _button(box, "MENU_BACK", show_page.bind("main"))


func _refresh_slots() -> void:
	if not _slot_grids.has(page):
		return
	var grid: GridContainer = _slot_grids[page]
	# aufgeräumt wird erst später: ein knopf kann gerade selbst gedrückt worden sein
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	slot_buttons = {}
	var slots: Array[String] = ["quick"]
	for i in range(1, SaveGame.MANUAL_SLOTS + 1):
		slots.append("slot%d" % i)
	if page == "load":
		for i in range(1, SaveGame.AUTO_SLOTS + 1):
			slots.append("auto%d" % i)
	for slot in slots:
		var info := SaveGame.describe(save_folder, slot)
		var button := Button.new()
		button.custom_minimum_size = Vector2(520, 40)
		button.text = tr("SLOT_EMPTY") if info.is_empty() else _describe(info)
		button.disabled = page == "load" and info.is_empty()
		var request := save_requested if page == "save" else load_requested
		button.pressed.connect(func() -> void: request.emit(slot))
		slot_buttons[slot] = button
		_row(grid, _slot_name(slot), button)


func _slot_name(slot: String) -> String:
	if slot == "quick":
		return tr("SLOT_QUICK")
	if slot.begins_with("auto"):
		return tr("SLOT_AUTO").format({"n": slot.trim_prefix("auto")})
	return tr("SLOT_MANUAL").format({"n": slot.trim_prefix("slot")})


func _describe(info: Dictionary) -> String:
	var calendar := GameClock.load_default()
	var clock := GameClock.new(calendar.data)
	clock.total_minutes = info.clock
	return tr("SLOT_INFO").format({"season": tr("SEASON_" + clock.season_id()), "day": clock.day_of_season(), "year": clock.year(), "time": "%02d:%02d" % [clock.hour(), clock.minute()], "money": Economy.text(info.money)})


func _add_control(grid: GridContainer, name: String, text: String, control: Control) -> void:
	control.custom_minimum_size = Vector2(360, 40)
	controls[name] = control
	_row(grid, text, control)


func _add_check(grid: GridContainer, name: String, text: String) -> void:
	var check := CheckButton.new()
	check.toggled.connect(func(on: bool) -> void: _change(name, on))
	_add_control(grid, name, text, check)


func _add_slider(grid: GridContainer, name: String, text: String, step: float) -> void:
	var slider := HSlider.new()
	slider.min_value = Settings.RANGES[name][1]
	slider.max_value = Settings.RANGES[name][2]
	slider.step = step
	var row := HBoxContainer.new()
	slider.custom_minimum_size = Vector2(270, 40)
	row.add_child(slider)
	var value := Label.new()
	value.name = "Value"
	value.custom_minimum_size = Vector2(80, 0)
	row.add_child(value)
	controls[name] = slider
	_row(grid, text, row)
	if name == "ui_scale":
		# erst beim loslassen anwenden, sonst springt der regler unter der maus weg
		var dragging := [false]
		slider.drag_started.connect(func() -> void: dragging[0] = true)
		slider.drag_ended.connect(func(_changed: bool) -> void:
			dragging[0] = false
			_change(name, slider.value))
		slider.value_changed.connect(func(v: float) -> void:
			value.text = _format_value(name, v)
			if not dragging[0]:
				_change(name, v))
	else:
		slider.value_changed.connect(func(v: float) -> void: _change(name, v))


func _change(name: String, value: Variant) -> void:
	if _refreshing:
		return
	_settings.set(name, int(value) if name == "day_length" else value)
	if name in Settings.RANGES:
		_show_value(name)
	settings_changed.emit()


func _show_value(name: String) -> void:
	var slider: HSlider = controls[name]
	(slider.get_parent().get_node("Value") as Label).text = _format_value(name, slider.value)


func _format_value(name: String, value: float) -> String:
	if name == "render_scale" or name == "ui_scale" or name == "view_distance":
		return "%d %%" % roundi(value * 100.0)
	if name == "mouse_sensitivity":
		return "%.2f" % value
	return str(roundi(value))
