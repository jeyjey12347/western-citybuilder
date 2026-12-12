extends CharacterBody3D
## planwagen mit zwei ochsen (platzhalter). vorne ist +x.

const Shapes = preload("res://world/shapes.gd")


func _init() -> void:
	collision_layer = Shapes.WORLD
	collision_mask = Shapes.WORLD
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	set_meta("target", {"kind": "wagon"})


func _ready() -> void:
	var wood := Color(0.45, 0.3, 0.17)
	Shapes.box(self, Vector3(3.4, 0.6, 1.6), Vector3(0.0, 0.95, 0.0), wood)
	var cover := Shapes.cylinder(self, 0.85, 2.8, Vector3(-0.2, 1.55, 0.0), Color(0.88, 0.85, 0.75))
	cover.rotation.z = PI / 2.0
	for x: float in [-1.2, 1.2]:
		for z: float in [-0.9, 0.9]:
			var wheel := Shapes.cylinder(self, 0.6, 0.12, Vector3(x, 0.6, z), Color(0.25, 0.17, 0.1))
			wheel.rotation.x = PI / 2.0
	Shapes.box(self, Vector3(2.2, 0.1, 0.1), Vector3(2.7, 0.85, 0.0), wood)
	for z: float in [-0.55, 0.55]:
		var hide := Color(0.36, 0.25, 0.18)
		Shapes.box(self, Vector3(1.5, 0.75, 0.6), Vector3(3.3, 0.95, z), hide)
		Shapes.box(self, Vector3(0.45, 0.45, 0.4), Vector3(4.25, 1.15, z), hide)
		for x: float in [2.75, 3.85]:
			Shapes.box(self, Vector3(0.16, 0.6, 0.16), Vector3(x, 0.3, z), hide)
	# der kollisionskörper hängt knapp über dem boden
	Shapes.collider(self, Vector3(3.6, 1.8, 2.0), Vector3(0.0, 1.4, 0.0))
	Shapes.collider(self, Vector3(2.6, 1.2, 1.6), Vector3(3.2, 1.1, 0.0))
