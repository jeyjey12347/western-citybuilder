extends Node3D
## was die figur ansieht und tut: fällen, sägen, sammeln, tragen, bauen.

const Shapes = preload("res://world/shapes.gd")
const WorldState = preload("res://sim/world_state.gd")
const Player = preload("res://player/player.gd")
const Hud = preload("res://ui/hud.gd")
const StateView = preload("res://world/state_view.gd")
const TestMap = preload("res://world/test_map.gd")
const Placement = preload("res://sim/placement.gd")
const Terrain = preload("res://world/terrain.gd")

const REACH := 3.2
## bis zum wasser darf es weiter sein, die augen sind weit über dem bach
const WATER_REACH := 4.5
const PLACE_DISTANCE := 7.0
const ROTATE_STEP := deg_to_rad(15.0)
## so lange dauert das nachladen zwischen zwei schüssen
const RELOAD_SECONDS := 2.0

## was gerade angesehen wird, z. b. {"kind": "tree", "id": 3}
var target := {}
## aus, während die figur auf dem wagen sitzt
var enabled := true
## bauplan in der hand ("" = keiner)
var placing := ""
var placement_problem := ""
var placement_yaw := 0.0
var placement_point := Vector2.ZERO
## spielminuten je echter sekunde (von main gesetzt)
var minutes_per_second := 1.0

var player: Player
var state: WorldState
var hud: Hud
var view: StateView
var map: TestMap
## fn(target) -> bool: öffnet lager, bett, wasser usw. (von main gesetzt)
var special: Callable
var crowd: Node3D

var _preview := Node3D.new()
var _tool := Node3D.new()
var _swing := 0.0
var _reload := 0.0


func _ready() -> void:
	# läuft auch in der pause, damit man von oben in ruhe planen kann
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_preview)
	Shapes.box(_tool, Vector3(0.05, 0.55, 0.05), Vector3(0.0, 0.0, 0.0), Color(0.5, 0.34, 0.19))
	Shapes.box(_tool, Vector3(0.22, 0.11, 0.06), Vector3(-0.06, 0.26, 0.0), Color(0.35, 0.36, 0.4))
	_tool.visible = false
	_tool.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_tool)


## in der pause nur dann, wenn die pause zur ansicht von oben gehört.
func _halted() -> bool:
	return get_tree().paused and not (from_above != null and from_above.paused and from_above.is_free())


func _physics_process(delta: float) -> void:
	if _halted():
		return
	if not enabled:
		player.working = false
		target = {}
		hud.show_progress(-1.0)
		return
	player.carrying_heavy = state.inventory.has_heavy_load()
	player.working = false
	var above: bool = from_above != null and from_above.active
	if placing != "" and (player.input_enabled or above):
		_update_placement()
		return
	if above or not player.input_enabled:
		target = {}
		hud.show_hint(tr("HINT_TOP").format({"key": state.bindings_label.call("top_view"), "build": state.bindings_label.call("build"), "pause": state.bindings_label.call("jump"), "overview": state.bindings_label.call("inventory")}) if above else "")
		hud.show_progress(-1.0)
		return
	target = _look_target()
	_reload = maxf(_reload - delta, 0.0)
	if Input.is_action_just_pressed("shoot"):
		shoot()
	if Input.is_action_just_pressed("interact") and not target.is_empty():
		act_interact(target)
	if Input.is_action_just_pressed("drop"):
		drop_load()
	var share := -1.0
	if Input.is_action_pressed("use") and not target.is_empty():
		var speed := 0.5 if player.stamina.exhausted else 1.0
		share = act_use(target, delta * minutes_per_second * speed)
	hud.show_progress(share)
	hud.show_hint(_hint(target))
	_swing = _swing + delta * 9.0 if player.working else 0.0


func _process(_delta: float) -> void:
	_tool.visible = player.working
	if not player.working:
		return
	var camera := player.camera.global_transform
	var swing := Basis(Vector3.RIGHT, -0.5 - absf(sin(_swing)) * 0.9)
	_tool.global_transform = Transform3D(camera.basis * swing, camera * Vector3(0.32, -0.32, -0.6))


