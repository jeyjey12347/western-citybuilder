extends Node3D
## was die figur ansieht und tut: fällen, sägen, sammeln, tragen, bauen.

const Shapes = preload("res://world/shapes.gd")
const Upkeep = preload("res://sim/upkeep.gd")
const Gun = preload("res://sim/gun.gd")
const WorldState = preload("res://sim/world_state.gd")
const Player = preload("res://player/player.gd")
const Hud = preload("res://ui/hud.gd")
const StateView = preload("res://world/state_view.gd")
const TestMap = preload("res://world/test_map.gd")
const Placement = preload("res://sim/placement.gd")
const Terrain = preload("res://world/terrain.gd")
const HeldModels = preload("res://world/held_models.gd")

const REACH := 3.2
## bis zum wasser darf es weiter sein, die augen sind weit über dem bach
const WATER_REACH := 4.5
const PLACE_DISTANCE := 7.0
const ROTATE_STEP := deg_to_rad(15.0)
## schneller als gehen kann man nicht laden (m/s)
const LOAD_WALK := 2.4
## schrittweite, mit der die kugel das gelände abtastet
const GROUND_STEP := 2.0
## so schnell legt man an und ab (sekunden)
const AIM_SECONDS := 0.2
## lage des gewehrs vor der kamera: aus der hüfte (rechts unten, schräg) und angelegt (kimme vor dem auge)
const RIFLE_HIP := Vector3(0.2, -0.21, -0.78)
const RIFLE_AIM := Vector3(0.0, 0.0, -0.44)
const PISTOL_HIP := Vector3(0.2, -0.19, -0.5)
const PISTOL_AIM := Vector3(0.0, 0.0, -0.52)
## mit dem revolver am ausgestreckten arm wird der blick weniger eng
const PISTOL_ZOOM := 0.4

signal slot_selected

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
var shot_view: Node3D

var _preview := Node3D.new()
## alle modelle für die hand, nur das des gewählten gegenstands ist sichtbar
var _hand := Node3D.new()
var _models := {}
var _shown := ""
var _swing := 0.0
## sekunden an der laufenden patrone, unter 0 = es wird nicht geladen
var _loading := -1.0
var _loading_weapon := ""
## zeit bis zum nächsten schuss: hahn spannen oder unterhebel
var _gap := 0.0
var _lower := 0.0
var _aim := 0.0
var _kick := 0.0


func _ready() -> void:
	# läuft auch in der pause, damit man von oben in ruhe planen kann
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_preview)
	_hand.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_hand)


## in der pause nur dann, wenn die pause zur ansicht von oben gehört.
func _halted() -> bool:
	return get_tree().paused and not (from_above != null and from_above.paused and from_above.is_free())


func _physics_process(delta: float) -> void:
	if _halted():
		return
	if not enabled:
		player.working = false
		player.aiming = false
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
		player.aiming = false
		target = {}
		hud.show_hint(tr("HINT_TOP").format({"key": state.bindings_label.call("top_view"), "build": state.bindings_label.call("build"), "pause": state.bindings_label.call("jump"), "overview": state.bindings_label.call("inventory")}) if above else "")
		hud.show_progress(-1.0)
		return
	target = _look_target()
	_gap = maxf(_gap - delta, 0.0)
	var rifle := gun_in_hand()
	player.aiming = rifle and Input.is_action_pressed("aim")
	# an einem erlegten tier bricht man auf, statt zu schießen
	var at_carcass: bool = target.get("kind", "") == "carcass"
	if Input.is_action_just_pressed("shoot") or (rifle and not at_carcass and Input.is_action_just_pressed("use")):
		shoot()
	if rifle and Input.is_action_just_pressed("reload"):
		reload()
	advance_loading(delta)
	if Input.is_action_just_pressed("interact") and not target.is_empty():
		act_interact(target)
	if Input.is_action_just_pressed("drop"):
		drop_load()
	var share := -1.0
	if Input.is_action_pressed("use") and not target.is_empty() and (not rifle or at_carcass):
		var speed := 0.5 if player.stamina.exhausted else 1.0
		share = act_use(target, delta * minutes_per_second * speed)
	hud.show_progress(share if share >= 0.0 else loading_share())
	var text := _hint(target)
	if player.aiming:
		text = ""
	elif text == "" and rifle:
		text = tr("HINT_LOADING") if _loading >= 0.0 else tr("HINT_RIFLE").format({"use": state.bindings_label.call("use"), "aim": state.bindings_label.call("aim"), "reload": state.bindings_label.call("reload")})
	hud.show_hint(text)
	_swing = _swing + delta * 9.0 if player.working else 0.0


