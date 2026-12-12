extends CanvasLayer
## leistungsanzeige (f3).

const SAMPLES := 600

var settings: RefCounted
## fn() -> zusätzliche zeile
var extra: Callable

var _label := Label.new()
var _times := PackedFloat32Array()
var _last_usec := 0
var _since_update := 0.0


## mittelwert des langsamsten anteils der bildzeiten.
static func worst_ms(times: PackedFloat32Array, share: float = 0.01) -> float:
	if times.is_empty():
		return 0.0
	var sorted := times.duplicate()
	sorted.sort()
	var count := maxi(1, ceili(sorted.size() * share))
	var total := 0.0
	for i in count:
		total += sorted[sorted.size() - 1 - i]
	return total / count


func _init() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_label.offset_left = -20
	_label.offset_right = -20
	_label.offset_top = 16
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override("outline_size", 6)
	add_child(_label)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("perf_overlay"):
		visible = not visible
		_times.clear()


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	if visible and _last_usec > 0:
		_times.append((now - _last_usec) / 1000.0)
		if _times.size() > SAMPLES:
			_times.remove_at(0)
	_last_usec = now
	_since_update += delta
	if not visible or _since_update < 0.25 or _times.is_empty():
		return
	_since_update = 0.0
	var total := 0.0
	for t in _times:
		total += t
	var mean := total / _times.size()
	var window := get_window()
	var limit: String = str(Engine.max_fps) if Engine.max_fps > 0 else tr("SET_UNLIMITED")
	_label.text = "\n".join([
		"FPS %d  ·  %.1f ms  ·  Langsamste 1 %%: %.1f ms" % [roundi(1000.0 / mean), mean, worst_ms(_times)],
		"Fenster %d×%d  ·  3D %d %%  ·  Grenze %s  ·  VSync %s" % [window.size.x, window.size.y, roundi(window.scaling_3d_scale * 100.0), limit, "an" if settings.vsync else "aus"],
		"Zeichenaufrufe %d  ·  Dreiecke %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)],
		RenderingServer.get_video_adapter_name(),
		extra.call() if extra.is_valid() else "",
	])
