extends RefCounted
## das gewehr in der hand, aus quadern und zylindern. der ursprung liegt mitten in der kimme (der visierkerbe);
## die visierlinie läuft von dort waagrecht (y = 0) nach vorn (-z) über die spitze des korns.
## so reicht es, den ursprung beim zielen vor das auge zu legen, damit kimme und korn im bildmittelpunkt stehen.

const GunTextures = preload("res://world/gun_textures.gd")

## länge vom ursprung bis zum korn, für tests und die lage beim zielen
const FRONT_SIGHT_Z := -0.80
const SIGHT_LINE_Y := 0.0

static var _wood_material: StandardMaterial3D
static var _steel_material: StandardMaterial3D
static var _dark_material: StandardMaterial3D


static func build() -> Node3D:
	var rifle := Node3D.new()
	rifle.name = "Gewehr"
	var wood := _wood()
	var steel := _steel()
	var dark := _dark()
	# lauf, über dem alles andere liegt
	_cylinder(rifle, 0.0115, 0.78, Vector3(0.0, -0.051, -0.49), steel)
	# schloss und kasten
	_box(rifle, Vector3(0.036, 0.07, 0.28), Vector3(0.0, -0.075, 0.0), steel)
	_box(rifle, Vector3(0.012, 0.035, 0.022), Vector3(0.0, -0.032, 0.14), dark, -18.0)
	# kolben: hals und schaft, hinten eine stahlkappe
	_box(rifle, Vector3(0.034, 0.08, 0.2), Vector3(0.0, -0.085, 0.2), wood)
	_box(rifle, Vector3(0.04, 0.13, 0.26), Vector3(0.0, -0.118, 0.43), wood, -7.0)
	_box(rifle, Vector3(0.042, 0.14, 0.01), Vector3(0.0, -0.12, 0.562), steel, -7.0)
	# vorderschaft mit drei bändern und ladestock
	_box(rifle, Vector3(0.034, 0.044, 0.46), Vector3(0.0, -0.074, -0.40), wood)
	for band_z in [-0.26, -0.42, -0.58]:
		_box(rifle, Vector3(0.04, 0.056, 0.012), Vector3(0.0, -0.07, band_z), steel)
	_cylinder(rifle, 0.004, 0.55, Vector3(0.0, -0.1, -0.38), steel)
	# abzug
	_box(rifle, Vector3(0.02, 0.008, 0.1), Vector3(0.0, -0.118, 0.04), steel)
	_box(rifle, Vector3(0.006, 0.03, 0.006), Vector3(0.0, -0.103, 0.03), dark)
	# kimme: zwei backen mit einer kerbe dazwischen
	_box(rifle, Vector3(0.026, 0.008, 0.03), Vector3(0.0, -0.036, -0.02), dark)
	_box(rifle, Vector3(0.008, 0.045, 0.006), Vector3(-0.0105, -0.0125, -0.02), dark)
	_box(rifle, Vector3(0.008, 0.045, 0.006), Vector3(0.0105, -0.0125, -0.02), dark)
	# korn: ein schmaler pfosten, dessen spitze genau auf der visierlinie liegt
	_box(rifle, Vector3(0.014, 0.01, 0.03), Vector3(0.0, -0.0345, FRONT_SIGHT_Z), dark)
	_box(rifle, Vector3(0.007, 0.0395, 0.007), Vector3(0.0, SIGHT_LINE_Y - 0.01975, FRONT_SIGHT_Z), dark)
	return rifle


static func _wood() -> StandardMaterial3D:
	if _wood_material == null:
		_wood_material = _textured(GunTextures.wood(), 0.85, 0.0)
	return _wood_material


static func _steel() -> StandardMaterial3D:
	if _steel_material == null:
		_steel_material = _textured(GunTextures.steel(), 0.55, 0.25)
	return _steel_material


static func _dark() -> StandardMaterial3D:
	if _dark_material == null:
		_dark_material = StandardMaterial3D.new()
		_dark_material.albedo_color = Color(0.05, 0.05, 0.06)
		_dark_material.roughness = 0.5
		_dark_material.metallic = 0.4
	return _dark_material


static func _textured(texture: Texture2D, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.roughness = roughness
	material.metallic = metallic
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * 5.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return material


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material, tilt_degrees: float = 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _place(parent, mesh, at, material, Vector3(deg_to_rad(tilt_degrees), 0.0, 0.0))


## zylinder, dessen achse nach vorn zeigt
static func _cylinder(parent: Node3D, radius: float, length: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 12
	mesh.rings = 1
	return _place(parent, mesh, at, material, Vector3(PI / 2.0, 0.0, 0.0))


static func _place(parent: Node3D, mesh: Mesh, at: Vector3, material: Material, turn: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.rotation = turn
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance
