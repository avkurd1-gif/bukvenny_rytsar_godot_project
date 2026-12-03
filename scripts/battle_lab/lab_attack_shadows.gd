extends RefCounted

const INK := Color("#090a14")


static func shadow(canvas: CanvasItem, ground: Vector2, radius: float, opacity := .62) -> void:
	var footprint := Vector2(radius * 1.16, maxf(2.0, radius * .43))
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for index: int in range(12):
		var edge := Vector2.from_angle(index * TAU / 12) * footprint
		outer.append(ground + edge)
		inner.append(ground + edge * .72)
	canvas.draw_colored_polygon(outer, Color("#080814", opacity * .48))
	canvas.draw_colored_polygon(inner, Color(INK, opacity))


static func trail(canvas: CanvasItem, shape: PackedVector2Array, offset: Vector2,
		width: float, opacity: float) -> void:
	var ground := _shift(shape, offset)
	canvas.draw_polyline(ground, Color(INK, opacity * .34), width + 3.0, true)
	canvas.draw_polyline(ground, Color(INK, opacity), width, true)


static func silhouette(canvas: CanvasItem, shape: PackedVector2Array, offset: Vector2,
		opacity: float) -> void:
	canvas.draw_colored_polygon(_shift(shape, offset), Color(INK, opacity))


static func _shift(shape: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var ground := PackedVector2Array()
	for point: Vector2 in shape:
		ground.append(point + offset)
	return ground
