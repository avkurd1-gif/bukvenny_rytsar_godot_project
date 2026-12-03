extends RefCounted


static func shadow(canvas: CanvasItem, ground: Vector2, radius: float, opacity := .62) -> void:
	var footprint := Vector2(radius * 1.16, maxf(2.0, radius * .43))
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for index: int in range(12):
		var edge := Vector2.from_angle(index * TAU / 12) * footprint
		outer.append(ground + edge)
		inner.append(ground + edge * .72)
	canvas.draw_colored_polygon(outer, Color("#080814", opacity * .48))
	canvas.draw_colored_polygon(inner, Color("#090a14", opacity))
