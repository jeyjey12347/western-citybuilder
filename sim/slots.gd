extends RefCounted
## plätze eines behälters (körper, kiste, lager, wagen). jeder platz nennt, was dort liegt ("" = leer); die menge
## eines stapels rechnet der behälter aus seinen zahlen (siehe storage.gd). hier steht nur die anordnung.

var slots: Array = []
## wächst mit, wenn mehr stapel da sind als plätze (alte spielstände)
var growable := false


func _init(size: int = 0) -> void:
	slots = []
	slots.resize(size)
	slots.fill("")


func size() -> int:
	return slots.size()


func slot_of(id: String) -> int:
	return slots.find(id) if id != "" else -1


## gleicht die plätze mit der gewünschten liste ab. `wanted` nennt jeden gegenstand so oft, wie er plätze braucht
## (ein stapel = ein platz). was nicht mehr gebraucht wird, macht den platz frei, neues kommt auf den ersten freien.
func sync(wanted: Array) -> void:
	var quota := {}
	for id: String in wanted:
		quota[id] = quota.get(id, 0) + 1
	for i in slots.size():
		var id: String = slots[i]
		if id == "":
			continue
		if quota.get(id, 0) > 0:
			quota[id] -= 1
		else:
			slots[i] = ""
	for id: String in wanted:
		if quota.get(id, 0) <= 0:
			continue
		var free := slots.find("")
		if free < 0:
			if not growable:
				return
			slots.append("")
			free = slots.size() - 1
		slots[free] = id
		quota[id] -= 1


## tauscht zwei plätze (ein leerer platz nimmt den gegenstand einfach auf).
func move(from: int, to: int) -> void:
	if from == to or from < 0 or to < 0 or from >= slots.size() or to >= slots.size():
		return
	var item: String = slots[from]
	slots[from] = slots[to]
	slots[to] = item


func to_dict() -> Dictionary:
	return {"slots": slots.duplicate()}


func from_dict(data: Dictionary) -> void:
	for i in slots.size():
		slots[i] = ""
	var saved: Variant = data.get("slots", [])
	if typeof(saved) != TYPE_ARRAY:
		return
	if growable and saved.size() > slots.size():
		slots.resize(saved.size())
		slots.fill("")
	for i in mini(saved.size(), slots.size()):
		if typeof(saved[i]) == TYPE_STRING:
			slots[i] = saved[i]
