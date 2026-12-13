extends SceneTree
## rechnet ein jahr ohne grafikausgabe durch: reicht das essen über den winter,
## und wie lange reicht das startgeld?
## aufruf: godot --headless --path . -s res://tools/probejahr.gd

const ORDERS := ["feld", "feld", "mahlen", "backen", "tragen"]

var main: Node


func _initialize() -> void:
	_run()


## der nächste platz um den wagen, an dem das gebäude wirklich stehen darf.
func _spot(building: String) -> Vector2:
	var center: Vector2 = main.state.wagon_position
	for ring in range(2, 60):
		var radius := ring * 4.0
		for step in ring * 8:
			var at := center + Vector2.from_angle(TAU * step / (ring * 8.0)) * radius
			if main.state.placement_problem(building, at.x, at.y, 0.0) == "":
				return at
	return Vector2.INF


func _place(building: String) -> int:
	var at := _spot(building)
	if at == Vector2.INF:
		print("KEIN PLATZ für ", building)
		return -1
	print("%s: %.0f m vom wagen" % [building, at.distance_to(main.state.wagon_position)])
	var id: int = main.state.start_site(building, at.x, at.y, 0.0)
	main.state.finish_site(id)
	return id


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	main.settings_path = "user://probejahr.cfg"
	main.save_folder = "user://saves_probejahr"
	root.add_child(main)
	for i in 20:
		await physics_frame
	main.process_mode = Node.PROCESS_MODE_DISABLED
	var state: RefCounted = main.state
	var people: RefCounted = main.population
	var mill := _place("muehle")
	var bakery := _place("baeckerei")
	var shed := _place("vorratsschuppen")
	var fields: Array = [_place("feld"), _place("feld"), _place("feld")]
	_place("steinbruch")
	var shop := _place("laden")
	for id: int in [mill, bakery, shed, shop]:
		if id < 0:
			quit(1)
			return
	state.sites[fields[2]].field.crop = "gemuese"
	# was die spielfigur am ersten tag vom wagen in den schuppen trägt
	state.sites[shed].storage.add("saatgut", 4)
	state.sites[shed].storage.add("verpflegung", 40)
	# mit dem echten startgeld; "-- reich" rechnet ohne geldsorgen
	if "reich" in OS.get_cmdline_user_args():
		state.money = 1000.0
	var workers: Array = []
	for order: String in ORDERS:
		var r: RefCounted = people.add_resident(state.wagon_position)
		r.standing = order
		workers.append(r)
	var start := 7.0 * 60.0
	people.skip_to(start)
	var days: int = main.catalog.days_per_season * 6
	for day in days + 1:
		for minute in 1440:
			var now := day * 1440.0 + minute
			if now <= start:
				continue
			if int(now / 1440.0) != state.day:
				state.new_day(day)
			people.advance(now - people.total_minutes)
		if day % 5 == 4:
			var fed: Array = workers.filter(func(r: RefCounted) -> bool: return people.residents.has(r.id) and r.fed_day >= day - 1)
			print("tag %2d: getreide %d, mehl %d, brot %d, gemüse %d, verpflegung %d, satt %d/%d, leute %d | felder %s" % [
				day + 1, state.stock("getreide"), state.stock("mehl"), state.stock("brot"), state.stock("gemuese"),
				state.stock("verpflegung"), fed.size(), workers.size(), people.count(),
				", ".join(fields.map(func(id: int) -> String: return state.sites[id].field.stage))])
			var savings := 0.0
			for r: RefCounted in workers:
				savings += r.money
			print("        kasse %.2f, erspartes %.2f, gestern %s, preis brot %.2f" % [state.money, savings, state.ledger.yesterday, state.price("brot")])
	quit()