func _unhandled_input(event: InputEvent) -> void:
	var above: bool = from_above != null and from_above.active
	if placing == "" or not (player.input_enabled or above) or event.is_echo() or _halted():
		return
	if event.is_action_pressed("use"):
		confirm_placement()
	elif event.is_action_pressed("cancel") or event.is_action_pressed("build"):
		cancel_placement()
	elif event.is_action_pressed("rotate"):
		placement_yaw += ROTATE_STEP
	elif not above and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		placement_yaw += ROTATE_STEP
	elif not above and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		placement_yaw -= ROTATE_STEP
	else:
		return
	get_viewport().set_input_as_handled()


func _ray(length: float, mask: int) -> Dictionary:
	var eye := player.global_position + Vector3(0.0, player.eye_height, 0.0)
	var forward := Basis.from_euler(Vector3(player.pitch, player.yaw, 0.0)) * Vector3.FORWARD
	var query := PhysicsRayQueryParameters3D.create(eye, eye + forward * length, mask, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


func _look_target() -> Dictionary:
	var holds := not state.inventory.counts.is_empty()
	# mit material in der hand haben die umrisse vorrang
	if holds:
		var ghost := _ray(REACH, Shapes.GHOST)
		if not ghost.is_empty() and state.inventory.count(state.part_good(ghost.collider.get_meta("target").site, ghost.collider.get_meta("target").part)) > 0:
			return ghost.collider.get_meta("target")
	var hit := _ray(REACH, Shapes.WORLD | Shapes.ITEM)
	var person := _person(hit)
	if not person.is_empty():
		return person
	if not hit.is_empty() and hit.collider.has_meta("target"):
		return hit.collider.get_meta("target")
	var ghost := _ray(REACH, Shapes.GHOST)
	if not ghost.is_empty():
		return ghost.collider.get_meta("target")
	return {"kind": "water"} if _sees_water() else {}


## ein bewohner vor dem, was der blick sonst träfe.
func _person(hit: Dictionary) -> Dictionary:
	if crowd == null:
		return {}
	var eye := player.global_position + Vector3(0.0, player.eye_height, 0.0)
	var forward := Basis.from_euler(Vector3(player.pitch, player.yaw, 0.0)) * Vector3.FORWARD
	var found: Dictionary = crowd.pick(eye, forward, REACH)
	if found.is_empty() or (not hit.is_empty() and eye.distance_to(hit.position) < found.distance):
		return {}
	return {"kind": "person", "id": found.id}


## das wasser hat keinen körper: trifft der blick in reichweite den wasserspiegel im bach?
func _sees_water() -> bool:
	var forward := Basis.from_euler(Vector3(player.pitch, player.yaw, 0.0)) * Vector3.FORWARD
	if forward.y >= 0.0:
		return false
	var eye := player.global_position + Vector3(0.0, player.eye_height, 0.0)
	var distance := (eye.y - Terrain.WATER_LEVEL) / -forward.y
	var at := eye + forward * distance
	return distance <= WATER_REACH and absf(at.x - Terrain.creek_x(at.z)) < 3.6


var from_above: Node3D


## ein schuss mit dem gewehr in blickrichtung (taste "schießen").
func shoot() -> void:
	if _reload > 0.0:
		hud.message(tr("MSG_SHOT_RELOAD"))
		return
	var eye := player.global_position + Vector3(0.0, player.eye_height, 0.0)
	var forward := Basis.from_euler(Vector3(player.pitch, player.yaw, 0.0)) * Vector3.FORWARD
	var result := state.fire(eye, forward)
	if not result.ok:
		hud.message(tr(result.problem))
		return
	_reload = RELOAD_SECONDS
	hud.message(tr("MSG_SHOT_HIT").format({"animal": tr("WILD_" + result.species)}) if result.hit else tr("MSG_SHOT_MISS"))


## taste "benutzen".
func act_interact(what: Dictionary) -> void:
	if what.kind in ["pile", "ghost", "part"] and state.is_private(what.site):
		# seine baustelle: nichts anfassen, nur nachsehen, wie weit er ist
		if special.is_valid():
			special.call({"kind": "building", "site": what.site})
		return
	match what.kind:
		"item":
			if state.pick_up(what.id) == 0:
				hud.message(tr("MSG_HANDS_FULL"))
		"pile", "ghost":
			if state.deliver(what.site) == 0:
				_take_from_pile(what.site)
		"part":
			if what.part in state.sites[what.site].removable():
				if not state.take_down(what.site, what.part):
					hud.message(tr("MSG_HANDS_FULL"))
			else:
				hud.message(tr("MSG_NOT_REMOVABLE"))
		_:
			# am betrieb legt man zuerst ein, was man in den händen hat
			if what.kind == "building" and state.supply(what.site) > 0:
				return
			if special.is_valid():
				special.call(what)


func _take_from_pile(site_id: int) -> void:
	var site: RefCounted = state.sites[site_id]
	for good: String in site.pile.keys():
		if state.take_from_pile(site_id, good) > 0:
			return
	if site.pile.is_empty():
		if state.abandon(site_id):
			hud.message(tr("MSG_SITE_REMOVED"))
	else:
		hud.message(tr("MSG_HANDS_FULL"))


## arbeiten mit der linken maustaste. gibt den fortschritt 0–1 zurück oder -1.
func act_use(what: Dictionary, minutes: float) -> float:
	if what.kind in ["ghost", "building"] and state.is_private(what.site):
		return -1.0
	var key := ""
	var job := ""
	var done := false
	match what.kind:
		"tree":
			key = "tree:%d" % what.id
			job = "faellen"
		"rock":
			key = "rock:%d" % what.id
			job = "stein_sammeln"
		"item":
			if not state.items.has(what.id) or state.items[what.id].good != "stamm":
				return -1.0
			key = "item:%d" % what.id
			job = "saegen"
		"ghost":
			var good := state.part_good(what.site, what.part)
			if state.inventory.count(good) == 0:
				return -1.0
			player.working = true
			done = state.build(what.site, what.part, minutes)
			return 1.0 if done else state.part_share(what.site, what.part)
		"carcass":
			if not state.carcasses.has(what.id):
				return -1.0
			player.working = true
			done = state.butcher(what.id, minutes)
			return 1.0 if done else state.carcass_share(what.id)
		"building":
			if state.station_ready(what.site):
				player.working = true
				done = state.produce(what.site, minutes)
				return 1.0 if done else state.station_share(what.site)
			var task := state.field_task(what.site)
			if task == "":
				return -1.0
			var needed: String = state.catalog.jobs[task].tool
			if not state.tool_ok(needed):
				hud.message(tr("MSG_TOOL_BROKEN").format({"tool": tr("TOOL_" + needed)}))
				return -1.0
			player.working = true
			done = state.work_field(what.site, minutes)
			return 1.0 if done else state.field_share(what.site)
		_:
			return -1.0
	var tool: String = state.catalog.jobs[job].tool
	if not state.tool_ok(tool):
		hud.message(tr("MSG_TOOL_BROKEN").format({"tool": tr("TOOL_" + tool)}))
		return -1.0
	player.working = true
	match job:
		"faellen":
			done = state.fell(what.id, minutes)
		"stein_sammeln":
			done = state.gather(what.id, minutes)
		"saegen":
			done = state.saw(what.id, minutes)
	return 1.0 if done else state.work_share(key, job)


## was auf der schulter oder in den händen ist, vor die füsse legen.
## taste "ablegen": zuerst die schulterlast, sonst den ersten stapel.
func drop_load() -> void:
	for good: String in state.inventory.counts.keys():
		if state.catalog.goods[good].get("shoulder", false):
			drop_good(good)
			return
	for good: String in state.inventory.counts.keys():
		drop_good(good)
		return


## legt `limit` stück (-1 = alles) vor die füsse, neben andere stapel und nicht hinein.
func drop_good(good: String, limit: int = -1) -> void:
	var turn := Basis(Vector3.UP, player.yaw)
	var ahead := player.position + turn * Vector3.FORWARD * 1.2
	var side := turn * Vector3.RIGHT
	var at := ahead
	for step: float in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4]:
		at = ahead + side * step
		if _spot_free(good, Vector2(at.x, at.z)):
			break
	state.put_down(good, at.x, at.z, limit)


