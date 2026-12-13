extends RefCounted


static func fit(window_size: Vector2i, render_scale := 1.0) -> Vector2i:
	var aspect := Vector2(16, 9)
	var fit_scale := minf(window_size.x / aspect.x, window_size.y / aspect.y)
	return Vector2i((aspect * fit_scale * render_scale).round()).max(Vector2i(2, 2))
