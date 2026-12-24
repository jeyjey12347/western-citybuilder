extends SceneTree
## misst ohne grafik, was das nachladen des tals den hauptlauf kostet: zwei galopp-strecken von 800 m.
## aufruf: godot --headless --path . -s res://tools/tal_lauf.gd
## die übertragung an die grafikkarte ist hier nicht dabei.

const Terrain = preload("res://world/terrain.gd")
const LandPaint = preload("res://world/land_paint.gd")
const Valley = preload("res://world/valley.gd")

const FRAME := 1.0 / 120.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var valley := Valley.new()
	root.add_child(valley)
	valley.setup(Terrain.new(), LandPaint.new(), StandardMaterial3D.new(), true)
	for way: Array in [["prärie", Vector2(1500, -600), Vector2(0, -1)], ["hangwald", Vector2(4200, 100), Vector2(1, 0)]]:
		var at: Vector2 = way[1]
		var start := Time.get_ticks_msec()
		while true:
			valley.update(at)
			if valley.settled():
				break
			OS.delay_msec(4)
		print("%s: erstes laden %d ms" % [way[0], Time.get_ticks_msec() - start])
		var times: Array[float] = []
		var missing := 0
		for i in int(800.0 / 10.0 / FRAME):
			at += way[2] * 10.0 * FRAME
			var before := Time.get_ticks_usec()
			if not valley.near.has_ground(at):
				missing += 1
			valley.update(at)
			var spent := (Time.get_ticks_usec() - before) / 1000.0
			times.append(spent)
			OS.delay_usec(maxi(int(FRAME * 1000000.0 - spent * 1000.0), 0))
			if i % 200 == 0:
				await process_frame
		times.sort()
		var sum := 0.0
		for t in times:
			sum += t
		print("  galopp 800 m: im mittel %.3f ms je bild, 99 %% unter %.2f ms, 99,9 %% unter %.2f ms, längstes %.2f ms, boden fehlte %d-mal" % [
			sum / times.size(), times[int(times.size() * 0.99)], times[int(times.size() * 0.999)], times[-1], missing])
	valley.free()
	quit()