func _process(delta: float) -> void:
	if state == null or player == null:
		return
	state.sync_loadout()
	hud.show_loadout(state.loadout, state.catalog.tools, func(id: String) -> float: return state.tools[id] / 100.0 if state.tools.has(id) else -1.0, state.inventory.amount_at)
	var above: bool = from_above != null and from_above.active
	var held := state.loadout.held()
	var visible_now := enabled and player.input_enabled and not above and not get_tree().paused
	var rifle := gun_in_hand()
	var long: bool = rifle and gun().long
	# beim laden sinkt die waffe, beim spannen ruckt sie kurz
	_lower = move_toward(_lower, 1.0 if rifle and _loading >= 0.0 and not player.aiming else 0.0, delta * 4.0)
	var lowering := maxf(_lower, 0.35 * sin(clampf(_gap / maxf(float(gun().gap), 0.01), 0.0, 1.0) * PI) if rifle and _gap > 0.0 else 0.0)
	_show_ammo(visible_now)
	var wants_aim := 1.0 if (player.aiming and visible_now) else 0.0
	_aim = move_toward(_aim, wants_aim, delta / AIM_SECONDS)
	player.aim_blend = _aim * (1.0 - _lower) * (1.0 if long else PISTOL_ZOOM) if rifle else 0.0
	hud.crosshair.modulate.a = 1.0 - clampf(_aim * 2.0, 0.0, 1.0)
	_kick = maxf(_kick - delta * 4.0, 0.0)
	_show_held(held if visible_now else "")
	if _shown == "" or not _models.has(_shown):
		return
	var model: Node3D = _models[_shown]
	var camera := player.camera.global_transform
	if rifle:
		var blend := _aim
		var pos := (RIFLE_HIP if long else PISTOL_HIP).lerp(RIFLE_AIM if long else PISTOL_AIM, blend)
		pos += Vector3(0.0, -0.1 * lowering, 0.0) + Vector3(0.0, 0.0, _kick * 0.06)
		var turn := Basis(Vector3.UP, deg_to_rad(4.0) * (1.0 - blend))
		turn = turn * Basis(Vector3.RIGHT, _kick * (0.09 if long else 0.3) - 0.5 * lowering * 0.4) * Basis(Vector3.BACK, 0.5 * lowering)
		if player.working:
			pos += Vector3(0.0, absf(sin(_swing)) * 0.03, 0.0)
		model.global_transform = Transform3D(camera.basis * turn, camera * pos)
		return
	var swing := Basis(Vector3.RIGHT, -0.5 - absf(sin(_swing)) * 0.9) if player.working else Basis(Vector3.RIGHT, -0.35)
	model.global_transform = Transform3D(camera.basis * Basis(Vector3.UP, -0.15) * swing, camera * Vector3(0.38, -0.4, -0.78))


## zeigt das modell des gewählten gegenstands und versteckt die anderen.
func _show_held(id: String) -> void:
	if id == _shown:
		return
	if _models.has(_shown):
		_models[_shown].visible = false
	_shown = id
	if id == "":
		return
	if not _models.has(id):
		var model := HeldModels.build(id)
		if model == null:
			_shown = ""
			return
		_hand.add_child(model)
		_models[id] = model
	_models[id].visible = true


## welcher gegenstand gerade in der hand zu sehen ist ("" = keiner).
func held_model() -> String:
	return _shown


func gun_in_hand() -> bool:
	return state != null and state.catalog.weapons.has(state.loadout.held())


## werte der waffe in der hand, leer ohne waffe.
func gun() -> Dictionary:
	return state.catalog.weapons.get(state.loadout.held(), {})


