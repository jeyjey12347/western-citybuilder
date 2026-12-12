extends "res://tests/test_case.gd"

const ShiftGait = preload("res://sim/shift_gait.gd")


func _run(shift: ShiftGait, seconds: float, pressed: bool) -> String:
	var gait := ""
	for i in roundi(seconds * 60.0):
		gait = shift.tick(1.0 / 60.0, pressed)
	return gait


func test_not_pressed_walks() -> void:
	eq(_run(ShiftGait.new(0.35), 1.0, false), "gehen", "ohne taste")


func test_holding_jogs() -> void:
	eq(_run(ShiftGait.new(0.35), 3.0, true), "joggen", "halten")


func test_double_tap_and_hold_sprints() -> void:
	var s := ShiftGait.new(0.35)
	_run(s, 0.1, true)
	_run(s, 0.15, false)
	eq(_run(s, 3.0, true), "sprinten", "zweimal")


func test_slow_second_press_only_jogs() -> void:
	var s := ShiftGait.new(0.35)
	_run(s, 0.1, true)
	_run(s, 0.6, false)
	eq(_run(s, 1.0, true), "joggen", "zu spät")


func test_releasing_ends_the_sprint() -> void:
	var s := ShiftGait.new(0.35)
	_run(s, 0.1, true)
	_run(s, 0.1, false)
	_run(s, 1.0, true)
	eq(_run(s, 0.5, false), "gehen", "losgelassen")
	eq(_run(s, 1.0, true), "joggen", "danach einmal")
