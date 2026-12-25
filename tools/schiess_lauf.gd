extends SceneTree
## treffsicherheit je waffe: ruhig gezielt auf ein wapiti und auf die zielscheibe.
## aufruf: godot --headless --path . -s res://tools/schiess_lauf.gd -- [schuss=400]

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Gun = preload("res://sim/gun.gd")


func _initialize() -> void:
	var shots := 400
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("schuss="):
			shots = int(arg.get_slice("=", 1))
	var state := WorldState.new(Catalog.load_default())
	state.wildlife.rng.seed = 1
	for id: String in state.catalog.weapons:
		var weapon: Dictionary = state.catalog.weapons[id]
		var line := "%-16s" % id
		for far: float in [10.0, 25.0, 50.0, 100.0, 200.0, 300.0]:
			for hip: bool in [false, true]:
				var hits := 0
				var rings := 0
				for i in shots:
					var aim := state.wildlife.scatter(Vector3.FORWARD, float(weapon.spread) * (float(weapon.hip) if hip else 1.0))
					var at := Vector2(aim.x, aim.y) / -aim.z * far
					hits += int(at.length() <= float(state.wildlife.species.wapiti.body) and far <= float(weapon.range))
					rings += Gun.ring(at)
				line += "  hüfte %3d %%" % (100 * hits / shots) if hip else " | %3d m: %3d %% ring %.1f" % [far, 100 * hits / shots, float(rings) / shots]
		print(line)
	quit()