func _show_ammo(visible_now: bool = true) -> void:
	var weapon := state.loadout.held()
	hud.show_ammo(tr("HUD_AMMO").format({"loaded": int(state.loaded.get(weapon, 0)), "max": int(gun().rounds), "rest": state.ammo()}) if visible_now and gun_in_hand() else "")


# --- laden ---

## taste "nachladen": beginnt zu laden, patrone für patrone.
func reload() -> void:
	if not gun_in_hand():
		return
	var weapon := state.loadout.held()
	if int(state.loaded.get(weapon, 0)) >= int(gun().rounds):
		hud.message(tr("MSG_GUN_FULL"))
	elif state.ammo() == 0:
		hud.message(tr("MSG_NO_AMMO"))
	elif _loading < 0.0:
		_loading = 0.0
		_loading_weapon = weapon


## lädt nur im stehen oder gehen und nicht beim zielen oder arbeiten.
func advance_loading(delta: float) -> void:
	if _loading < 0.0:
		return
	if state.loadout.held() != _loading_weapon:
		_loading = -1.0
		return
	if player.aiming or player.working or Vector2(player.velocity.x, player.velocity.z).length() > LOAD_WALK:
		return
	_loading += delta
	var each := float(gun().load)
	while _loading >= each:
		_loading -= each
		if state.load_round(_loading_weapon) != "" or int(state.loaded[_loading_weapon]) >= int(gun().rounds) or state.ammo() == 0:
			_loading = -1.0
			return


## fortschritt der laufenden patrone, unter 0 = es wird nicht geladen.
func loading_share() -> float:
	return _loading / float(gun().load) if _loading >= 0.0 and gun_in_hand() else -1.0


## so stark streut ein schuss jetzt, als vielfaches der ruhig gezielten streuung.
func spread_scale() -> float:
	var scale := 1.0 if player.aiming else float(gun().get("hip", 1.0))
	var moving := Vector2(player.velocity.x, player.velocity.z).length()
	if moving > 0.3:
		scale *= 1.0 + moving * 0.5
	if player.stamina.exhausted:
		scale *= 1.8
	if player.crouching():
		scale *= 0.7
	return scale


func _unhandled_input(event: InputEvent) -> void:
	var above: bool = from_above != null and from_above.active
	if _choose_slot(event, above):
		get_viewport().set_input_as_handled()
		return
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


## zahlentasten 1–9 und mausrad wählen den platz der leiste. beim platzieren dreht das mausrad den bauplan.
func _choose_slot(event: InputEvent, above: bool) -> bool:
	if state == null or above or event.is_echo() or not player.input_enabled or not enabled or _halted():
		return false
	if event is InputEventKey and event.pressed:
		var code := (event as InputEventKey).physical_keycode
		if code >= KEY_1 and code <= KEY_9:
			state.loadout.select(code - KEY_1)
			slot_selected.emit()
			return true
	elif event is InputEventMouseButton and event.pressed and placing == "":
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_WHEEL_DOWN or button == MOUSE_BUTTON_WHEEL_UP:
			state.loadout.scroll(1 if button == MOUSE_BUTTON_WHEEL_DOWN else -1)
			slot_selected.emit()
			return true
	return false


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
		var what: Dictionary = hit.collider.get_meta("target")
		if what.kind == "wild_tree":
			# alle stämme einer zelle sind ein körper: die nummer der form ist der baum
			var trunk := to_local(hit.collider.shape_owner_get_owner(hit.collider.shape_find_owner(hit.shape)).global_position)
			return {"kind": "wild_tree", "key": "%d:%d:%d" % [what.cell.x, what.cell.y, hit.shape], "at": Vector2(trunk.x, trunk.z)}
		return what
	var ghost := _ray(REACH, Shapes.GHOST)
	if not ghost.is_empty():
		return ghost.collider.get_meta("target")
	return {"kind": "water"} if _sees_water() else {}


