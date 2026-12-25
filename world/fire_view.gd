extends Node3D
## zeigt, was brennt: flammen, rauch und licht über dem haus. liest nur den zustand der welt.

const LOOK_EVERY := 0.25
const LIGHT_RANGE := 26.0

var state: RefCounted
## für die höhe, auf der ein haus steht
var view: Node3D
## tageslicht 0–1: rauch leuchtet nachts nicht
var daylight := 1.0

var _fires := {}
var _wait := 0.0
var _time := 0.0
var _flame_material := _material(BaseMaterial3D.BLEND_MODE_MIX)
var _smoke_material := _material(BaseMaterial3D.BLEND_MODE_MIX)


func count() -> int:
	return _fires.size()


func _process(delta: float) -> void:
	_time += delta
	var gray := lerpf(0.12, 1.0, daylight)
	_smoke_material.albedo_color = Color(gray, gray, gray)
	for id: int in _fires:
		_fires[id].light.light_energy = _fires[id].bright * (0.85 + 0.15 * sin(_time * 13.0 + id) * sin(_time * 7.3))
	_wait -= delta
	if _wait > 0.0 and not _fires.keys().any(_gone):
		return
	_wait = LOOK_EVERY if not _fires.is_empty() else 0.0
	for id: int in _fires.keys():
		if _gone(id):
			_fires[id].node.queue_free()
			_fires.erase(id)
	for site: RefCounted in state.burning():
		if not _fires.has(site.id):
			_fires[site.id] = _add(site)
		_show(_fires[site.id], site.burning)


func _gone(id: int) -> bool:
	return not state.sites.has(id) or state.sites[id].burning <= 0.0


func _show(fire: Dictionary, strength: float) -> void:
	fire.flames.amount_ratio = clampf(0.15 + strength, 0.0, 1.0)
	fire.smoke.amount_ratio = clampf(0.3 + strength, 0.0, 1.0)
	fire.flames.scale = Vector3.ONE * lerpf(0.55, 1.0, strength)
	fire.bright = 1.0 + 5.0 * strength
	var wind := float(state.weather.look().wind)
	fire.smoke.process_material.gravity = Vector3(0.4 + 1.6 * wind, 0.0, 0.15 + 0.5 * wind)


func _add(site: RefCounted) -> Dictionary:
	var size: Array = state.catalog.buildings[site.building].size
	var node := Node3D.new()
	node.position = Vector3(site.position.x, view.base_height(site.building, site.position, site.yaw), site.position.y)
	node.rotation.y = site.yaw
	add_child(node)
	var flames := _particles(node, _flame_material, 160, 1.0, Vector3(size[0] * 0.5, 1.3, size[1] * 0.5))
	flames.position.y = 1.9
	var heat: ParticleProcessMaterial = flames.process_material
	heat.initial_velocity_min = 1.6
	heat.initial_velocity_max = 3.4
	heat.scale_min = 0.8
	heat.scale_max = 1.9
	heat.color_ramp = _ramp([Color(1.0, 0.85, 0.35, 0.0), Color(1.0, 0.72, 0.18, 0.95), Color(0.95, 0.32, 0.05, 0.8), Color(0.35, 0.08, 0.02, 0.0)])
	heat.scale_curve = _curve(1.0, 0.25)
	var smoke := _particles(node, _smoke_material, 170, 11.0, Vector3(size[0] * 0.35, 0.5, size[1] * 0.35))
	smoke.position.y = 3.4
	var air: ParticleProcessMaterial = smoke.process_material
	air.initial_velocity_min = 2.0
	air.initial_velocity_max = 3.2
	air.scale_min = 3.0
	air.scale_max = 5.0
	air.color_ramp = _ramp([Color(0.1, 0.09, 0.08, 0.0), Color(0.13, 0.12, 0.11, 0.8), Color(0.27, 0.26, 0.25, 0.55), Color(0.45, 0.45, 0.45, 0.0)])
	air.scale_curve = _curve(0.5, 2.2)
	# rauch zieht mit dem wind, nicht mit dem haus
	smoke.rotation.y = -site.yaw
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.22)
	light.omni_range = LIGHT_RANGE
	light.position.y = 3.6
	node.add_child(light)
	return {"node": node, "flames": flames, "smoke": smoke, "light": light, "bright": 1.0}


func _particles(parent: Node3D, material: StandardMaterial3D, amount: int, lifetime: float, box: Vector3) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = lifetime
	particles.preprocess = minf(lifetime, 4.0)
	# mit dem haus verschoben, damit der wandernde nullpunkt nichts verreißt
	particles.local_coords = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3(-12, -4, -12), Vector3(60, 45, 40))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = box
	process.direction = Vector3.UP
	process.spread = 12.0
	process.gravity = Vector3.ZERO
	particles.process_material = process
	var quad := QuadMesh.new()
	quad.material = material
	particles.draw_pass_1 = quad
	parent.add_child(particles)
	return particles


static func _material(blend: BaseMaterial3D.BlendMode) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = blend
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	var soft := GradientTexture2D.new()
	soft.width = 64
	soft.height = 64
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	material.albedo_texture = soft
	return material


static func _ramp(colors: Array) -> GradientTexture1D:
	var ramp := GradientTexture1D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.offsets = PackedFloat32Array([0.0, 0.15, 0.55, 1.0])
	ramp.gradient.colors = PackedColorArray(colors)
	return ramp


static func _curve(from: float, to: float) -> CurveTexture:
	var texture := CurveTexture.new()
	texture.curve = Curve.new()
	texture.curve.max_value = maxf(from, to)
	texture.curve.add_point(Vector2(0.0, from))
	texture.curve.add_point(Vector2(1.0, to))
	return texture
