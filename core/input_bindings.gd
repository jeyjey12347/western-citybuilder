extends RefCounted
## tastenbelegung. codes sind "key:<physische taste>" oder "mouse:<maustaste>".

const DEFAULTS := {
	"move_forward": "key:87",
	"move_back": "key:83",
	"move_left": "key:65",
	"move_right": "key:68",
	"jog": "key:4194325",
	"jump": "key:32",
	"crouch": "key:4194326",
	"interact": "key:69",
	"use": "mouse:1",
	"cancel": "mouse:2",
	"drop": "key:71",
	"horse": "key:72",
	"shoot": "key:70",
	"aim": "mouse:2",
	"reload": "key:82",
	"rotate": "key:82",
	"inventory": "key:73",
	"build": "key:66",
	"map": "key:77",
	"top_view": "key:4194306",
	"quicksave": "key:4194336",
	"quickload": "key:4194340",
	"perf_overlay": "key:4194334",
	"time_fast": "key:84",
	"pause": "key:4194305",
}

const GERMAN_NAMES := {
	KEY_SHIFT: "Umschalt",
	KEY_SPACE: "Leertaste",
	KEY_CTRL: "Strg",
	KEY_ESCAPE: "Esc",
	KEY_ENTER: "Eingabe",
	KEY_UP: "Pfeil oben",
	KEY_DOWN: "Pfeil unten",
	KEY_LEFT: "Pfeil links",
	KEY_RIGHT: "Pfeil rechts",
}

var _codes: Dictionary = DEFAULTS.duplicate()


func actions() -> Array:
	return DEFAULTS.keys()


func get_code(action: String) -> String:
	return _codes[action]


func rebind(action: String, code: String) -> void:
	if not _codes.has(action) or _event_from_code(code) == null:
		return
	var wanted := _codes.duplicate()
	for other: String in wanted:
		if other != action and wanted[other] == code:
			wanted[other] = _codes[action]
	wanted[action] = code
	# eine maustaste auf "pause" würde das menü unbedienbar machen
	if not wanted.pause.begins_with("mouse:"):
		_codes = wanted


func reset() -> void:
	_codes = DEFAULTS.duplicate()


func export_codes() -> Dictionary:
	return _codes.duplicate()


func import_codes(codes: Dictionary) -> void:
	for action: Variant in codes:
		if typeof(action) == TYPE_STRING and typeof(codes[action]) == TYPE_STRING:
			rebind(action, codes[action])


func apply() -> void:
	for action: String in _codes:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		InputMap.action_add_event(action, _event_from_code(_codes[action]))


func label(action: String) -> String:
	var parts: PackedStringArray = _codes[action].split(":")
	var number := int(parts[1])
	if parts[0] == "mouse":
		return "Maustaste %d" % number
	var key := number as Key
	if GERMAN_NAMES.has(key):
		return GERMAN_NAMES[key]
	if DisplayServer.get_name() != "headless":
		var local := DisplayServer.keyboard_get_label_from_physical(key)
		if local != KEY_NONE:
			key = local
	return OS.get_keycode_string(key)


static func code_from_event(event: InputEvent) -> String:
	if event is InputEventKey and event.pressed:
		var key: InputEventKey = event
		var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return "key:%d" % code if code != KEY_NONE else ""
	if event is InputEventMouseButton and event.pressed:
		return "mouse:%d" % (event as InputEventMouseButton).button_index
	return ""


static func _event_from_code(code: String) -> InputEvent:
	var parts := code.split(":")
	if parts.size() != 2 or not parts[1].is_valid_int() or int(parts[1]) <= 0:
		return null
	if parts[0] == "key":
		var key := InputEventKey.new()
		key.physical_keycode = int(parts[1]) as Key
		return key
	if parts[0] == "mouse":
		var button := InputEventMouseButton.new()
		button.button_index = int(parts[1]) as MouseButton
		return button
	return null