## ein bewohner vor dem, was der blick sonst träfe.
func _person(hit: Dictionary) -> Dictionary:
	if crowd == null:
		return {}
	var eye := player.position + Vector3(0.0, player.eye_height, 0.0)
	var forward := Basis.from_euler(Vector3(player.pitch, player.yaw, 0.0)) * Vector3.FORWARD
	var found: Dictionary = crowd.pick(eye, forward, REACH)
	if found.is_empty() or (not hit.is_empty() and eye.distance_to(to_local(hit.position)) < found.distance):
		return {}
	return {"kind": "person", "id": found.id}


## das wasser hat keinen körper: trifft der blick in reichweite den wasserspiegel im bach?
func _sees_water() -> bool:
	var forward := Basis.from_euler(Vector3(player.pitch, player.yaw, 0.0)) * Vector3.FORWARD
	if forward.y >= 0.0:
		return false
	var eye := player.position + Vector3(0.0, player.eye_height, 0.0)
	var distance := (eye.y - Terrain.WATER_LEVEL) / -forward.y
	var at := eye + forward * distance
	return distance <= WATER_REACH and absf(at.x - Terrain.creek_x(at.z)) < 3.6


var from_above: Node3D


## ein schuss in blickrichtung. ist die waffe leer, wird stattdessen geladen.
func shoot() -> void:
	if not gun_in_hand():
		var carried: bool = state.catalog.weapons.keys().any(func(id: String) -> bool: return state.inventory.count(id) > 0)
		hud.message(tr("MSG_RIFLE_NOT_IN_HAND" if carried else "MSG_NO_RIFLE"))
		return
	if _gap > 0.0:
		return
	var weapon := state.loadout.held()
	if int(state.loaded.get(weapon, 0)) == 0:
		if _loading >= 0.0:
			hud.message(tr("MSG_SHOT_RELOAD"))
		else:
			reload()
		return
	var data := gun()
	var eye := player.position + Vector3(0.0, player.eye_height, 0.0)
	var way := player.view_direction()
	if _someone_in_line(eye, way, float(data.range)):
		hud.message(tr("MSG_SOMEONE_THERE"))
		return
	var result := state.fire(eye, way, spread_scale(), weapon, func(aim: Vector3) -> Dictionary: return _obstacle(eye, aim, float(data.range)))
	if not result.ok:
		hud.message(tr(result.problem))
		return
	_loading = -1.0
	_gap = float(data.gap)
	_kick = 1.0
	player.pitch = clampf(player.pitch + 0.012 * float(data.kick), -1.5, 1.5)
	var right := Basis.from_euler(Vector3(player.pitch, player.yaw, 0.0)) * Vector3(0.0 if player.aiming else 0.16, -0.12, 0.0)
	shot_view.shot(eye + right + result.aim * (1.3 if data.long else 0.95), result.aim, float(data.smoke))
	_report(result)
	if int(state.loaded[weapon]) == 0 and state.ammo() > 0:
		reload()
	_show_ammo()


## was die kugel angerichtet hat.
func _report(result: Dictionary) -> void:
	if result.hit:
		var wounded: bool = result.get("wounded", false)
		hud.show_hit(not wounded)
		var key := "MSG_SHOT_HIT"
		if wounded:
			key = "MSG_WOUNDED" if state.predators.species.has(result.species) and float(state.predators.species[result.species].damage) > 0.0 else "MSG_SHOT_WOUNDED"
		hud.message(tr(key).format({"animal": tr("WILD_" + result.species), "far": roundi(result.distance)}), 5.0 if wounded else 2.5)
		return
	var stop: Dictionary = result.stopped
	if not stop.is_empty():
		var what: Dictionary = stop.target
		var wood: bool = what.get("kind", "") in ["building", "part", "tree", "wild_tree"]
		shot_view.impact(stop.at, result.aim, Color(0.62, 0.46, 0.27) if wood else shot_view.DUST)
		if what.get("kind", "") == "building" and _is_target(what.site) and _score(what.site, stop):
			return
	hud.message(tr("MSG_SHOT_MISS"))


func _is_target(site_id: int) -> bool:
	return state.catalog.buildings[state.sites[site_id].building].get("target", false)


