extends Node3D
## zeigt das wetter: weiche übergänge für den himmel, regen und schnee um die kamera, blitze,
## dazu schneedecke, nässe und eis als globale shaderwerte für boden, bäume und bach.

const Weather = preload("res://sim/weather.gd")

## kantenlänge des kastens mit tropfen. muss 512 m glatt teilen, sonst springt er mit dem nullpunkt.
const BOX := 16.0
const DROPS := 6000
const FLAKES := 9000
## sekunden, bis ein wechsel zu zwei dritteln zu sehen ist
const EASE := 6.0
const GLOBALS: Array[String] = ["snow_cover", "ground_wet", "creek_ice", "creek_flood"]
const SHADER := """
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec3 travel;
uniform vec3 fall = vec3(0.0, -1.0, 0.0);
uniform float box = 16.0;
uniform float share = 0.0;
uniform vec2 size = vec2(0.012, 0.45);
uniform float sway = 0.0;
uniform vec4 tint : source_color = vec4(0.8, 0.85, 0.92, 0.42);
uniform float light = 1.0;
// dach über dem kopf: mitte, halbe größe, drehung; darunter fällt nichts
uniform vec4 roof = vec4(0.0);
uniform float roof_yaw = 0.0;

varying float strength;

void vertex() {
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	vec3 start = INSTANCE_CUSTOM.xyz * box;
	start += vec3(sin(TIME * 1.3 + INSTANCE_CUSTOM.w * 40.0), 0.0, cos(TIME * 1.1 + INSTANCE_CUSTOM.w * 70.0)) * sway;
	vec3 at = mod(start + travel - eye + box * 0.5, box) - box * 0.5;
	float gap = length(at);
	// nur so viele, wie das wetter will; ganz nah und am rand des kastens weich weg
	strength = step(INSTANCE_CUSTOM.w, share) * smoothstep(0.4, 1.2, gap) * (1.0 - smoothstep(box * 0.36, box * 0.5, gap));
	vec3 world = eye + at;
	vec2 inside = world.xz - roof.xy;
	inside = vec2(cos(roof_yaw) * inside.x - sin(roof_yaw) * inside.y, sin(roof_yaw) * inside.x + cos(roof_yaw) * inside.y);
	if (roof.z > 0.0 && abs(inside.x) < roof.z && abs(inside.y) < roof.w) {
		strength = 0.0;
	}
	vec3 along = -normalize(fall);
	vec3 across = normalize(cross(along, normalize(at + vec3(0.0001))));
	if (size.x == size.y) {
		along = normalize(cross(normalize(at + vec3(0.0001)), across));
	}
	world += (across * VERTEX.x * size.x + along * VERTEX.y * size.y) * step(0.001, strength);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float edge = size.x == size.y ? 1.0 - smoothstep(0.25, 0.5, length(UV - 0.5)) : 1.0 - abs(UV.x - 0.5) * 2.0;
	ALBEDO = tint.rgb * light;
	ALPHA = tint.a * edge * strength;
}
"""

## geglättete werte: cloud, wind, rain, snow, fog, flash
var now := {"cloud": 0.12, "wind": 0.1, "rain": 0.0, "snow": 0.0, "fog": 0.0, "flash": 0.0}
var drops: MultiMeshInstance3D
var flakes: MultiMeshInstance3D
## wohin der weltursprung gerade verschoben ist (für das dach)
var shift := Vector3.ZERO

var _drop_material := ShaderMaterial.new()
var _flake_material := ShaderMaterial.new()
var _travel_drops := Vector3.ZERO
var _travel_flakes := Vector3.ZERO
var _until_flash := 8.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	var shader := Shader.new()
	shader.code = SHADER
	_drop_material.shader = shader
	_flake_material.shader = shader
	_flake_material.set_shader_parameter("size", Vector2(0.04, 0.04))
	_flake_material.set_shader_parameter("sway", 0.25)
	_flake_material.set_shader_parameter("tint", Color(0.95, 0.97, 1.0, 0.9))
	for material: ShaderMaterial in [_drop_material, _flake_material]:
		material.set_shader_parameter("box", BOX)
	drops = _cloud_of(DROPS, _drop_material)
	flakes = _cloud_of(FLAKES, _flake_material)


