extends RefCounted

const PAD_GRID := {
	"up": Vector2(1, 0), "left": Vector2(0, 1),
	"down": Vector2(1, 1), "right": Vector2(2, 1),
}


static func scale_for(screen: Vector2) -> float:
	if screen.x < screen.y:
		return screen.x / 480.0
	return minf(screen.x / 1024.0, screen.y / 576.0)


static func pad_origin(screen: Vector2, unit: float) -> Vector2:
	return Vector2(16.0 * unit, screen.y - 132.0 * unit)


static func pad_tile(key: String, unit: float) -> Rect2:
	return Rect2(PAD_GRID[key] * 60.0 * unit, Vector2.ONE * 52.0 * unit)


static func prompt_rect(screen: Vector2, unit: float) -> Rect2:
	var size := Vector2(minf(screen.x - 32.0 * unit, 480.0 * unit), 52.0 * unit)
	return Rect2(Vector2((screen.x - size.x) * .5, screen.y - 190.0 * unit), size)