func _spot_free(good: String, spot: Vector2) -> bool:
	for item: Dictionary in state.items.values():
		if item.good != good and Vector2(item.x, item.z).distance_to(spot) < 0.7:
			return false
	return true


func _hint(what: Dictionary) -> String:
	if what.is_empty():
		return ""
	var use: String = state.bindings_label.call("use")
	var interact: String = state.bindings_label.call("interact")
	if what.has("site") and state.is_private(what.site):
		return tr("HINT_PRIVATE").format({"key": interact, "name": _owner(what.site), "building": tr("BUILDING_" + state.sites[what.site].building)})
	match what.kind:
		"person":
			if not crowd.people.residents.has(what.id):
				return ""
			return tr("HINT_PERSON").format({"key": interact, "name": crowd.people.residents[what.id].first})
		"tree":
			return tr("HINT_TREE").format({"use": use})
		"carcass":
			if not state.carcasses.has(what.id):
				return ""
			return tr("HINT_CARCASS").format({"use": use, "animal": tr("WILD_" + state.carcasses[what.id].species)})
		"rock":
			return tr("HINT_ROCK").format({"use": use, "left": state.stones_left(what.id)})
		"item":
			if not state.items.has(what.id):
				return ""
			var item: Dictionary = state.items[what.id]
			var text := tr("HINT_ITEM").format({"key": interact, "good": tr("GOOD_" + item.good), "count": item.count})
			if item.good == "stamm":
				text += "   " + tr("HINT_SAW").format({"use": use})
			return text
		"ghost":
			var good := state.part_good(what.site, what.part)
			if state.inventory.count(good) > 0:
				return tr("HINT_PLACE").format({"use": use, "good": tr("GOOD_" + good)})
			return tr("HINT_NEED").format({"good": tr("GOOD_" + good)})
		"pile":
			var missing: Array[String] = []
			var needed: Dictionary = state.sites[what.site].missing()
			for good: String in needed:
				if needed[good] > 0:
					missing.append("%d× %s" % [needed[good], tr("GOOD_" + good)])
			return tr("HINT_PILE").format({"key": interact, "missing": ", ".join(missing) if not missing.is_empty() else "-"})
		"part":
			return tr("HINT_REMOVE").format({"key": interact}) if what.part in state.sites[what.site].removable() else ""
		"water":
			return tr("HINT_WATER").format({"key": interact})
		"wagon":
			return tr("HINT_WAGON").format({"key": interact})
		"merchant":
			return tr("HINT_MERCHANT").format({"key": interact})
		"building":
			var building: Dictionary = state.catalog.buildings[state.sites[what.site].building]
			if building.get("plot", false):
				return tr("HINT_PLOT").format({"key": interact})
			if building.get("bank", false):
				return tr("HINT_BANK").format({"key": interact})
			if building.get("shop", false):
				return tr("HINT_SHOP").format({"key": interact})
			if building.has("storage_kg"):
				return tr("HINT_STORAGE").format({"key": interact})
			if building.has("cart_kg"):
				return tr("HINT_CART")
			if building.get("field", false):
				var field: Dictionary = state.sites[what.site].field
				var task := state.field_task(what.site)
				var todo := "" if task == "" else tr("HINT_FIELD_TASK").format({"use": use, "job": tr("JOB_" + task)})
				return tr("HINT_FIELD").format({"crop": tr("GOOD_" + field.crop), "stage": tr("FIELD_" + field.stage), "task": todo, "key": interact})
			if building.has("station"):
				var site: RefCounted = state.sites[what.site]
				return tr("HINT_STATION").format({"key": interact, "use": use, "input": _list(site.input.counts), "output": _list(site.output.counts)})
			if building.has("beds"):
				return tr("HINT_BED").format({"key": interact})
			if building.get("water", false):
				return tr("HINT_WATER").format({"key": interact})
	return ""


