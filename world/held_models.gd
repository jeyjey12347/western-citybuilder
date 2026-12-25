extends RefCounted
## was die figur in der hand sieht: werkzeuge als einfache formen (platzhalter), das gewehr aus rifle_model.

const Shapes = preload("res://world/shapes.gd")
const RifleModel = preload("res://world/rifle_model.gd")
const GunModels = preload("res://world/gun_models.gd")

const WOOD := Color(0.5, 0.34, 0.19)
const STEEL := Color(0.4, 0.41, 0.45)


## ein modell für den gegenstand, oder null, wenn es keins gibt. werkzeuge haben ihren ursprung am griff.
static func build(id: String) -> Node3D:
	var model := Node3D.new()
	match id:
		"axt":
			Shapes.box(model, Vector3(0.05, 0.7, 0.05), Vector3(0.0, 0.2, 0.0), WOOD)
			Shapes.box(model, Vector3(0.22, 0.12, 0.05), Vector3(-0.08, 0.5, 0.0), STEEL)
		"hammer":
			Shapes.box(model, Vector3(0.045, 0.45, 0.045), Vector3(0.0, 0.1, 0.0), WOOD)
			Shapes.box(model, Vector3(0.16, 0.08, 0.08), Vector3(0.0, 0.34, 0.0), STEEL)
		"saege":
			Shapes.box(model, Vector3(0.04, 0.11, 0.05), Vector3(0.0, 0.0, 0.0), WOOD)
			Shapes.box(model, Vector3(0.012, 0.1, 0.62), Vector3(0.0, 0.08, -0.31), STEEL)
		"schaufel":
			Shapes.box(model, Vector3(0.045, 0.85, 0.045), Vector3(0.0, 0.2, 0.0), WOOD)
			Shapes.box(model, Vector3(0.2, 0.28, 0.025), Vector3(0.0, 0.72, 0.0), STEEL)
		"spitzhacke":
			Shapes.box(model, Vector3(0.045, 0.85, 0.045), Vector3(0.0, 0.2, 0.0), WOOD)
			Shapes.box(model, Vector3(0.56, 0.05, 0.05), Vector3(0.0, 0.64, 0.0), STEEL)
		"gewehr":
			model.free()
			return RifleModel.build()
		"revolver", "patronenrevolver":
			model.free()
			return GunModels.revolver(id == "patronenrevolver")
		"repetiergewehr":
			model.free()
			return GunModels.repeater()
		_:
			model.free()
			return null
	for child in model.get_children():
		(child as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return model