func _cloud_of(count: int, material: ShaderMaterial) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.material = material
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = count
	var random := RandomNumberGenerator.new()
	random.seed = 1865
	for i in count:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(random.randf(), random.randf(), random.randf(), (i + 0.5) / count))
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# die lage entsteht erst im shader: nie wegen des umrisses ausblenden
	node.custom_aabb = AABB(Vector3(-20000, -20000, -20000), Vector3(40000, 40000, 40000))
	node.visible = false
	add_child(node)
	return node


## nach einem zeitsprung sofort das neue wetter zeigen.
func settle(weather: Weather) -> void:
	var look := weather.look()
	for key: String in ["cloud", "wind", "rain", "snow", "fog"]:
		now[key] = float(look[key])
	now.flash = 0.0
	_share_ground(weather)


## `day` = helligkeit 0–1, `roof` = gebäude über dem kopf: [mitte, größe, drehung] oder null.
func update(delta: float, weather: Weather, day: float, roof: Variant) -> void:
	var look := weather.look()
	var share := 1.0 - exp(-delta / EASE)
	for key: String in ["cloud", "wind", "rain", "snow", "fog"]:
		now[key] = lerpf(now[key], float(look[key]), share)
	_flash(delta, weather.kind == "gewitter")
	var wind := Vector3(0.8, 0.0, 0.35) * float(now.wind)
	_fall(drops, _drop_material, now.rain, wind * 6.0 + Vector3(0.0, -9.0, 0.0), delta, day)
	_fall(flakes, _flake_material, now.snow, wind * 9.0 + Vector3(0.0, -1.3, 0.0), delta, day)
	var cover := Vector4.ZERO
	var turn := 0.0
	if roof != null:
		cover = Vector4(roof[0].x + shift.x, roof[0].y + shift.z, roof[1].x / 2.0 + 0.2, roof[1].y / 2.0 + 0.2)
		turn = roof[2]
	for material: ShaderMaterial in [_drop_material, _flake_material]:
		material.set_shader_parameter("roof", cover)
		material.set_shader_parameter("roof_yaw", turn)
	_share_ground(weather)


func _fall(node: MultiMeshInstance3D, material: ShaderMaterial, amount: float, speed: Vector3, delta: float, day: float) -> void:
	node.visible = amount > 0.01
	if not node.visible:
		return
	var travel := _travel_drops if node == drops else _travel_flakes
	travel = (travel + speed * delta).posmod(BOX)
	if node == drops:
		_travel_drops = travel
	else:
		_travel_flakes = travel
	material.set_shader_parameter("travel", travel)
	material.set_shader_parameter("fall", speed)
	material.set_shader_parameter("share", amount)
	material.set_shader_parameter("light", lerpf(0.12, 1.0, day))


func _flash(delta: float, storm: bool) -> void:
	now.flash = maxf(now.flash - delta * 3.5, 0.0)
	if not storm:
		return
	_until_flash -= delta
	if _until_flash <= 0.0:
		_until_flash = _rng.randf_range(7.0, 28.0)
		now.flash = _rng.randf_range(0.5, 1.0)


## schneedecke ab 12 cm geschlossen.
func _share_ground(weather: Weather) -> void:
	RenderingServer.global_shader_parameter_set("snow_cover", clampf(weather.snow / 12.0, 0.0, 1.0))
	RenderingServer.global_shader_parameter_set("ground_wet", weather.wet)
	RenderingServer.global_shader_parameter_set("creek_ice", weather.ice)
	# schon unter der schwelle steigt er sichtbar
	RenderingServer.global_shader_parameter_set("creek_flood", clampf((weather.flow - Weather.FLOOD * 0.6) / (Weather.FLOOD * 0.4 + 0.6), 0.0, 1.0))
