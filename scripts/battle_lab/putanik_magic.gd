extends RefCounted

const BRIGHT := Color("#f0c1ff")
const LILAC := Color("#c175fa")
const INK := Color("#2c1247")


static func seal(canvas: CanvasItem, center: Vector2, radius: float, clock: float,
		strength: float, active: bool) -> void:
	var tint := Color(LILAC, (.55 if active else .18) * strength)
	var edge := Color(BRIGHT if active else LILAC, (.95 if active else .70) * strength)
	canvas.draw_circle(center, radius, tint, true, -1.0, true)
	canvas.draw_arc(center, radius, 0, TAU, 32, edge, 2.0, true)
	var rotation := clock * (.77 if active else -.49)
	for notch: int in range(6):
		var angle := rotation + notch * TAU / 6
		var direction := Vector2.from_angle(angle)
		var mark := center + direction * radius * .71
		var arm := direction.orthogonal() * radius * .11
		canvas.draw_polyline(PackedVector2Array([mark + arm, mark - direction * radius * .18, mark - arm]), edge, 2)
	canvas.draw_arc(center, radius * .48, rotation, rotation + TAU, 18, Color(edge, edge.a * .62), 1.2, true)
	if active:
		canvas.draw_circle(center, radius * .24, Color(BRIGHT, strength * .54))


static func bolt(canvas: CanvasItem, point: Vector2, direction: Vector2, radius: float,
		clock: float, opacity: float = 1.0) -> void:
	var normal := direction.orthogonal()
	var tail := point - direction * radius * 3.5
	canvas.draw_line(tail, point, Color(LILAC, .33 * opacity), radius * 1.3, true)
	canvas.draw_line(tail.lerp(point, .38), point, Color(BRIGHT, .71 * opacity), 2, true)
	var contour := PackedVector2Array([point + direction * radius, point + normal * radius,
		point - direction * radius, point - normal * radius, point + direction * radius])
	canvas.draw_colored_polygon(contour.slice(0, 4), Color(INK, opacity))
	canvas.draw_polyline(contour, Color(LILAC, opacity), 2, true)
	canvas.draw_circle(point, radius * .38, Color(BRIGHT, opacity))
	for spark: int in range(3):
		var drift := fposmod(clock * 13.0 + spark * .7, 2.0)
		var at := point - direction * radius * (1.0 + drift) + normal * radius * sin(spark * 2.4 + clock * 8.0)
		canvas.draw_rect(Rect2(at.round(), Vector2.ONE * (2.5 - drift * .5)), Color(BRIGHT, opacity * (1.0 - drift * .4)))
