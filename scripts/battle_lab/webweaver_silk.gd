extends RefCounted

const EDGE := Color("#b14bf1")
const CORE := Color("#dc83ff")
const SHADE := Color("#59299b")


static func strand(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		opacity: float, width := 1.0) -> void:
	if opacity <= .0 or start.distance_squared_to(end) < 4.0:
		return
	var axis := start.direction_to(end)
	var normal := axis.orthogonal()
	var distance := start.distance_to(end)
	for fiber: int in [-1, 0, 1]:
		var curve := PackedVector2Array()
		for index: int in range(13):
			var t := index / 12.0
			var bend := sin(t * PI) * float(fiber) * minf(12.0, distance * .12) * width
			var pulse := sin(t * 13.0 - age * 26.0) * sin(t * PI) * width * 2.1
			curve.append((start.lerp(end, t) + normal * (bend + pulse)).round())
		if fiber == 0:
			canvas.draw_polyline(curve, Color(SHADE, opacity * .47), 6.0 * width)
			canvas.draw_polyline(curve, Color(CORE, opacity), 2.4 * width)
		else:
			canvas.draw_polyline(curve, Color(EDGE, opacity * .80), 1.4 * width)
	for index: int in range(7):
		var t := fposmod(age * 3.8 + index / 7.0, 1.0)
		var point := start.lerp(end, t).round()
		canvas.draw_rect(Rect2(point - Vector2.ONE * width, Vector2.ONE * width * 2.0), Color(CORE, opacity * .7))


static func net(canvas: CanvasItem, center: Vector2, axis: Vector2, radius: float,
		clock: float, opacity: float) -> void:
	if radius < 2.0 or opacity <= .0:
		return
	var points := PackedVector2Array()
	var forward := Vector2.RIGHT if axis.is_zero_approx() else axis
	var cross := forward.orthogonal()
	for index: int in range(10):
		var angle := index * TAU / 10.0 + clock * .86
		var stretch := 1.0 if index % 2 == 0 else .87
		points.append((center + radius * stretch * (forward * cos(angle) + cross * sin(angle) * .83)).round())
	canvas.draw_circle(center, radius * .85, Color(SHADE, opacity * .32))
	for index: int in range(points.size()):
		var a := points[index]
		var b := points[(index + 1) % points.size()]
		canvas.draw_line(center, a, Color(EDGE, opacity * .78), 1.4)
		canvas.draw_line(a, b, Color(SHADE, opacity * .82), 3.0)
		canvas.draw_line(a, b, Color(EDGE, opacity), 1.0)
		for layer: float in [.31, .61]:
			var left := center.lerp(a, layer)
			var right := center.lerp(b, layer)
			var join := center.lerp((left + right) * .5, .86).round()
			canvas.draw_polyline(PackedVector2Array([left, join, right]), Color(CORE, opacity), 1.2)
	canvas.draw_rect(Rect2(center.round() - Vector2.ONE * 1.5, Vector2.ONE * 3.0), Color(CORE, opacity))
