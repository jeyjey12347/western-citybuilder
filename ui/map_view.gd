extends Control
## die karte des tals: gezeichnet wie um 1865, sichtbar nur, was erkundet ist. mausrad zoomt, ziehen verschiebt,
## ein klick auf einen ort wählt ihn als reiseziel.

signal chosen(id: String)

const Survey = preload("res://sim/survey.gd")
const Journey = preload("res://sim/journey.gd")

const MAX_ZOOM := 12.0
const START_ZOOM := 2.0
const CLICK := 22.0
const INK := Color(0.17, 0.12, 0.08)
const RED := Color(0.62, 0.12, 0.08)
const PAPER := Color(0.93, 0.87, 0.73, 0.85)
const SHADER := """
shader_type canvas_item;

uniform sampler2D drawn : source_color, filter_linear_mipmap;
uniform sampler2D blank : source_color, filter_linear_mipmap;
uniform sampler2D seen : filter_linear;
uniform vec2 corner = vec2(0.0);
uniform float part = 1.0;
// lage des rasters auf dem blatt
uniform float margin = 0.037;

float grain(vec2 p) {
	return fract(sin(dot(floor(p), vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 at = corner + UV * part;
	vec2 cell = (at - margin) / (1.0 - 2.0 * margin);
	float known = texture(seen, clamp(cell, 0.0, 1.0)).r;
	// der rand des erkundeten läuft aus wie eine angefangene zeichnung
	known = smoothstep(0.3, 0.75, known + (grain(at * 700.0) - 0.5) * 0.12);
	COLOR = mix(texture(blank, at), texture(drawn, at), known);
}
"""

var zoom := 1.0
## mitte des ausschnitts in weltkoordinaten
var middle := Vector2.ZERO
var selected := ""

var _state: RefCounted
## fn() -> {"at": Vector2, "yaw": float}
var _player: Callable
var _sheet := TextureRect.new()
var _marks := Control.new()
var _material := ShaderMaterial.new()
var _seen: ImageTexture
var _seen_version := -1
var _dragged := 0.0
var _held := false
var _names: Dictionary = {}
var _font: Font


func setup(state: RefCounted, player: Callable) -> void:
	_state = state
	_player = player
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shader := Shader.new()
	shader.code = SHADER
	_material.shader = shader
	var drawn: Texture2D = load("res://assets/map/tal.webp")
	_material.set_shader_parameter("drawn", drawn)
	_material.set_shader_parameter("blank", load("res://assets/map/papier.webp"))
	_material.set_shader_parameter("margin", (Survey.MAP_HALF - Survey.WORLD_HALF) / (2.0 * Survey.MAP_HALF))
	_sheet.texture = drawn
	_sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sheet.material = _material
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	var slanted := FontVariation.new()
	slanted.base_font = ThemeDB.fallback_font
	slanted.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.18, 1.0), Vector2.ZERO)
	_font = slanted
	resized.connect(refresh)
	refresh()


## ort auf dem blatt -> ort im fenster, und zurück.
func to_screen(world: Vector2) -> Vector2:
	return size / 2.0 + (world - middle) * _scale()


func to_world(screen: Vector2) -> Vector2:
	return middle + (screen - size / 2.0) / _scale()


func _scale() -> float:
	return maxf(size.x, 1.0) * zoom / (2.0 * Survey.MAP_HALF)


## zoomt so, dass der punkt unter dem zeiger stehen bleibt.
func zoom_at(screen: Vector2, factor: float) -> void:
	var before := to_world(screen)
	zoom = clampf(zoom * factor, 1.0, MAX_ZOOM)
	middle += before - to_world(screen)
	refresh()


func look_at_world(world: Vector2, new_zoom: float) -> void:
	zoom = clampf(new_zoom, 1.0, MAX_ZOOM)
	middle = world
	refresh()


func choose(id: String) -> void:
	selected = id
	_bring_into_view(id)
	_marks.queue_redraw()
	chosen.emit(id)


## liegt das ziel außerhalb des ausschnitts, zeigt die karte dich und das ziel zusammen.
func _bring_into_view(id: String) -> void:
	var goal := Journey.goal(_state, id)
	if goal.is_empty() or Rect2(Vector2.ZERO, size).grow(-30.0).has_point(to_screen(goal.at)):
		return
	var me: Vector2 = _player.call().at
	var gap: Vector2 = (goal.at - me).abs()
	look_at_world((goal.at + me) / 2.0, 2.0 * Survey.MAP_HALF / maxf(maxf(gap.x, gap.y) * 1.3, 1.0))


