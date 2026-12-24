extends CharacterBody3D
## das reitpferd (platzhalter aus kästen): körper, kollision und bewegte beine. vorne ist +x.

const Shapes = preload("res://world/shapes.gd")

var _legs: Array[Node3D] = []
var _stride := 0.0


func _init() -> void:
	collision_layer = Shapes.WORLD
	collision_mask = Shapes.WORLD
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	set_meta("target", {"kind": "horse"})


func _ready() -> void:
	var coat := Color(0.42, 0.24, 0.13)
	var dark := Color(0.13, 0.09, 0.07)
	var leather := Color(0.3, 0.17, 0.09)
	Shapes.box(self, Vector3(1.5, 0.6, 0.5), Vector3(0.0, 1.2, 0.0), coat)
	# hals, mähne, kopf
	Shapes.box(self, Vector3(0.75, 0.34, 0.26), Vector3(0.93, 1.55, 0.0), coat, 48.0)
	Shapes.box(self, Vector3(0.7, 0.1, 0.08), Vector3(0.82, 1.72, 0.0), dark, 48.0)
	Shapes.box(self, Vector3(0.56, 0.24, 0.2), Vector3(1.36, 1.78, 0.0), coat, -28.0)
	for z: float in [-0.07, 0.07]:
		Shapes.box(self, Vector3(0.05, 0.14, 0.05), Vector3(1.15, 1.98, z), coat)
	Shapes.box(self, Vector3(0.1, 0.6, 0.1), Vector3(-0.82, 1.1, 0.0), dark, -14.0)
	# sattel und satteltaschen
	Shapes.box(self, Vector3(0.55, 0.1, 0.52), Vector3(-0.05, 1.54, 0.0), leather)
	Shapes.box(self, Vector3(0.08, 0.16, 0.16), Vector3(0.2, 1.64, 0.0), leather)
	for z: float in [-0.31, 0.31]:
		Shapes.box(self, Vector3(0.36, 0.34, 0.12), Vector3(-0.48, 1.24, z), leather)
	for x: float in [0.6, -0.6]:
		for z: float in [-0.17, 0.17]:
			var hip := Node3D.new()
			hip.position = Vector3(x, 0.95, z)
			add_child(hip)
			Shapes.box(hip, Vector3(0.15, 0.95, 0.13), Vector3(0.0, -0.47, 0.0), coat)
			Shapes.box(hip, Vector3(0.17, 0.12, 0.15), Vector3(0.0, -0.89, 0.0), dark)
			_legs.append(hip)
	# hängt knapp über dem boden, damit kleine unebenheiten nicht bremsen
	Shapes.collider(self, Vector3(1.9, 1.1, 0.6), Vector3(0.1, 1.15, 0.0))


## beine im takt des tempos; gibt zurück, wie weit der sattel gerade auf und ab geht.
func animate(delta: float, speed: float) -> float:
	var pace := absf(speed)
	_stride = fposmod(_stride + delta * signf(speed) * (2.2 + pace * 1.1) * PI if pace > 0.05 else 0.0, TAU)
	var reach := clampf(0.15 + pace * 0.06, 0.0, 0.65) if pace > 0.05 else 0.0
	for i in _legs.size():
		# über kreuz wie im trab, im galopp vorn und hinten zusammen
		var phase := (PI if i in [1, 2] else 0.0) if pace < 5.0 else (0.0 if i < 2 else PI * 0.8)
		_legs[i].rotation.z = sin(_stride + phase) * reach
	return absf(sin(_stride)) * clampf(pace * 0.008, 0.0, 0.06)
