extends Node3D
## himmel, sonne und mondlicht. osten ist +x, süden +z.

const Daylight = preload("res://sim/daylight.gd")

var sun := DirectionalLight3D.new()
var moon := DirectionalLight3D.new()
var environment := Environment.new()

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
	environment.fog_density = 0.0015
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
	moon.rotation = Vector3(deg_to_rad(-55.0), deg_to_rad(30.0), 0.0)
	add_child(moon)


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
	moon.light_energy = 0.12 * (1.0 - day)
	moon.visible = day < 1.0

	environment.ambient_light_color = Color(0.28, 0.35, 0.55).lerp(Color(0.75, 0.78, 0.82), day)
	environment.ambient_light_energy = lerpf(0.25, 0.6, day)
	var top := Color(0.015, 0.02, 0.06).lerp(Color(0.3, 0.52, 0.85), day)
	var horizon := Color(0.04, 0.05, 0.1).lerp(Color(0.72, 0.8, 0.9), day)
	horizon = horizon.lerp(Color(0.95, 0.55, 0.3), low * day * (1.0 - day * 0.5))
	_sky_material.sky_top_color = top
	_sky_material.sky_horizon_color = horizon
	_sky_material.ground_horizon_color = horizon
	_sky_material.ground_bottom_color = top.darkened(0.5)
	environment.fog_light_color = horizon
