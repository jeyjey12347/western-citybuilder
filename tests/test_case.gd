extends RefCounted
## basis für tests: jede methode test_* ist ein test.

var failures: PackedStringArray = []
var tree: SceneTree


func ok(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if actual != expected:
		failures.append("%s erwartet %s, war %s" % [message, str(expected), str(actual)])


func near(actual: float, expected: float, tolerance: float, message: String = "") -> void:
	if absf(actual - expected) > tolerance:
		failures.append("%s erwartet %.3f ± %.3f, war %.3f" % [message, expected, tolerance, actual])
