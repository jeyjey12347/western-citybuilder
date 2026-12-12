extends RefCounted
## rechnet die gewählte auflösung auf fenster und 3d-massstab um und wendet sie an.

const MIN_SCALE := 0.25
const MAX_SCALE := 2.0


static func compute(resolution: Vector2i, fullscreen: bool, screen: Vector2i, render_scale: float) -> Dictionary:
	var window := resolution
	var scale := render_scale
	if screen.x > 0 and screen.y > 0:
		if fullscreen:
			window = screen
			scale = render_scale * resolution.y / screen.y
		elif resolution.x > screen.x or resolution.y > screen.y:
			var fit := minf(float(screen.x) / resolution.x, float(screen.y) / resolution.y)
			window = Vector2i(roundi(resolution.x * fit), roundi(resolution.y * fit))
			scale = render_scale / fit
	return {"window": window, "scale_3d": clampf(scale, MIN_SCALE, MAX_SCALE)}


static func apply(window: Window, settings: RefCounted) -> void:
	var screen := DisplayServer.screen_get_size(window.current_screen)
	var result := compute(settings.resolution, settings.fullscreen, screen, settings.render_scale)
	if settings.fullscreen:
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		window.size = result.window
		window.position = DisplayServer.screen_get_position(window.current_screen) + (screen - result.window) / 2
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if result.scale_3d < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
	window.scaling_3d_scale = result.scale_3d
	window.content_scale_factor = settings.ui_scale
	Engine.max_fps = settings.fps_limit
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED)
