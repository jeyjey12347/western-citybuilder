extends RefCounted
## kleine symbole für werkzeuge und waffen, mit linien und flächen gezeichnet (platzhalter, keine bilder).

const WOOD := Color(0.55, 0.37, 0.2)
const DARK_WOOD := Color(0.4, 0.26, 0.14)
const STEEL := Color(0.72, 0.74, 0.78)
const BRASS := Color(0.75, 0.58, 0.26)
const DARK_STEEL := Color(0.3, 0.32, 0.37)

const StateView = preload("res://world/state_view.gd")
## symbole, die von hand gezeichnet sind; alle anderen waren sind farbige kästchen mit kurzem namen
const DRAWN := ["axt", "hammer", "saege", "schaufel", "spitzhacke", "gewehr", "repetiergewehr", "revolver", "patronenrevolver"]


## der übersetzungsschlüssel für den namen: werkzeuge heißen TOOL_…, alles andere GOOD_….
static func name_key(id: String, tools: Array) -> String:
	return ("TOOL_" if id in tools else "GOOD_") + id


## zeichnet das symbol in `rect` auf das canvas-element.
static func paint(canvas: CanvasItem, rect: Rect2, id: String) -> void:
	var s := rect.size.x
	var o := rect.position
	match id:
		"axt":
			canvas.draw_line(o + Vector2(0.28, 0.9) * s, o + Vector2(0.66, 0.2) * s, WOOD, s * 0.09)
			canvas.draw_colored_polygon(PackedVector2Array([o + Vector2(0.5, 0.12) * s, o + Vector2(0.9, 0.04) * s, o + Vector2(0.84, 0.46) * s, o + Vector2(0.62, 0.32) * s]), STEEL)
		"hammer":
			canvas.draw_line(o + Vector2(0.3, 0.92) * s, o + Vector2(0.62, 0.3) * s, WOOD, s * 0.09)
			canvas.draw_colored_polygon(PackedVector2Array([o + Vector2(0.38, 0.1) * s, o + Vector2(0.86, 0.2) * s, o + Vector2(0.8, 0.42) * s, o + Vector2(0.32, 0.32) * s]), STEEL)
		"saege":
			canvas.draw_colored_polygon(PackedVector2Array([o + Vector2(0.06, 0.34) * s, o + Vector2(0.94, 0.4) * s, o + Vector2(0.94, 0.62) * s, o + Vector2(0.06, 0.58) * s]), STEEL)
			for i in 9:
				var x := 0.1 + 0.095 * i
				canvas.draw_line(o + Vector2(x, 0.6) * s, o + Vector2(x + 0.04, 0.7) * s, DARK_STEEL, s * 0.03)
			canvas.draw_rect(Rect2(o + Vector2(0.0, 0.3) * s, Vector2(0.14, 0.34) * s), DARK_WOOD)
		"schaufel":
			canvas.draw_line(o + Vector2(0.62, 0.06) * s, o + Vector2(0.44, 0.58) * s, WOOD, s * 0.09)
			canvas.draw_colored_polygon(PackedVector2Array([o + Vector2(0.3, 0.56) * s, o + Vector2(0.58, 0.64) * s, o + Vector2(0.5, 0.94) * s, o + Vector2(0.34, 0.9) * s]), STEEL)
		"spitzhacke":
			canvas.draw_line(o + Vector2(0.3, 0.94) * s, o + Vector2(0.62, 0.2) * s, WOOD, s * 0.09)
			canvas.draw_colored_polygon(PackedVector2Array([o + Vector2(0.08, 0.34) * s, o + Vector2(0.52, 0.12) * s, o + Vector2(0.94, 0.3) * s, o + Vector2(0.52, 0.22) * s]), STEEL)
		"gewehr":
			canvas.draw_colored_polygon(PackedVector2Array([o + Vector2(0.06, 0.9) * s, o + Vector2(0.2, 0.96) * s, o + Vector2(0.5, 0.66) * s, o + Vector2(0.4, 0.56) * s]), WOOD)
			canvas.draw_line(o + Vector2(0.4, 0.62) * s, o + Vector2(0.94, 0.1) * s, DARK_STEEL, s * 0.07)
			canvas.draw_line(o + Vector2(0.55, 0.5) * s, o + Vector2(0.8, 0.28) * s, WOOD, s * 0.09)
		"repetiergewehr":
			canvas.draw_colored_polygon(PackedVector2Array([o + Vector2(0.06, 0.9) * s, o + Vector2(0.2, 0.96) * s, o + Vector2(0.44, 0.72) * s, o + Vector2(0.34, 0.62) * s]), WOOD)
			canvas.draw_line(o + Vector2(0.36, 0.68) * s, o + Vector2(0.54, 0.5) * s, BRASS, s * 0.14)
			canvas.draw_line(o + Vector2(0.5, 0.52) * s, o + Vector2(0.94, 0.1) * s, DARK_STEEL, s * 0.09)
		"revolver", "patronenrevolver":
			canvas.draw_colored_polygon(PackedVector2Array([o + Vector2(0.12, 0.5) * s, o + Vector2(0.3, 0.46) * s, o + Vector2(0.26, 0.88) * s, o + Vector2(0.08, 0.84) * s]), WOOD if id == "revolver" else DARK_WOOD)
			canvas.draw_rect(Rect2(o + Vector2(0.18, 0.3) * s, Vector2(0.28, 0.2) * s), DARK_STEEL)
			canvas.draw_circle(o + Vector2(0.4, 0.4) * s, s * 0.1, STEEL)
			canvas.draw_line(o + Vector2(0.44, 0.36) * s, o + Vector2(0.94, 0.36) * s, DARK_STEEL, s * 0.08)
		"":
			pass
		_:
			var color: Color = StateView.GOOD_COLORS.get(id, Color(0.5, 0.5, 0.55))
			canvas.draw_rect(Rect2(o + Vector2(0.08, 0.08) * s, Vector2(0.84, 0.84) * s), color)
			canvas.draw_rect(Rect2(o + Vector2(0.08, 0.08) * s, Vector2(0.84, 0.84) * s), color.darkened(0.45), false, 2.0)
