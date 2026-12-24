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
## dunst bei klarem wetter
const HAZE := 0.00016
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
const SKY_SHADER := """
shader_type sky;

uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 cloud_bright : source_color;
uniform vec3 cloud_dark : source_color;
uniform float cloud = 0.1;
uniform float haze = 0.0;
uniform float veil = 0.0;
uniform vec2 drift;
uniform sampler2D shapes : filter_linear_mipmap, repeat_enable;

void sky() {
	float height = max(EYEDIR.y, 0.0);
	vec3 color = mix(horizon, top, 1.0 - pow(1.0 - height, 4.0));
	if (LIGHT0_ENABLED) {
		float toward = dot(EYEDIR, LIGHT0_DIRECTION);
		float disk = smoothstep(0.99985, 0.9999, toward);
		float glow = pow(max(toward, 0.0), 400.0) * 0.5 + pow(max(toward, 0.0), 12.0) * 0.12;
		color += LIGHT0_COLOR * (disk * 4.0 + glow) * min(LIGHT0_ENERGY, 1.0) * (1.0 - smoothstep(0.5, 0.95, cloud));
	}
	if (EYEDIR.y > 0.0 && !AT_CUBEMAP_PASS) {
		vec2 at = EYEDIR.xz / (EYEDIR.y + 0.12) * 0.16;
		float big = texture(shapes, at + drift).r;
		float small = texture(shapes, at * 3.1 + drift * 1.7).r;
		float shape = big * 0.72 + small * 0.28;
		float edge = 1.0 - cloud * 0.92;
		float cover = smoothstep(edge - 0.02, edge + 0.2, shape + smoothstep(0.7, 1.0, cloud) * 0.5);
		vec3 body = mix(cloud_bright, cloud_dark, clamp((shape - edge) * 1.6 + smoothstep(0.55, 1.0, cloud) * 0.5, 0.0, 1.0));
		color = mix(color, body, cover * smoothstep(0.0, 0.12, EYEDIR.y));
	} else if (EYEDIR.y > 0.0) {
		color = mix(color, mix(cloud_bright, cloud_dark, 0.5), cloud * 0.8);
	}
	// unten verschwimmt der himmel im selben dunst wie die berge davor
	float low = veil * (1.0 - smoothstep(0.06, 0.4, EYEDIR.y));
	COLOR = mix(color, horizon, max(haze, low));
}
"""

## so schnell ziehen die wolken (kacheln je sekunde bei vollem wind)
const DRIFT := 0.006

var _sky_material := ShaderMaterial.new()
var _drift := Vector2.ZERO
var _wind := 0.1


func _init() -> void:
	var shader := Shader.new()
	shader.code = SKY_SHADER
	_sky_material.shader = shader
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.012
	noise.fractal_octaves = 5
	var shapes := noise.get_seamless_image(256, 256)
	shapes.generate_mipmaps()
	_sky_material.set_shader_parameter("shapes", ImageTexture.create_from_image(shapes))
	var sky := Sky.new()
	sky.sky_material = _sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	# dünner dunst: die berge in 5 bis 7 km entfernung bleiben blass zu sehen
	environment.fog_density = HAZE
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


## `weather`: geglättete werte aus world/weather_view.gd (cloud, fog, wind, flash); leer = klar.
func update(hour: float, season: Dictionary, weather: Dictionary = {}) -> void:
	var cloud: float = weather.get("cloud", 0.12)
	var fog: float = weather.get("fog", 0.0)
	var flash: float = weather.get("flash", 0.0)
	_wind = weather.get("wind", 0.1)
	var gloom := smoothstep(0.4, 1.0, cloud)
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
	sun.light_energy = 1.2 * day * lerpf(1.0, 0.16, gloom)
	sun.visible = day > 0.0
	moon.light_energy = 0.22 * (1.0 - day) * lerpf(1.0, 0.25, gloom)
	moon.visible = day < 1.0
	_update_moon(hour, season, day)
	_moon_material.set_shader_parameter("strength", (1.0 - day) * (1.0 - gloom))

	environment.ambient_light_color = Color(0.35, 0.43, 0.68).lerp(Color(0.4, 0.44, 0.54), 0.3 + 0.7 * gloom).lerp(Color(0.75, 0.78, 0.82), day)
	# bei bedecktem himmel kommt das licht von überall
	environment.ambient_light_energy = lerpf(0.45, 0.6, day) * lerpf(1.0, 1.25, gloom * day) * lerpf(1.0, 0.75, gloom * (1.0 - day)) + flash * 1.6
	var top := Color(0.015, 0.02, 0.06).lerp(Color(0.3, 0.52, 0.85), day)
	var horizon := Color(0.04, 0.05, 0.1).lerp(Color(0.72, 0.8, 0.9), day)
	horizon = horizon.lerp(Color(0.95, 0.55, 0.3), low * day * (1.0 - day * 0.5) * (1.0 - gloom))
	var grey := Color(0.03, 0.035, 0.05).lerp(Color(0.6, 0.64, 0.69), day)
	horizon = horizon.lerp(grey, gloom * 0.85)
	top = top.lerp(grey.darkened(0.2), gloom)
	var bright := Color(0.05, 0.06, 0.09).lerp(Color(0.96, 0.96, 0.97), day).lerp(Color(0.95, 0.6, 0.42), low * day * (1.0 - gloom) * 0.6)
	var dark := Color(0.025, 0.03, 0.045).lerp(Color(0.5, 0.54, 0.6), day)
	for color: Array in [["top", top], ["horizon", horizon], ["cloud_bright", bright], ["cloud_dark", dark]]:
		_sky_material.set_shader_parameter(color[0], (color[1] as Color).lerp(Color(0.85, 0.88, 1.0), flash * 0.5))
	_sky_material.set_shader_parameter("cloud", cloud)
	_sky_material.set_shader_parameter("drift", _drift)
	# im dichten nebel verschwindet auch der himmel
	_sky_material.set_shader_parameter("haze", smoothstep(0.004, 0.02, fog))
	_sky_material.set_shader_parameter("veil", maxf(smoothstep(0.0, 0.0006, fog), gloom * 0.6))
	environment.fog_density = HAZE + fog
	environment.fog_light_color = horizon


func _process(delta: float) -> void:
	_drift = (_drift + Vector2(0.8, 0.35) * DRIFT * (0.15 + _wind) * delta).posmod(1.0)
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
