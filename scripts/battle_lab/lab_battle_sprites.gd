extends RefCounted

enum Pose { IDLE, WINDUP, SWING, RECOVERY }

const TILE := Vector2(192, 152)
const FEET := Vector2(96, 136)


static func region(pose: int) -> Rect2:
	return Rect2(Vector2(TILE.x * pose, 0), TILE)


static func destination(feet: Vector2, size: Vector2) -> Rect2:
	return Rect2((feet - FEET * size).round(), (TILE * size).round())


static func draw(canvas: CanvasItem, atlas: Texture2D, pose: int, feet: Vector2,
		size: Vector2, tint: Color) -> void:
	canvas.draw_texture_rect_region(atlas, destination(feet, size), region(pose), tint)
