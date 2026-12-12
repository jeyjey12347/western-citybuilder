extends CanvasLayer
## anzeigen im spiel: uhr, ausdauer, fadenkreuz, hinweis.

const GameClock = preload("res://sim/game_clock.gd")

var stamina_bar := ProgressBar.new()

var _clock_label := Label.new()
var _hint_label := Label.new()
var _fast_label := Label.new()
var _bar_style := StyleBoxFlat.new()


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

	var dot := ColorRect.new()
	dot.color = Color(1, 1, 1, 0.8)
	dot.size = Vector2(4, 4)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(root, dot, Control.PRESET_CENTER, Vector2(-2, -2))

	stamina_bar.show_percentage = false
	stamina_bar.custom_minimum_size = Vector2(320, 14)
	stamina_bar.size = Vector2(320, 14)
	stamina_bar.add_theme_stylebox_override("fill", _bar_style)
	stamina_bar.visible = false
	_place(root, stamina_bar, Control.PRESET_CENTER_BOTTOM, Vector2(-160, -80))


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