## wem ein betrieb gehört.
func _owner(site_id: int) -> String:
	var owner: int = state.sites[site_id].business.owner
	return crowd.people.residents[owner].first if crowd != null and crowd.people.residents.has(owner) else ""


func _list(counts: Dictionary) -> String:
	var parts: Array[String] = []
	for good: String in counts:
		parts.append("%d× %s" % [counts[good], tr("GOOD_" + good)])
	return ", ".join(parts) if not parts.is_empty() else "-"


# --- bauplan setzen ---

func begin_placement(building_id: String) -> void:
	placing = building_id
	placement_yaw = player.yaw
	for child in _preview.get_children():
		child.free()
	_preview.set_meta("color", Color.TRANSPARENT)


func cancel_placement() -> void:
	placing = ""
	for child in _preview.get_children():
		child.free()


func confirm_placement() -> void:
	if placing == "":
		return
	if placement_problem != "":
		hud.message(tr(placement_problem))
		return
	state.start_site(placing, placement_point.x, placement_point.y, placement_yaw)
	cancel_placement()


## von oben zeigt die maus auf den platz, sonst der blick.
func _placement_target() -> Vector3:
	if from_above != null and from_above.active:
		var camera: Camera3D = from_above.camera
		var mouse := camera.get_viewport().get_visible_rect().size / 2.0
		if DisplayServer.get_name() != "headless":
			mouse = camera.get_viewport().get_mouse_position()
		var origin := camera.project_ray_origin(mouse)
		var query := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(mouse) * 500.0, Shapes.WORLD, [player.get_rid()])
		var from_top := get_world_3d().direct_space_state.intersect_ray(query)
		return from_top.position if not from_top.is_empty() else from_above.focus
	var hit := _ray(PLACE_DISTANCE, Shapes.WORLD)
	if hit.is_empty():
		return player.position + Basis(Vector3.UP, player.yaw) * Vector3.FORWARD * 5.0
	return hit.position


