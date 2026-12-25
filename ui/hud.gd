extends CanvasLayer
## anzeigen im spiel: uhr, ausdauer, fadenkreuz, hinweis.

const GameClock = preload("res://sim/game_clock.gd")
const Hotbar = preload("res://ui/hotbar.gd")
const Loadout = preload("res://sim/loadout.gd")
const HitMarker = preload("res://ui/hit_marker.gd")

var stamina_bar := ProgressBar.new()
## ausdauer des pferds, nur im sattel
var horse_bar := ProgressBar.new()
var _horse_style := StyleBoxFlat.new()

var _clock_label := Label.new()
var _compass_label := Label.new()
var _hint_label := Label.new()
var _fast_label := Label.new()
var _bar_style := StyleBoxFlat.new()
var _interact_label := Label.new()
var _progress := ProgressBar.new()
var _carry_label := Label.new()
var _message_label := Label.new()
var _message_left := 0.0
var _needs_label := Label.new()
var crosshair := ColorRect.new()
var hotbar := Hotbar.new()
var _marker := HitMarker.new()
var _ammo_label := Label.new()
var _item_label := Label.new()
var _item_label_left := 0.0
var _last_item := ""

var _tutorial_box := PanelContainer.new()
var _tutorial_title := Label.new()
var _tutorial_text := Label.new()


static func clock_text(clock: GameClock) -> String:
	return TranslationServer.translate("HUD_CLOCK").format({
		"season": TranslationServer.translate("SEASON_" + clock.season_id()),
		"day": clock.day_of_season(),
		"year": clock.year(),
		"time": "%02d:%02d" % [clock.hour(), clock.minute()],
	})


func _init() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_place(root, _clock_label, Control.PRESET_TOP_LEFT, Vector2(24, 20))
	_place(root, _compass_label, Control.PRESET_TOP_LEFT, Vector2(24, 54))
	_place(root, _hint_label, Control.PRESET_BOTTOM_LEFT, Vector2(24, -52))
	_hint_label.modulate.a = 0.7
	# auf schnee und nebel wäre weiße schrift sonst nicht zu lesen
	for label: Label in [_clock_label, _compass_label, _hint_label, _fast_label, _needs_label, _ammo_label]:
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		label.add_theme_constant_override("outline_size", 6)
	_place(root, _fast_label, Control.PRESET_TOP_LEFT, Vector2(24, 56))
	_fast_label.text = "HUD_FAST_TIME"
	_fast_label.visible = false

	crosshair.color = Color(1, 1, 1, 0.8)
	crosshair.size = Vector2(4, 4)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(root, crosshair, Control.PRESET_CENTER, Vector2(-2, -2))

	_place(root, _marker, Control.PRESET_CENTER, Vector2.ZERO)
	_place(root, _ammo_label, Control.PRESET_CENTER_BOTTOM, Vector2(296, -58))

	stamina_bar.show_percentage = false
	stamina_bar.custom_minimum_size = Vector2(320, 14)
	stamina_bar.size = Vector2(320, 14)
	stamina_bar.add_theme_stylebox_override("fill", _bar_style)
	stamina_bar.visible = false
	_place(root, stamina_bar, Control.PRESET_CENTER_BOTTOM, Vector2(-160, -138))
	horse_bar.show_percentage = false
	horse_bar.custom_minimum_size = Vector2(320, 14)
	horse_bar.size = Vector2(320, 14)
	horse_bar.add_theme_stylebox_override("fill", _horse_style)
	horse_bar.visible = false
	_place(root, horse_bar, Control.PRESET_CENTER_BOTTOM, Vector2(-160, -160))

	_centered(root, _interact_label, 0.5, 60.0)
	_centered(root, _message_label, 0.3, 0.0)
	_centered(root, _carry_label, 1.0, -180.0)
	_centered(root, _item_label, 1.0, -112.0)
	_item_label.add_theme_font_size_override("font_size", 20)
	_build_hotbar(root)
	_place(root, _needs_label, Control.PRESET_TOP_LEFT, Vector2(24, 92))
	_needs_label.add_theme_color_override("font_color", Color(1.0, 0.7, 0.4))
	_build_tutorial(root)
	_progress.show_percentage = false
	_progress.custom_minimum_size = Vector2(240, 10)
	_progress.visible = false
	_place(root, _progress, Control.PRESET_CENTER, Vector2(-120, 108))


## die leiste unten in der mitte, wie man es aus minecraft kennt.
func _build_hotbar(root: Control) -> void:
	root.add_child(hotbar)
	hotbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	var width := Loadout.HOTBAR * 58.0 + (Loadout.HOTBAR - 1) * 4.0
	hotbar.offset_left = -width / 2.0
	hotbar.offset_right = width / 2.0
	hotbar.offset_top = -74.0
	hotbar.offset_bottom = -16.0


## zeigt die leiste. nennt kurz den namen, wenn ein anderer gegenstand in die hand kommt.
func show_loadout(loadout: Loadout, tools: Array, condition: Callable, amount_at: Callable = Callable()) -> void:
	hotbar.show_loadout(loadout, tools, condition, amount_at)
	var held := hotbar.selected_name()
	if held != _last_item:
		_last_item = held
		_item_label.text = held
		_item_label_left = 2.0


