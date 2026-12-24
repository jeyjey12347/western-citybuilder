extends RefCounted
## hunger, durst, müdigkeit, wärme und gesundheit (0–100, 100 = gut). siehe design 5.1.

var values := {"health": 100.0, "food": 100.0, "water": 100.0, "rest": 100.0, "warmth": 100.0}
## 0,5 im schwierigkeitsgrad "entspannt"
var rate := 1.0


## ein schritt von `minutes` spielminuten. context: asleep, outside (°c), warm.
func tick(minutes: float, context: Dictionary) -> void:
	var hours := minutes / 60.0
	var slow := rate * (0.5 if context.asleep else 1.0)
	_add("food", -4.0 * slow * hours)
	_add("water", -6.0 * slow * hours)
	_add("rest", (12.0 if context.asleep else -5.0 * rate) * hours)

	var cold: float = -context.outside
	if context.warm or context.outside >= 0.0:
		_add("warmth", 40.0 * hours)
	else:
		# unter null kühlt man aus, je kälter desto schneller
		_add("warmth", -(4.0 + maxf(cold, 0.0) * 1.5) * hours)

	var damage := 0.0
	if values.water <= 0.0:
		damage += 3.0
	if values.food <= 0.0:
		damage += 1.0
	if values.warmth <= 0.0:
		damage += 5.0
	if damage > 0.0:
		_add("health", -damage * hours)
	elif values.health > 0.0 and values.food > 25.0 and values.warmth > 25.0:
		_add("health", 2.0 * hours)


## eine verletzung.
func hurt(amount: float) -> void:
	_add("health", -amount)


func eat(amount: float) -> void:
	_add("food", amount)


func drink() -> void:
	values.water = 100.0


func stamina_factor() -> float:
	return 0.5 if values.food <= 0.0 else 1.0


func speed_factor() -> float:
	return 0.7 if values.rest <= 0.0 else 1.0


func _add(key: String, amount: float) -> void:
	values[key] = clampf(values[key] + amount, 0.0, 100.0)


func to_dict() -> Dictionary:
	return values.duplicate()


func from_dict(data: Dictionary) -> void:
	for key: String in values:
		if data.has(key):
			values[key] = clampf(float(data[key]), 0.0, 100.0)