func _update_placement() -> void:
	var point := _placement_target()
	placement_point = Vector2(point.x, point.z)
	placement_problem = state.placement_problem(placing, point.x, point.z, placement_yaw)
	# die eigene figur darf nicht im bauplatz stehen
	# auf einem feld darf man stehen
	if placement_problem == "" and not _flat(state.catalog.buildings[placing]):
		var size: Array = state.catalog.buildings[placing].size
		if Placement.contains(Vector2(size[0], size[1]), placement_point, placement_yaw, Vector2(player.position.x, player.position.z), 0.4):
			placement_problem = "PLACE_PLAYER"
	_draw_preview(Color(0.4, 0.9, 0.4, 0.35) if placement_problem == "" else Color(0.95, 0.3, 0.25, 0.35))
	_preview.position = Vector3(point.x, view.base_height(placing, placement_point, placement_yaw), point.z)
	_preview.rotation.y = placement_yaw
	var text := tr("HINT_PLACEMENT").format({"use": state.bindings_label.call("use"), "rotate": state.bindings_label.call("rotate"), "cancel": state.bindings_label.call("cancel")})
	hud.show_hint(text if placement_problem == "" else tr(placement_problem))
	hud.show_progress(-1.0)


## feld und grundstück: nur umriss, nichts steht im weg.
func _flat(building: Dictionary) -> bool:
	return building.get("field", false) or building.get("plot", false)


func _draw_preview(color: Color) -> void:
	if _preview.get_meta("color", Color.TRANSPARENT) == color and _preview.get_child_count() > 0:
		return
	_preview.set_meta("color", color)
	for child in _preview.get_children():
		child.free()
	var building: Dictionary = state.catalog.buildings[placing]
	if _flat(building):
		var half := Vector2(building.size[0], building.size[1]) / 2.0
		for side: float in [-1.0, 1.0]:
			Shapes.box(_preview, Vector3(half.x * 2.0, 0.5, 0.2), Vector3(0.0, 0.25, side * half.y), color)
			Shapes.box(_preview, Vector3(0.2, 0.5, half.y * 2.0), Vector3(side * half.x, 0.25, 0.0), color)
	for part: Dictionary in building.parts:
		for entry: Dictionary in part.boxes:
			view.draw_box(_preview, entry, color)
