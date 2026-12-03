extends RefCounted

const AttackShadows := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
const EDGE := Color("#b14bf1")
const CORE := Color("#dc83ff")
const SHADE := Color("#59299b")
const FLOOR_ANCHORS := [
	Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0),
	Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0),
]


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


static func floor_web(canvas: CanvasItem, zone: Rect2, rise: float, clock: float, warning: bool) -> void:
	var vertical := zone.size.y > zone.size.x
	var axis := Vector2.DOWN if vertical else Vector2.RIGHT
	var cross := Vector2.RIGHT if vertical else Vector2.DOWN
	var length := zone.size.dot(axis)
	var width := zone.size.dot(cross)
	var count := clampi(ceili(length / (width * 1.20)), 1, 18)
	var span := length / count
	var start := zone.get_center() - axis * length * .5
	var edge := Color(EDGE, lerpf(.61, .92, rise)) if warning else Color(CORE, .94)
	var fiber := Color(EDGE, lerpf(.32, .63, rise)) if warning else Color(EDGE, .88)
	for index: int in range(count):
		var center := start + axis * (index + .5) * span
		var anchors := PackedVector2Array()
		for point: Vector2 in FLOOR_ANCHORS:
			anchors.append(center + cross * point.x * width * .5 + axis * point.y * span * .5)
		var offset := sin(index * 2.1 + zone.position.x * .031) * width * .13
		var hub := (center + cross * offset + axis * sin(index * 1.8 + .7) * span * .11).round()
		_floor_cell(canvas, anchors, hub, fiber, edge, rise, clock, index, warning)
		# The edge silk uses the same rectangle as the collision check.
		canvas.draw_polyline(PackedVector2Array([anchors[0], anchors[7], anchors[6]]), edge, 1.5)
		canvas.draw_polyline(PackedVector2Array([anchors[2], anchors[3], anchors[4]]), edge, 1.5)
		if index == 0:
			canvas.draw_line(anchors[0], anchors[2], edge, 1.5)
		if index == count - 1:
			canvas.draw_line(anchors[6], anchors[4], edge, 1.5)


static func _floor_cell(canvas: CanvasItem, anchors: PackedVector2Array, hub: Vector2,
		fiber: Color, edge: Color, rise: float, clock: float, index: int, warning: bool) -> void:
	var rings := [.31, .59, .84]
	var shadow_offset := Vector2(2.0, lerpf(2.0, 5.0, rise))
	if warning:
		rings = [.59, .84]
	else:
		var shade := PackedVector2Array()
		for point: Vector2 in anchors:
			shade.append(hub.lerp(point, .85))
		canvas.draw_colored_polygon(shade, Color(SHADE, .20))
	for point: Vector2 in anchors:
		var tail := point.lerp(hub, lerpf(.70, 1.0, rise) if warning else 1.0)
		if not warning:
			canvas.draw_line(point + shadow_offset, tail + shadow_offset, Color(AttackShadows.INK, .65), 2.5)
		canvas.draw_line(point, tail, fiber, 1.2)
	var pulse := 1.0 - absf(fposmod(clock * 2.7 - index * .21, 2.0) - 1.0)
	for radius: float in rings:
		var chain := PackedVector2Array()
		for spoke: int in range(anchors.size()):
			var a := hub.lerp(anchors[spoke], radius)
			var b := hub.lerp(anchors[(spoke + 1) % anchors.size()], radius)
			chain.append(a.round())
			chain.append(hub.lerp((a + b) * .5, .72 if warning else .83).round())
		chain.append(chain[0])
		var glint := Color(fiber, fiber.a * .77) if warning else Color(CORE, .54 + pulse * .35)
		if not warning:
			AttackShadows.trail(canvas, chain, shadow_offset, 2.0, .55)
		canvas.draw_polyline(chain, glint, 1.15 if warning else 1.55)
	var knot_size := 2.0 if warning else 3.0 + pulse * rise
	canvas.draw_rect(Rect2(hub - Vector2.ONE * knot_size * .5, Vector2.ONE * knot_size), edge)
