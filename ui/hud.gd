extends CanvasLayer
## anzeigen im spiel: uhr, ausdauer, fadenkreuz, hinweis.

const GameClock = preload("res://sim/game_clock.gd")

var stamina_bar := ProgressBar.new()

var _clock_label := Label.new()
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
	_place(root, _hint_label, Control.PRESET_BOTTOM_LEFT, Vector2(24, -52))
	_hint_label.modulate.a = 0.7
	_place(root, _fast_label, Control.PRESET_TOP_LEFT, Vector2(24, 56))
	_fast_label.text = "HUD_FAST_TIME"
	_fast_label.visible = false

	crosshair.color = Color(1, 1, 1, 0.8)
	crosshair.size = Vector2(4, 4)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(root, crosshair, Control.PRESET_CENTER, Vector2(-2, -2))

	stamina_bar.show_percentage = false
	stamina_bar.custom_minimum_size = Vector2(320, 14)
	stamina_bar.size = Vector2(320, 14)
	stamina_bar.add_theme_stylebox_override("fill", _bar_style)
	stamina_bar.visible = false
	_place(root, stamina_bar, Control.PRESET_CENTER_BOTTOM, Vector2(-160, -80))

	_centered(root, _interact_label, 0.5, 60.0)
	_centered(root, _message_label, 0.3, 0.0)
	_centered(root, _carry_label, 1.0, -130.0)
	_place(root, _needs_label, Control.PRESET_TOP_LEFT, Vector2(24, 92))
	_needs_label.add_theme_color_override("font_color", Color(1.0, 0.7, 0.4))
	_progress.show_percentage = false
	_progress.custom_minimum_size = Vector2(240, 10)
	_progress.visible = false
	_place(root, _progress, Control.PRESET_CENTER, Vector2(-120, 108))


func _process(delta: float) -> void:
	_message_left -= delta
	_message_label.visible = _message_left > 0.0


## zeile unter dem fadenkreuz.
func show_hint(text: String) -> void:
	_interact_label.text = text


func hint_text() -> String:
	return _interact_label.text


func message_text() -> String:
	return _message_label.text


## fortschritt 0–1; unter 0 ausblenden.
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


func show_clock(clock: GameClock, fast: bool) -> void:
	_clock_label.text = clock_text(clock)
	_fast_label.visible = fast


func show_stamina(value: float, maximum: float, exhausted: bool) -> void:
	stamina_bar.max_value = maximum
	stamina_bar.value = value
	stamina_bar.visible = value < maximum - 0.01
	_bar_style.bg_color = Color(0.85, 0.3, 0.2) if exhausted else Color(0.92, 0.78, 0.35)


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