## kasten oben rechts mit dem aktuellen ziel des tutorials.
func _build_tutorial(root: Control) -> void:
	root.add_child(_tutorial_box)
	_tutorial_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_tutorial_box.offset_left = -480.0
	_tutorial_box.offset_right = -24.0
	_tutorial_box.offset_top = 20.0
	_tutorial_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.06, 0.04, 0.72)
	style.set_content_margin_all(14.0)
	style.set_corner_radius_all(6)
	_tutorial_box.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_box.add_child(column)
	_tutorial_title.add_theme_color_override("font_color", Color(0.95, 0.8, 0.4))
	_tutorial_title.add_theme_font_size_override("font_size", 20)
	_tutorial_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_text.custom_minimum_size = Vector2(420, 0)
	_tutorial_text.add_theme_font_size_override("font_size", 22)
	column.add_child(_tutorial_title)
	column.add_child(_tutorial_text)
	_tutorial_box.visible = false


## zeigt ein ziel; ein leerer text blendet den kasten aus.
func show_tutorial(title: String, text: String) -> void:
	_tutorial_box.visible = text != ""
	_tutorial_title.text = title
	_tutorial_text.text = text


func tutorial_text() -> String:
	return _tutorial_text.text if _tutorial_box.visible else ""


func _process(delta: float) -> void:
	_message_left -= delta
	_message_label.visible = _message_left > 0.0
	_item_label_left -= delta
	_item_label.visible = _item_label_left > 0.0 and _item_label.text != ""


## zeile unter dem fadenkreuz.
func show_hint(text: String) -> void:
	_interact_label.text = text


func hint_text() -> String:
	return _interact_label.text


func message_text() -> String:
	return _message_label.text


## fortschritt 0–1; unter 0 ausblenden.
## was in der waffe steckt und was noch in der tasche ist; "" ohne waffe in der hand.
func show_ammo(text: String) -> void:
	_ammo_label.text = text


func ammo_text() -> String:
	return _ammo_label.text


func show_hit(dead: bool) -> void:
	_marker.show_hit(dead)


func marker_visible() -> bool:
	return _marker.visible_now()


func show_progress(share: float) -> void:
	_progress.visible = share >= 0.0
	_progress.max_value = 1.0
	_progress.step = 0.001
	_progress.value = maxf(share, 0.0)


func show_needs(text: String) -> void:
	_needs_label.text = text


func show_carry(text: String) -> void:
	_carry_label.text = text


func message(text: String, seconds: float = 2.5) -> void:
	_message_label.text = text
	_message_left = seconds
	_message_label.visible = true


## zeile über die ganze breite, in einer höhe von 0 (oben) bis 1 (unten).
func _centered(parent: Control, label: Label, height: float, offset: float) -> void:
	parent.add_child(label)
	label.anchor_left = 0.0
	label.anchor_right = 1.0
	label.anchor_top = height
	label.anchor_bottom = height
	label.offset_top = offset
	label.offset_bottom = offset + 36.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_font_size_override("font_size", 26)


func set_hint(pause_key: String, perf_key: String) -> void:
	_hint_label.text = tr("HUD_HINT").format({"pause": pause_key, "perf": perf_key})


## draußen im tal: blickrichtung und weg zurück zum planwagen ("" = ausgeblendet).
func show_compass(text: String) -> void:
	_compass_label.text = text


func compass_text() -> String:
	return _compass_label.text


func show_clock(clock: GameClock, fast: bool, weather: String = "") -> void:
	_clock_label.text = clock_text(clock) + ("" if weather == "" else "   " + weather)
	_fast_label.visible = fast


func clock_line() -> String:
	return _clock_label.text


func show_stamina(value: float, maximum: float, exhausted: bool) -> void:
	stamina_bar.max_value = maximum
	stamina_bar.value = value
	stamina_bar.visible = value < maximum - 0.01
	_bar_style.bg_color = Color(0.85, 0.3, 0.2) if exhausted else Color(0.92, 0.78, 0.35)


## der balken des pferds steht im sattel immer da.
func show_horse(riding: bool, value: float = 0.0, maximum: float = 100.0, exhausted: bool = false) -> void:
	horse_bar.visible = riding
	horse_bar.max_value = maximum
	horse_bar.value = value
	_horse_style.bg_color = Color(0.85, 0.3, 0.2) if exhausted else Color(0.62, 0.42, 0.25)


func _place(parent: Control, child: Control, preset: Control.LayoutPreset, offset: Vector2) -> void:
	parent.add_child(child)
	child.set_anchors_preset(preset)
	child.position = Vector2.ZERO
	child.offset_left = offset.x
	child.offset_top = offset.y
	child.offset_right = offset.x + child.custom_minimum_size.x
	child.offset_bottom = offset.y + child.custom_minimum_size.y
	if child is ColorRect:
		child.offset_right = offset.x + 4.0
		child.offset_bottom = offset.y + 4.0
	if child is Label:
		child.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		child.add_theme_constant_override("outline_size", 6)
		child.add_theme_font_size_override("font_size", 26)
