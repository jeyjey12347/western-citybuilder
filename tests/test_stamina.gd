extends "res://tests/test_case.gd"

const Stamina = preload("res://sim/stamina.gd")
const Movement = preload("res://sim/movement_config.gd")


func _new() -> Stamina:
	return Stamina.new(Movement.load_default().data)


func _run_seconds(stamina: Stamina, seconds: float, gait: String, moving: bool = true) -> String:
	var result := ""
	for i in int(seconds * 60.0):
		result = stamina.tick(1.0 / 60.0, gait, moving)
	return result


func test_data_matches_design_speeds() -> void:
	var cfg: Dictionary = Movement.load_default().data
	eq(cfg.gaits.gehen.speed, 1.4, "gehen")
	eq(cfg.gaits.joggen.speed, 3.0, "joggen")
	eq(cfg.gaits.sprinten.speed, 6.0, "sprinten")


func test_starts_full() -> void:
	eq(_new().value, 100.0, "start")


func test_sprint_lasts_twenty_seconds() -> void:
	var s := _new()
	eq(_run_seconds(s, 19.0, "sprinten"), "sprinten", "nach 19 s")
	eq(_run_seconds(s, 2.0, "sprinten"), "gehen", "nach 21 s")


func test_jog_lasts_two_hundred_seconds() -> void:
	var s := _new()
	_run_seconds(s, 100.0, "joggen")
	near(s.value, 50.0, 0.5, "nach 100 s joggen")


func test_exhausted_until_twenty_five() -> void:
	var s := _new()
	_run_seconds(s, 21.0, "sprinten")
	ok(s.exhausted, "nicht erschöpft")
	_run_seconds(s, 8.0, "sprinten")
	eq(_run_seconds(s, 0.1, "sprinten"), "gehen", "unter 25 nur gehen")
	_run_seconds(s, 6.0, "gehen")
	ok(not s.exhausted, "über 25 wieder erholt")
	eq(_run_seconds(s, 0.1, "sprinten"), "sprinten", "sprint wieder möglich")


func test_no_cost_when_key_held_but_not_moving() -> void:
	var s := _new()
	_run_seconds(s, 10.0, "sprinten")
	var before := s.value
	eq(_run_seconds(s, 1.0, "sprinten", false), "stehen", "stehen")
	near(s.value, before + 5.0, 0.2, "erholung im stehen")


func test_never_leaves_range() -> void:
	var s := _new()
	_run_seconds(s, 60.0, "stehen", false)
	eq(s.value, 100.0, "oben begrenzt")
	_run_seconds(s, 25.0, "sprinten")
	ok(s.value >= 0.0, "unten begrenzt")
