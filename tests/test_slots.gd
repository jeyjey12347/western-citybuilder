extends "res://tests/test_case.gd"

const Catalog = preload("res://sim/catalog.gd")
const Storage = preload("res://sim/storage.gd")
const Inventory = preload("res://sim/inventory.gd")
const WorldState = preload("res://sim/world_state.gd")

var _catalog: RefCounted


func _goods() -> Dictionary:
	if _catalog == null:
		_catalog = Catalog.load_default()
	return _catalog.goods


func _chest(slots: int = 18, kg: float = 1000.0) -> Storage:
	return Storage.new(_goods(), kg, slots)


func _held(slots: Array, good: String) -> Array:
	var found := []
	for i in slots.size():
		if slots[i] == good:
			found.append(i)
	return found


func test_every_good_has_a_stack_size() -> void:
	for id: String in _goods():
		var stack: int = Storage.new(_goods(), 100.0).stack_size(id)
		ok(stack >= 1, "stapelgröße von %s" % id)
		ok(stack * float(_goods()[id].kg) <= 250.0 or id == "goldstaub", "ein stapel %s ist nicht unvernünftig schwer: %.0f kg" % [id, stack * float(_goods()[id].kg)])


func test_a_good_fills_stacks_of_its_size() -> void:
	var chest := _chest()
	eq(chest.add("brett", 25), 25, "hineingelegt")
	chest.sync_slots()
	eq(_held(chest.layout.slots, "brett").size(), 3, "drei stapel")
	var amounts := _held(chest.layout.slots, "brett").map(func(i: int) -> int: return chest.amount_at(i))
	eq(amounts, [10, 10, 5], "zehn, zehn, fünf")


func test_removing_frees_the_last_stack_first() -> void:
	var chest := _chest()
	chest.add("brett", 25)
	chest.sync_slots()
	chest.remove("brett", 6)
	chest.sync_slots()
	eq(_held(chest.layout.slots, "brett").size(), 2, "zwei stapel")
	eq(chest.amount_at(_held(chest.layout.slots, "brett")[1]), 9, "der letzte schrumpft")


func test_a_full_chest_refuses_a_new_kind_of_good() -> void:
	var chest := _chest(3)
	eq(chest.add("brett", 1), 1, "eins")
	eq(chest.add("brot", 1), 1, "zwei")
	eq(chest.add("mehl", 1), 1, "drei")
	eq(chest.add("kohle", 1), 0, "kein platz mehr für einen vierten stapel")
	eq(chest.add("brett", 5), 5, "im angebrochenen stapel ist noch platz")
	eq(chest.add("brett", 10), 4, "nur bis der stapel voll ist (10)")
	eq(chest.count("brett"), 10, "zehn bretter")


func test_a_full_stack_needs_a_free_slot_for_the_rest() -> void:
	var chest := _chest(2)
	eq(chest.add("nagelpaket", 100), 40, "zwei stapel zu je 20")
	eq(chest.stacks(), 2, "zwei stapel")


func test_weight_still_limits_a_chest() -> void:
	var chest := _chest(18, 40.0)
	eq(chest.add("brett", 20), 5, "40 kg sind fünf bretter")


func test_a_storage_without_slots_is_unlimited_in_stacks() -> void:
	var plain := Storage.new(_goods(), 100000.0)
	eq(plain.add("stein", 500), 500, "keine platzgrenze")
	eq(plain.layout, null, "keine plätze")


func test_the_body_keeps_slots_for_the_tools() -> void:
	var body := Inventory.new(_catalog if _catalog != null else Catalog.load_default())
	eq(body.slot_count, 27, "27 plätze")
	eq(body.reserved_slots(), 5, "fünf werkzeuge")
	eq(body.free_slots(), 22, "22 plätze frei")
	body.sync_slots()
	eq(body.layout.slots.slice(0, 5), ["axt", "hammer", "saege", "schaufel", "spitzhacke"], "werkzeuge zuerst")


func test_the_body_holds_goods_in_slots_after_the_tools() -> void:
	var body := Inventory.new(Catalog.load_default())
	body.add("verpflegung", 4)
	body.add("gewehr", 1)
	body.sync_slots()
	eq(body.layout.slots[5], "verpflegung", "erste ware")
	eq(body.layout.slots[6], "gewehr", "zweite ware")
	eq(body.amount_at(5), 4, "vier verpflegung")


