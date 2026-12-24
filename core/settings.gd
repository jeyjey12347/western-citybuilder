extends RefCounted
## einstellungen mit prüfung. ungültige werte bleiben beim standard.

const Bindings = preload("res://core/input_bindings.gd")

const PATH := "user://settings.cfg"
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const FPS_LIMITS: Array[int] = [60, 75, 100, 120, 0]
## name -> [abschnitt, kleinster wert, grösster wert]
const RANGES := {
	"render_scale": ["grafik", 0.5, 1.0],
	"view_distance": ["grafik", 0.5, 4.0],
	"ui_scale": ["grafik", 0.75, 1.5],
	"fov": ["grafik", 60.0, 100.0],
	"mouse_sensitivity": ["steuerung", 0.2, 3.0],
	"day_length": ["spiel", 12, 60],
}
const FLAGS := {
	"fullscreen": "grafik",
	"vsync": "grafik",
	"shadows": "grafik",
	"ground_detail": "grafik",
	"invert_y": "steuerung",
	"tutorial": "spiel",
}

var resolution := Vector2i(1920, 1080)
var fullscreen := true
var render_scale := 1.0
## faktor auf die sichtweite von pflanzen, figuren und schatten
var view_distance := 1.5
var fps_limit := 120
var vsync := false
var shadows := true
## texturen auf boden und bergen; aus = nur farben
var ground_detail := true
var ui_scale := 1.0
var fov := 75.0
var mouse_sensitivity := 1.0
var invert_y := false
## kurze ziele am anfang (design 9.13); aus = keine hinweise
var tutorial := true
var day_length := 24
var bindings := Bindings.new()


## beim allerersten start: die grösste angebotene auflösung, die zum bildschirm passt (höchstens 1440p).
static func first_run_resolution(screen: Vector2i) -> Vector2i:
	if screen.x <= 0 or screen.y <= 0:
		return Vector2i(1920, 1080)
	var best := RESOLUTIONS[0]
	for size in RESOLUTIONS:
		if size.x <= screen.x and size.y <= screen.y and size.y <= 1440:
			best = size
	return best


## setzt grafik, steuerung und spiel zurück; die tasten bleiben.
func reset_values() -> void:
	var fresh: RefCounted = get_script().new()
	for name: String in ["resolution", "fps_limit"] + RANGES.keys() + FLAGS.keys():
		set(name, fresh.get(name))


func load_from(path: String = PATH) -> void:
	var file := ConfigFile.new()
	if not FileAccess.file_exists(path) or file.load(path) != OK:
		return
	var wanted_resolution: Variant = file.get_value("grafik", "resolution", resolution)
	if wanted_resolution is Vector2i and wanted_resolution in RESOLUTIONS:
		resolution = wanted_resolution
	var wanted_limit: Variant = file.get_value("grafik", "fps_limit", fps_limit)
	if wanted_limit is int and wanted_limit in FPS_LIMITS:
		fps_limit = wanted_limit
	for name: String in RANGES:
		var range_info: Array = RANGES[name]
		var value: Variant = file.get_value(range_info[0], name, get(name))
		if value is int or value is float:
			set(name, clamp(value, range_info[1], range_info[2]) if name != "render_scale" or value <= 1.0 else get(name))
	for name: String in FLAGS:
		var value: Variant = file.get_value(FLAGS[name], name, get(name))
		if value is bool:
			set(name, value)
	if file.has_section("tasten"):
		var codes := {}
		for action in file.get_section_keys("tasten"):
			codes[action] = file.get_value("tasten", action)
		bindings.import_codes(codes)


func save_to(path: String = PATH) -> Error:
	var file := ConfigFile.new()
	file.set_value("grafik", "resolution", resolution)
	file.set_value("grafik", "fps_limit", fps_limit)
	for name: String in RANGES:
		file.set_value(RANGES[name][0], name, get(name))
	for name: String in FLAGS:
		file.set_value(FLAGS[name], name, get(name))
	var codes := bindings.export_codes()
	for action: String in codes:
		file.set_value("tasten", action, codes[action])
	return file.save(path)