func _score(site_id: int, stop: Dictionary) -> bool:
	var site: RefCounted = state.sites[site_id]
	var at: Vector2 = shot_view.on_target(site, stop.at)
	var ring := state.mark_target(site_id, at) if at != Vector2.INF else 0
	if ring == 0:
		return false
	shot_view.show_holes(site)
	hud.show_hit(false)
	hud.message(tr("MSG_TARGET").format({"ring": ring, "far": roundi(stop.along)}), 3.0)
	return true


## steht jemand im weg? dann bleibt der finger gerade (bis es wunden und gesetz gibt).
func _someone_in_line(eye: Vector3, way: Vector3, reach: float) -> bool:
	if crowd == null:
		return false
	var found: Dictionary = crowd.pick(eye, way, reach)
	return not found.is_empty() and found.distance < float(_obstacle(eye, way, reach).get("along", INF))


## was die kugel aufhält: körper der welt und das gelände, das keinen körper hat.
func _obstacle(eye: Vector3, aim: Vector3, reach: float) -> Dictionary:
	var result := {}
	var from := to_global(eye)
	var query := PhysicsRayQueryParameters3D.create(from, from + aim * reach, Shapes.WORLD, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		result = {"along": from.distance_to(hit.position), "at": to_local(hit.position), "target": hit.collider.get_meta("target") if hit.collider.has_meta("target") else {}}
	var far := GROUND_STEP
	while far <= minf(reach, float(result.get("along", INF))):
		var at := eye + aim * far
		if at.y < map.terrain.height_at(at.x, at.z):
			return {"along": far, "at": at, "target": {}}
		far += GROUND_STEP
	return result


## taste "benutzen".
func act_interact(what: Dictionary) -> void:
	if _burns(what):
		# löschen darf jeder, auch beim nachbarn
		hud.message(tr("MSG_THROWN" if state.throw_bucket(what.site) else "MSG_BUCKET_EMPTY"), 3.0)
		return
	if what.kind == "building" and _is_target(what.site):
		state.marks.erase(what.site)
		hud.message(tr("MSG_TARGET_CLEAN"))
		return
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
			if (what.kind == "water" or (what.kind == "building" and _is_water(what.site))) and _fill_bucket():
				return
			# am betrieb legt man zuerst ein, was man in den händen hat
			if what.kind == "building" and state.supply(what.site) > 0:
				return
			if special.is_valid():
				special.call(what)


func _burns(what: Dictionary) -> bool:
	return what.get("kind", "") == "building" and state.sites.has(what.site) and state.sites[what.site].burning > 0.0


func _is_water(site_id: int) -> bool:
	return state.catalog.buildings[state.sites[site_id].building].get("water", false)


## brennt es im dorf, füllt man am wasser den löscheimer, statt zu trinken.
func _fill_bucket() -> bool:
	if not state.has_fire() or state.bucket:
		return false
	state.bucket = true
	hud.message(tr("MSG_BUCKET_FULL"), 3.0)
	return true


## mit hammer und baustoff in den händen bessert man aus, statt im betrieb zu arbeiten.
func _can_mend(site_id: int) -> bool:
	var site: RefCounted = state.sites[site_id]
	return Upkeep.ages(site) and site.condition < 100.0 and site.burning <= 0.0 and state.holding("hammer") and state.inventory.count(Upkeep.good_for(site)) > 0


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
		"wild_tree":
			key = "wildtree:" + what.key
			job = "faellen"
		"wild_rock":
			key = "wildrock:" + what.key
			job = "stein_sammeln"
		"item":
			if not state.items.has(what.id) or state.items[what.id].good != "stamm":
				return -1.0
			key = "item:%d" % what.id
			job = "saegen"
		"ghost":
			var good := state.part_good(what.site, what.part)
			if state.inventory.count(good) == 0 or not _in_hand("hammer"):
				return -1.0
			player.working = true
			done = state.build(what.site, what.part, minutes)
			return 1.0 if done else state.part_share(what.site, what.part)
		"horse":
			if not state.can_groom():
				return -1.0
			player.working = true
			done = state.groom(minutes)
			if done:
				hud.message(tr("MSG_GROOMED"))
			return 1.0 if done else state.groom_share()
		"carcass":
			if not state.carcasses.has(what.id):
				return -1.0
			player.working = true
			done = state.butcher(what.id, minutes)
			return 1.0 if done else state.carcass_share(what.id)
		"building":
			if _can_mend(what.site):
				if not state.tool_ok("hammer"):
					hud.message(tr("MSG_TOOL_BROKEN").format({"tool": tr("TOOL_hammer")}))
					return -1.0
				player.working = true
				done = state.mend(what.site, minutes)
				return 1.0 if done else state.mend_share(what.site)
			if state.station_ready(what.site):
				player.working = true
				done = state.produce(what.site, minutes)
				return 1.0 if done else state.station_share(what.site)
			var task := state.field_task(what.site)
			if task == "":
				return -1.0
			var needed: String = state.catalog.jobs[task].tool
			if not _in_hand(needed):
				return -1.0
			if not state.tool_ok(needed):
				hud.message(tr("MSG_TOOL_BROKEN").format({"tool": tr("TOOL_" + needed)}))
				return -1.0
			player.working = true
			done = state.work_field(what.site, minutes)
			return 1.0 if done else state.field_share(what.site)
		_:
			return -1.0
	var tool: String = state.catalog.jobs[job].tool
	if not _in_hand(tool):
		return -1.0
	if not state.tool_ok(tool):
		hud.message(tr("MSG_TOOL_BROKEN").format({"tool": tr("TOOL_" + tool)}))
		return -1.0
	player.working = true
	match job:
		"faellen":
			done = state.fell_wild(what.key, what.at, minutes) if what.kind == "wild_tree" else state.fell(what.id, minutes)
		"stein_sammeln":
			done = state.gather_wild(what.key, what.at, minutes) if what.kind == "wild_rock" else state.gather(what.id, minutes)
		"saegen":
			done = state.saw(what.id, minutes)
	return 1.0 if done else state.work_share(key, job)


## hat die figur dieses werkzeug in der hand? sonst sagt eine meldung, was sie nehmen muss.
func _in_hand(tool: String) -> bool:
	if state.holding(tool):
		return true
	hud.message(tr("MSG_NEED_TOOL").format({"tool": tr("TOOL_" + tool)}))
	return false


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
	if _burns(what):
		return tr("HINT_FIRE_THROW" if state.bucket else "HINT_FIRE").format({"key": interact})
	if state.has_fire() and not state.bucket and (what.kind == "water" or (what.kind == "building" and _is_water(what.site))):
		return tr("HINT_BUCKET").format({"key": interact})
	if what.kind == "building" and Upkeep.ages(state.sites[what.site]) and not state.is_private(what.site):
		var site: RefCounted = state.sites[what.site]
		if _can_mend(what.site):
			return tr("HINT_MEND").format({"use": use, "condition": floori(site.condition)})
		if Upkeep.wants_mending(site):
			return _building_hint(what, use, interact) + "\n" + tr("HINT_WORN").format({"condition": floori(site.condition), "good": tr("GOOD_" + Upkeep.good_for(site))})
	return _building_hint(what, use, interact)


func _building_hint(what: Dictionary, use: String, interact: String) -> String:
	if what.kind == "building" and _is_target(what.site):
		var holes: Array = state.marks.get(what.site, [])
		return "" if holes.is_empty() else tr("HINT_TARGET").format({"key": interact, "count": holes.size(), "average": ("%.1f" % Gun.average(holes)).replace(".", ",")})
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
		"wild_tree":
			return tr("HINT_TREE").format({"use": use})
		"wild_rock":
			return tr("HINT_ROCK").format({"use": use, "left": state.wild_stones_left(what.key)})
		"horse":
			var hint := tr("HINT_HORSE").format({"key": interact, "bags": state.bindings_label.call("horse")})
			return hint + (tr("HINT_HORSE_GROOM").format({"use": use}) if state.can_groom() else "")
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
	if not state.is_near(placement_point):
		hud.message(tr("MSG_FAR_SITE"), 6.0)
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
		return to_local(from_top.position) if not from_top.is_empty() else from_above.focus
	var hit := _ray(PLACE_DISTANCE, Shapes.WORLD)
	if hit.is_empty():
		return player.position + Basis(Vector3.UP, player.yaw) * Vector3.FORWARD * 5.0
	return to_local(hit.position)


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
