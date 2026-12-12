extends "res://tests/test_case.gd"

const DataLoader = preload("res://core/data_loader.gd")
const SCHEMA := {"name": TYPE_STRING, "speed": TYPE_FLOAT}


func _write(text: String) -> String:
	var path := "user://loader_test.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return path


func test_valid_file_has_no_errors() -> void:
	var result: Dictionary = DataLoader.load_dict(_write('{"name": "a", "speed": 2}'), SCHEMA)
	eq(result.errors.size(), 0, "fehler:")
	eq(result.data.speed, 2.0, "speed:")


func test_missing_file_is_reported() -> void:
	var result: Dictionary = DataLoader.load_dict("user://gibt_es_nicht.json", SCHEMA)
	ok(result.errors.size() == 1 and "gibt_es_nicht.json" in result.errors[0], "datei nicht genannt")


func test_broken_json_is_reported() -> void:
	var result: Dictionary = DataLoader.load_dict(_write('{"name": '), SCHEMA)
	ok(result.errors.size() == 1 and "loader_test.json" in result.errors[0], "kaputtes json nicht gemeldet")


func test_missing_field_is_named() -> void:
	var result: Dictionary = DataLoader.load_dict(_write('{"name": "a"}'), SCHEMA)
	ok(result.errors.size() == 1 and "speed" in result.errors[0], "feld nicht genannt")


func test_wrong_type_is_named() -> void:
	var result: Dictionary = DataLoader.load_dict(_write('{"name": 5, "speed": 1}'), SCHEMA)
	ok(result.errors.size() == 1 and "name" in result.errors[0], "typfehler nicht genannt")
