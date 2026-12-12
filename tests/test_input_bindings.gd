extends "res://tests/test_case.gd"

const Bindings = preload("res://core/input_bindings.gd")


func test_defaults_match_design() -> void:
	var b := Bindings.new()
	eq(b.get_code("move_forward"), "key:%d" % KEY_W, "vor")
	eq(b.get_code("jog"), "key:%d" % KEY_SHIFT, "joggen")
	ok(not "sprint" in b.actions(), "sprinten hat keine eigene taste mehr")
	eq(b.get_code("jump"), "key:%d" % KEY_SPACE, "springen")
	eq(b.get_code("crouch"), "key:%d" % KEY_CTRL, "ducken")


func test_rebinding_to_used_key_swaps() -> void:
	var b := Bindings.new()
	b.rebind("jog", "key:%d" % KEY_W)
	eq(b.get_code("jog"), "key:%d" % KEY_W, "joggen neu")
	eq(b.get_code("move_forward"), "key:%d" % KEY_SHIFT, "vor getauscht")


func test_apply_fills_input_map() -> void:
	var b := Bindings.new()
	b.rebind("jump", "mouse:%d" % MOUSE_BUTTON_RIGHT)
	b.apply()
	var events := InputMap.action_get_events("jump")
	eq(events.size(), 1, "ein ereignis")
	ok(events[0] is InputEventMouseButton, "maustaste erwartet")
	Bindings.new().apply()


func test_import_ignores_garbage() -> void:
	var b := Bindings.new()
	b.import_codes({"jump": "unsinn", "gibt_es_nicht": "key:65", "crouch": "key:%d" % KEY_F, "jog": 7})
	eq(b.get_code("jump"), "key:%d" % KEY_SPACE, "unsinn ignoriert")
	eq(b.get_code("crouch"), "key:%d" % KEY_F, "gültiges übernommen")
	eq(b.get_code("jog"), "key:%d" % KEY_SHIFT, "falscher typ ignoriert")


func test_every_action_has_a_text_and_label() -> void:
	var b := Bindings.new()
	for action: String in b.actions():
		ok(b.label(action) != "", "keine tastenbeschriftung für " + action)


func test_code_from_event() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	eq(Bindings.code_from_event(key), "key:%d" % KEY_F, "taste")
	eq(Bindings.code_from_event(InputEventMouseMotion.new()), "", "mausbewegung zählt nicht")


func test_labels_are_german() -> void:
	var b := Bindings.new()
	eq([b.label("jog"), b.label("jump"), b.label("crouch"), b.label("pause")], ["Umschalt", "Leertaste", "Strg", "Esc"], "beschriftung")


func test_pause_never_lands_on_a_mouse_button() -> void:
	var b := Bindings.new()
	b.rebind("pause", "mouse:%d" % MOUSE_BUTTON_LEFT)
	eq(b.get_code("pause"), "key:%d" % KEY_ESCAPE, "direkt")
	b.rebind("jump", "mouse:%d" % MOUSE_BUTTON_RIGHT)
	b.rebind("pause", "key:%d" % KEY_P)
	b.rebind("jump", "key:%d" % KEY_P)
	eq([b.get_code("pause"), b.get_code("jump")], ["key:%d" % KEY_P, "mouse:%d" % MOUSE_BUTTON_RIGHT], "über tausch")
