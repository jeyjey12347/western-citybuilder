extends RefCounted
## revolver und repetiergewehr in der hand, gebaut wie rifle_model.gd: der ursprung ist die kerbe der kimme,
## die spitze des korns liegt auf y = 0. beim perkussionsrevolver von colt ist die kerbe im hahn die kimme.

const RifleModel = preload("res://world/rifle_model.gd")

static var _brass_material: StandardMaterial3D


## `metal_cartridges`: colt 1873 mit steg über der trommel statt ladehebel unter dem lauf.
static func revolver(metal_cartridges: bool) -> Node3D:
	var gun := Node3D.new()
	gun.name = "Revolver"
	var steel := RifleModel._steel()
	var dark := RifleModel._dark()
	var wood := RifleModel._wood()
	RifleModel._cylinder(gun, 0.0085, 0.2, Vector3(0.0, -0.0225, -0.205), steel)
	RifleModel._cylinder(gun, 0.021, 0.05, Vector3(0.0, -0.034, -0.075), steel)
	RifleModel._box(gun, Vector3(0.022, 0.014, 0.1), Vector3(0.0, -0.062, -0.06), steel)
	RifleModel._box(gun, Vector3(0.022, 0.05, 0.03), Vector3(0.0, -0.042, -0.03), steel)
	RifleModel._box(gun, Vector3(0.02, 0.028, 0.02), Vector3(0.0, -0.04, -0.112), steel)
	if metal_cartridges:
		RifleModel._box(gun, Vector3(0.014, 0.006, 0.09), Vector3(0.0, -0.0115, -0.07), steel)
		RifleModel._cylinder(gun, 0.004, 0.13, Vector3(0.011, -0.036, -0.19), steel)
	else:
		RifleModel._box(gun, Vector3(0.01, 0.01, 0.17), Vector3(0.0, -0.042, -0.2), steel)
	# griff, bügel und abzug
	RifleModel._box(gun, Vector3(0.03, 0.1, 0.036), Vector3(0.0, -0.105, 0.008), wood, 18.0)
	RifleModel._box(gun, Vector3(0.008, 0.004, 0.05), Vector3(0.0, -0.096, -0.055), _brass())
	RifleModel._box(gun, Vector3(0.008, 0.028, 0.004), Vector3(0.0, -0.082, -0.08), _brass())
	RifleModel._box(gun, Vector3(0.004, 0.02, 0.004), Vector3(0.0, -0.08, -0.055), dark)
	# hahn mit kerbe
	RifleModel._box(gun, Vector3(0.012, 0.026, 0.012), Vector3(0.0, -0.023, -0.004), dark)
	for side: float in [-1.0, 1.0]:
		RifleModel._box(gun, Vector3(0.004, 0.01, 0.006), Vector3(side * 0.005, -0.004, -0.002), dark)
	_front_sight(gun, 0.013, -0.3)
	return gun


## henry: messingkasten, achtkantiger lauf, darunter das röhrenmagazin, kein vorderschaft.
static func repeater() -> Node3D:
	var gun := Node3D.new()
	gun.name = "Repetiergewehr"
	var steel := RifleModel._steel()
	var dark := RifleModel._dark()
	var wood := RifleModel._wood()
	RifleModel._box(gun, Vector3(0.022, 0.022, 0.6), Vector3(0.0, -0.045, -0.38), steel)
	RifleModel._cylinder(gun, 0.009, 0.58, Vector3(0.0, -0.066, -0.37), steel)
	RifleModel._box(gun, Vector3(0.034, 0.085, 0.22), Vector3(0.0, -0.082, 0.03), _brass())
	RifleModel._box(gun, Vector3(0.034, 0.075, 0.18), Vector3(0.0, -0.095, 0.21), wood, -8.0)
	RifleModel._box(gun, Vector3(0.038, 0.12, 0.24), Vector3(0.0, -0.13, 0.4), wood, -8.0)
	RifleModel._box(gun, Vector3(0.04, 0.13, 0.01), Vector3(0.0, -0.145, 0.525), _brass(), -8.0)
	# unterhebel und hahn
	RifleModel._box(gun, Vector3(0.012, 0.006, 0.16), Vector3(0.0, -0.152, 0.1), steel, -8.0)
	RifleModel._box(gun, Vector3(0.01, 0.036, 0.006), Vector3(0.0, -0.138, 0.02), steel)
	RifleModel._box(gun, Vector3(0.01, 0.02, 0.018), Vector3(0.0, -0.035, 0.13), dark, -25.0)
	RifleModel._box(gun, Vector3(0.022, 0.018, 0.02), Vector3(0.0, -0.026, -0.12), dark)
	for side: float in [-1.0, 1.0]:
		RifleModel._box(gun, Vector3(0.007, 0.022, 0.006), Vector3(side * 0.0085, -0.011, -0.12), dark)
	_front_sight(gun, 0.034, -0.66)
	return gun


static func _front_sight(gun: Node3D, height: float, z: float) -> void:
	var blade := RifleModel._box(gun, Vector3(0.004, height, 0.012), Vector3(0.0, -height / 2.0, z), RifleModel._dark())
	blade.name = "Korn"


static func _brass() -> StandardMaterial3D:
	if _brass_material == null:
		_brass_material = StandardMaterial3D.new()
		_brass_material.albedo_color = Color(0.72, 0.55, 0.24)
		_brass_material.roughness = 0.4
		_brass_material.metallic = 0.5
	return _brass_material
