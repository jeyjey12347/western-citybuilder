extends Node3D
## himmel, sonne und mondlicht. osten ist +x, süden +z.

const Daylight = preload("res://sim/daylight.gd")

var sun := DirectionalLight3D.new()
var moon := DirectionalLight3D.new()
var environment := Environment.new()
var moon_disk := MeshInstance3D.new()
## richtung vom betrachter zum mond.
var moon_direction := Vector3.UP

## hinter den bergen am rand des tals
const MOON_DISTANCE := 11000.0
const MOON_DEGREES := 3.0
const MOON_PEAK := deg_to_rad(36.0)
const MOON_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, blend_mix;

uniform float strength = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	float radius = length(UV - vec2(0.5)) * 2.0;
	float disk = 1.0 - smoothstep(0.62, 0.66, radius);
	float halo = (1.0 - smoothstep(0.64, 1.0, radius)) * 0.18;
	float spots = smoothstep(0.45, 0.75, noise(UV * 7.0) * 0.65 + noise(UV * 17.0) * 0.35);
	vec3 face = mix(vec3(0.93, 0.93, 0.86), vec3(0.62, 0.64, 0.66), spots);
	ALBEDO = mix(vec3(0.55, 0.65, 0.95), face, disk);
	ALPHA = max(disk, halo) * strength;
}
"""

var _moon_material := ShaderMaterial.new()
var _sky_material := ProceduralSkyMaterial.new()


func _init() -> void:
	var sky := Sky.new()
	sky.sky_material = _sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	# dünner dunst: die berge in 5 bis 7 km entfernung bleiben blass zu sehen
	environment.fog_density = 0.00016
	environment.fog_sky_affect = 0.0
	var holder := WorldEnvironment.new()
	holder.environment = environment
	add_child(holder)

	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	add_child(sun)
	moon.light_color = Color(0.55, 0.65, 0.95)
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(moon)
	_build_moon_disk()


func update(hour: float, season: Dictionary) -> void:
	var elevation := Daylight.sun_elevation(hour, season)
	var day := Daylight.factor(elevation)
	var progress := (hour - float(season.sunrise)) / (float(season.sunset) - float(season.sunrise))
	# osten -> süden -> westen
	var azimuth := PI * clampf(progress, -0.1, 1.1)
	var height := deg_to_rad(elevation)
	var toward_sun := Vector3(cos(azimuth) * cos(height), sin(height), sin(azimuth) * cos(height)).normalized()
	sun.look_at_from_position(Vector3.ZERO, -toward_sun, Vector3.UP if absf(toward_sun.y) < 0.99 else Vector3.RIGHT)

	var low := 1.0 - clampf(elevation / 20.0, 0.0, 1.0)
	sun.light_color = Color(1.0, 0.96, 0.9).lerp(Color(1.0, 0.6, 0.35), low)
	sun.light_energy = 1.2 * day
	sun.visible = day > 0.0
	moon.light_energy = 0.22 * (1.0 - day)
	moon.visible = day < 1.0
	_update_moon(hour, season, day)

	environment.ambient_light_color = Color(0.35, 0.43, 0.68).lerp(Color(0.75, 0.78, 0.82), day)
	environment.ambient_light_energy = lerpf(0.45, 0.6, day)
	var top := Color(0.015, 0.02, 0.06).lerp(Color(0.3, 0.52, 0.85), day)
	var horizon := Color(0.04, 0.05, 0.1).lerp(Color(0.72, 0.8, 0.9), day)
	horizon = horizon.lerp(Color(0.95, 0.55, 0.3), low * day * (1.0 - day * 0.5))
	_sky_material.sky_top_color = top
	_sky_material.sky_horizon_color = horizon
	_sky_material.ground_horizon_color = horizon
	# hinter dem rand des tals sieht man nur dunst, keine dunkle kante
	_sky_material.ground_bottom_color = horizon
	environment.fog_light_color = horizon


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not moon_disk.visible:
		return
	var at := camera.global_position + moon_direction * MOON_DISTANCE
	var up := Vector3.UP if absf(moon_direction.y) < 0.99 else Vector3.RIGHT
	moon_disk.look_at_from_position(at, camera.global_position, up, true)


## der mond geht bei sonnenuntergang im osten auf und bei sonnenaufgang im westen unter.
func _update_moon(hour: float, season: Dictionary, day: float) -> void:
	var night_length := 24.0 - (float(season.sunset) - float(season.sunrise))
	var progress := fposmod(hour - float(season.sunset), 24.0) / night_length
	var up := progress <= 1.0
	moon_disk.visible = up and day < 1.0
	if up:
		var azimuth := PI * progress
		var height := sin(PI * progress) * MOON_PEAK
		moon_direction = Vector3(cos(azimuth) * cos(height), sin(height), sin(azimuth) * cos(height)).normalized()
	_moon_material.set_shader_parameter("strength", 1.0 - day)
	# knapp über dem horizont würden die schatten endlos, deshalb mindestens 10 grad
	var light := Vector3(moon_direction.x, maxf(moon_direction.y, 0.17), moon_direction.z).normalized()
	moon.look_at_from_position(Vector3.ZERO, -light, Vector3.UP if absf(light.y) < 0.99 else Vector3.RIGHT)


func _build_moon_disk() -> void:
	var quad := QuadMesh.new()
	# deutlich grösser als in echt, damit man ihn gut sieht
	var size := 2.0 * MOON_DISTANCE * tan(deg_to_rad(MOON_DEGREES / 2.0))
	quad.size = Vector2(size, size)
	var shader := Shader.new()
	shader.code = MOON_SHADER
	_moon_material.shader = shader
	quad.material = _moon_material
	moon_disk.mesh = quad
	moon_disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	moon_disk.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	moon_disk.visible = false
	add_child(moon_disk)
