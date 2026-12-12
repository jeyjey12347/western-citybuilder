extends RefCounted
## bewegungswerte aus data/movement.json.

const DataLoader = preload("res://core/data_loader.gd")
const PATH := "res://data/movement.json"
const SCHEMA := {
	"gaits": TYPE_DICTIONARY,
	"stamina_max": TYPE_FLOAT,
	"recover_threshold": TYPE_FLOAT,
	"jump_velocity": TYPE_FLOAT,
	"double_tap_seconds": TYPE_FLOAT,
	"eye_height": TYPE_FLOAT,
	"crouch_eye_height": TYPE_FLOAT,
}


static func load_default() -> Dictionary:
	return DataLoader.load_dict(PATH, SCHEMA)