## name je ziel, kommt vom fenster (dort stehen die texte).
func set_names(names: Dictionary) -> void:
	_names = names
	_marks.queue_redraw()


func refresh() -> void:
	var limit := Survey.MAP_HALF * (1.0 - 1.0 / zoom)
	middle = middle.clamp(Vector2(-limit, -limit), Vector2(limit, limit))
	_material.set_shader_parameter("part", 1.0 / zoom)
	_material.set_shader_parameter("corner", (middle / Survey.MAP_HALF + Vector2.ONE) / 2.0 - Vector2.ONE / (2.0 * zoom))
	if _seen_version != _state.survey.version:
		_seen_version = _state.survey.version
		var pixels := PackedByteArray()
		pixels.resize(_state.survey.seen.size())
		for i in pixels.size():
			pixels[i] = _state.survey.seen[i] * 255
		_seen = ImageTexture.create_from_image(Image.create_from_data(Survey.SIDE, Survey.SIDE, false, Image.FORMAT_L8, pixels))
		_material.set_shader_parameter("seen", _seen)
	_marks.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		match button.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if button.pressed:
					zoom_at(button.position, 1.25 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8)
				accept_event()
			MOUSE_BUTTON_LEFT:
				if button.pressed:
					_dragged = 0.0
				elif _dragged < 6.0:
					_click(button.position)
				_held = button.pressed
				accept_event()
	elif event is InputEventMouseMotion and _held:
		var motion := event as InputEventMouseMotion
		_dragged += motion.relative.length()
		middle -= motion.relative / _scale()
		refresh()
		accept_event()


func _click(at: Vector2) -> void:
	var best := ""
	var gap := CLICK
	for goal: Dictionary in Journey.goals(_state):
		var far := to_screen(goal.at).distance_to(at)
		if far < gap:
			gap = far
			best = goal.id
	if best != "":
		choose(best)


func _draw_marks() -> void:
	# gebäude als kleine grundrisse, wie auf alten stadtplänen
	for site: RefCounted in _state.sites.values():
		var extent: Array = _state.catalog.buildings[site.building].size
		var half := Vector2(extent[0], extent[1]) / 2.0 * _scale()
		var outline: bool = not site.field.is_empty() or not site.herd.is_empty() or not site.complete()
		half = half.max(Vector2(1.2, 1.2))
		_marks.draw_set_transform(to_screen(site.position), -site.yaw)
		_marks.draw_rect(Rect2(-half, half * 2.0), INK, not outline, 1.0 if outline else -1.0)
	_marks.draw_set_transform(Vector2.ZERO)
	for goal: Dictionary in Journey.goals(_state):
		var at := to_screen(goal.at)
		var color := RED if goal.id == selected else INK
		_marks.draw_circle(at, 7.0, PAPER)
		_marks.draw_arc(at, 7.0, 0.0, TAU, 24, color, 2.0, true)
		_marks.draw_circle(at, 2.5, color)
		_label(at + Vector2(12.0, 6.0), _names.get(goal.id, ""), color)
	var horse := to_screen(_state.horse.position)
	var me: Dictionary = _player.call()
	var here := to_screen(me.at)
	if horse.distance_to(here) > 14.0:
		_marks.draw_circle(horse, 4.0, Color(0.42, 0.26, 0.12))
		_label(horse + Vector2(7.0, 5.0), _names.get("horse", ""), Color(0.42, 0.26, 0.12))
	# du: ein roter pfeil in blickrichtung
	_marks.draw_set_transform(here, -float(me.yaw))
	_marks.draw_colored_polygon(PackedVector2Array([Vector2(0, -15), Vector2(9, 10), Vector2(0, 5), Vector2(-9, 10)]), PAPER)
	_marks.draw_colored_polygon(PackedVector2Array([Vector2(0, -12), Vector2(7, 8), Vector2(0, 4), Vector2(-7, 8)]), RED)
	_marks.draw_set_transform(Vector2.ZERO)


func _label(at: Vector2, text: String, color: Color) -> void:
	if text == "":
		return
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	# am rechten rand steht der name links vom punkt
	if at.x + width > size.x - 6.0:
		at.x -= width + 24.0
	_marks.draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 7, PAPER)
	_marks.draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, color)
