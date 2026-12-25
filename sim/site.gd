extends RefCounted
## eine baustelle oder ein fertiges gebäude: welche teile schon sitzen.

var id: int
var building: String
var position: Vector2
var yaw: float
## teilnummer -> true
var placed := {}
## material, das neben der baustelle liegt
var pile := {}
## nur bei gebäuden mit lager
var storage: RefCounted
## nur bei kisten: feste plätze, die nur die figur selbst füllt (träger und händler kennen sie nicht)
var chest: RefCounted
## waren, die träger nicht in dieses lager bringen
var refused := {}
## nur bei betrieben
var input: RefCounted
var output: RefCounted
## gewähltes rezept eines betriebs ("" = das erste)
var recipe := ""
## nur bei koppeln: die herde, siehe livestock.gd
var herd := {}
## nur bei feldern: {"crop", "stage", "care"}
var field := {}
## grundstück: {"offer"}; betrieb eines bewohners, siehe business.gd
var business := {}
## handkarren: gerade unterwegs
var in_use := false
## zustand 0–100 (upkeep.gd) und stärke des feuers 0–1 (blaze.gd)
var condition := 100.0
var burning := 0.0

var parts: Array


func _init(site_id: int, building_id: String, at: Vector2, rotation: float, blueprint_parts: Array) -> void:
	id = site_id
	building = building_id
	position = at
	yaw = rotation
	parts = blueprint_parts


func complete() -> bool:
	return placed.size() == parts.size()


## teile, die jetzt gesetzt werden können (alles darunter sitzt schon).
func available() -> Array:
	var lowest := INF
	for i in parts.size():
		if not placed.has(i):
			lowest = minf(lowest, float(parts[i].layer))
	var result := []
	for i in parts.size():
		if not placed.has(i) and float(parts[i].layer) == lowest:
			result.append(i)
	return result


## nur die oberste lage lässt sich abnehmen, und nur solange nichts fertig ist.
func removable() -> Array:
	var result := []
	if complete():
		return result
	var highest := -INF
	for i: int in placed:
		highest = maxf(highest, float(parts[i].layer))
	for i in parts.size():
		if placed.has(i) and float(parts[i].layer) == highest:
			result.append(i)
	return result


## material, das weder verbaut ist noch auf dem stapel liegt.
func missing() -> Dictionary:
	var result := {}
	for i in parts.size():
		if not placed.has(i):
			result[parts[i].good] = result.get(parts[i].good, 0) + 1
	for good: String in pile:
		if result.has(good):
			result[good] = maxi(result[good] - pile[good], 0)
	return result
