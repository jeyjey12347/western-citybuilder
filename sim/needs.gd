extends RefCounted
## hunger, durst, müdigkeit und gesundheit (0–100, 100 = gut).

var values := {"health": 100.0, "food": 100.0, "water": 100.0, "rest": 100.0, "warmth": 100.0}


func to_dict() -> Dictionary:
	return values.duplicate()


func from_dict(data: Dictionary) -> void:
	for key: String in values:
		if data.has(key):
			values[key] = clampf(float(data[key]), 0.0, 100.0)