func test_the_body_cannot_hold_more_stacks_than_it_has_slots() -> void:
	var body := Inventory.new(Catalog.load_default())
	var added := 0
	for id: String in _goods():
		if id != "stamm" and body.add(id, 1) > 0:
			added += 1
	ok(body.stacks() + body.reserved_slots() <= 27, "nie mehr stapel als plätze: %d" % body.stacks())
	ok(added >= 5, "ein paar dinge passen schon")


func test_moving_inside_one_container_swaps_the_places() -> void:
	var chest := _chest()
	chest.add("brett", 3)
	chest.add("brot", 2)
	chest.sync_slots()
	chest.layout.move(0, 7)
	eq(chest.layout.slots[7], "brett", "brett steht jetzt auf 7")
	eq(chest.amount_at(7), 3, "mit seiner menge")
	chest.sync_slots()
	eq(chest.layout.slots[7], "brett", "der platz bleibt beim nächsten abgleich")


func test_a_stack_moves_between_containers_to_the_chosen_slot() -> void:
	var body := Inventory.new(Catalog.load_default())
	body.add("brett", 3)
	body.sync_slots()
	var at := body.layout.slots.find("brett")
	var chest := _chest()
	chest.sync_slots()
	var moved := body.move_stack(at, chest, 4)
	eq(moved, 3, "alle drei bretter")
	eq(body.count("brett"), 0, "nicht mehr am körper")
	eq(chest.count("brett"), 3, "in der kiste")
	chest.sync_slots()
	eq(chest.layout.slots[4], "brett", "auf dem gewählten platz")


func test_a_stack_does_not_go_onto_an_occupied_slot_but_to_a_free_one() -> void:
	var body := Inventory.new(Catalog.load_default())
	body.add("brett", 2)
	body.sync_slots()
	var chest := _chest()
	chest.add("brot", 1)
	chest.sync_slots()
	body.move_stack(body.layout.slots.find("brett"), chest, chest.layout.slots.find("brot"))
	chest.sync_slots()
	eq(chest.count("brett"), 2, "trotzdem hineingelegt")
	eq(chest.layout.slots.find("brot"), 0, "brot bleibt, wo es war")
	ok(chest.layout.slots.find("brett") > 0, "brett auf einem freien platz")


func test_moving_into_a_full_container_moves_only_what_fits() -> void:
	var body := Inventory.new(Catalog.load_default())
	body.add("brett", 3)
	body.sync_slots()
	var chest := _chest(18, 16.0)
	var moved := body.move_stack(body.layout.slots.find("brett"), chest, 0)
	eq(moved, 2, "nur zwei bretter (16 kg)")
	eq(body.count("brett"), 1, "eins bleibt am körper")


func test_a_tool_cannot_be_put_into_a_chest() -> void:
	var body := Inventory.new(Catalog.load_default())
	body.sync_slots()
	var chest := _chest()
	eq(body.move_stack(0, chest, 0), 0, "die axt bleibt bei dir")
	eq(chest.stacks(), 0, "kiste leer")


func test_taking_out_of_a_chest_respects_the_weight_limit() -> void:
	var body := Inventory.new(Catalog.load_default())
	var chest := _chest()
	chest.add("brett", 10)
	chest.sync_slots()
	var moved := chest.move_stack(0, body, 8)
	eq(moved, 3, "mehr als drei bretter (24 kg) trägt man nicht")
	eq(chest.count("brett"), 7, "der rest bleibt")


func test_the_layout_survives_a_save() -> void:
	var chest := _chest()
	chest.add("brett", 3)
	chest.add("brot", 2)
	chest.sync_slots()
	chest.layout.move(0, 9)
	var copy := _chest()
	copy.from_dict(JSON.parse_string(JSON.stringify(chest.to_dict())))
	copy.layout.from_dict(JSON.parse_string(JSON.stringify(chest.layout.to_dict())))
	copy.sync_slots()
	eq(copy.layout.slots, chest.layout.slots, "gleiche anordnung")
	eq(copy.count("brett"), 3, "menge")


func test_an_old_save_with_more_stacks_than_slots_still_shows_them() -> void:
	var chest := _chest(2)
	chest.from_dict({"brett": 40, "brot": 10})
	chest.sync_slots()
	ok(chest.layout.slots.size() >= chest.stacks(), "das raster wächst mit")
	eq(chest.add("mehl", 1), 0, "aber nichts Neues kommt hinein")
