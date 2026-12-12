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


static func warning_contour(canvas: CanvasItem, zone: Rect2, rise: float) -> void:
	var corners := PackedVector2Array([zone.position, Vector2(zone.end.x, zone.position.y),
		zone.end, Vector2(zone.position.x, zone.end.y)])
	warning_polygon(canvas, corners, rise)


static func warning_polygon(canvas: CanvasItem, corners: PackedVector2Array, rise: float) -> void:
	var center := Vector2.ZERO
	var short_side := INF
	for side: int in corners.size():
		center += corners[side]
		short_side = minf(short_side, corners[side].distance_to(corners[(side + 1) % corners.size()]))
	center /= corners.size()
	var opacity := (.70 + rise * .22) * .50
	var sag_limit := minf(4.0, short_side * .18)
	for side: int in corners.size():
		var start := corners[side]
		var end := corners[(side + 1) % corners.size()]
		var midpoint := start.lerp(end, .5)
		var inward := midpoint.direction_to(center)
		var spans := clampi(ceili(start.distance_to(end) / 37.0), 1, 18)
		for index: int in spans:
			var a := start.lerp(end, float(index) / spans)
			var b := start.lerp(end, float(index + 1) / spans)
			var sag := inward * sag_limit * (.68 + .27 * sin(side * 2.7 + index * 1.91))
			var thread := _sag(a, b, sag)
			canvas.draw_polyline(thread, Color(SHADE, opacity * .45), 4.5, true)
			canvas.draw_polyline(thread, Color(CORE, opacity), 2.15, true)
			if index % 2 == 0:
				var knot := a + (b - a) * .13
				canvas.draw_line(a, knot + sag * 1.85, Color(EDGE, opacity * .70), 1.35, true)
		var incoming := start.direction_to(corners[(side + 3) % corners.size()])
		var outgoing := start.direction_to(end)
		var brace := minf(11.0, short_side * .30)
		canvas.draw_line(start + incoming * brace, start + outgoing * brace, Color(CORE, opacity * .70), 1.35, true)
		canvas.draw_circle(start, 1.6, Color(CORE, opacity))


static func floor_web(canvas: CanvasItem, zone: Rect2, settle: float, clock: float, opacity: float) -> void:
	var vertical := zone.size.y > zone.size.x
	var axis := Vector2.DOWN if vertical else Vector2.RIGHT
	var cross := Vector2.RIGHT if vertical else Vector2.DOWN
	var length := zone.size.dot(axis)
	var width := zone.size.dot(cross)
	var count := clampi(ceili(length / (width * 1.30)), 1, 17)
	var span := length / count
	var start := zone.get_center() - axis * length * .5
	var previous := Vector2.ZERO
	for index: int in range(count):
		var center := start + axis * (index + .5) * span
		var seed := index * 2.19 + zone.position.dot(Vector2(.031, .012))
		var twitch := (1.0 - settle) * sin(settle * TAU + index * .34)
		var hub := (center + cross * sin(seed) * width * .19 + axis * sin(seed * 1.57) * span * .11).round()
		var anchors := PackedVector2Array()
		for spoke: int in range(FLOOR_ANCHORS.size()):
			var pin: Vector2 = FLOOR_ANCHORS[spoke]
			var margin := .89 + sin(seed * 1.8 + spoke * 2.73) * .10
			var loose := sin(seed + spoke * 3.2) * span * .10
			var position := center + cross * (pin.x * width * margin * .5 + twitch * 3.0) + axis * (pin.y * span * margin * .54 + loose)
			anchors.append(position.clamp(zone.position, zone.end).round())
		if index > 0:
			var strand := _sag(previous, hub, cross * width * sin(seed) * .24)
			AttackShadows.trail(canvas, strand, Vector2(1, 2), 1.9, opacity * .55)
			canvas.draw_polyline(strand, Color(EDGE, opacity * .65), 1.35)
		_floor_cell(canvas, anchors, hub, clock, seed, opacity)
		previous = hub


static func _floor_cell(canvas: CanvasItem, anchors: PackedVector2Array, hub: Vector2,
		clock: float, seed: float, opacity: float) -> void:
	var pulse := .5 + .5 * sin(clock * 6.4 - seed)
	var shadow_offset := Vector2(1.7, 2.0)
	for spoke: int in range(anchors.size()):
		var point := anchors[spoke]
		var sag := hub.direction_to(point).orthogonal() * sin(seed + spoke * 2.19) * 2.5
		var thread := _sag(hub, point, sag)
		AttackShadows.trail(canvas, thread, shadow_offset, 2.0, opacity * .57)
		canvas.draw_polyline(thread, Color(EDGE, opacity * (.56 + .18 * pulse)), 1.22)
	for spoke: int in range(anchors.size()):
		for ring: int in range(3):
			if ring > 0 and posmod(spoke * 7 + ring + floori(seed * 3.0), 5) == 0:
				continue
			var radius := .30 + ring * .235 + .048 * sin(seed + spoke * 1.7 + ring)
			var a := hub.lerp(anchors[spoke], radius)
			var b := hub.lerp(anchors[(spoke + 1) % anchors.size()], radius)
			var inward := hub - (a + b) * .5
			var thread := _sag(a, b, inward * .14)
			canvas.draw_polyline(thread, Color(CORE, opacity * (.48 + .27 * pulse)), 1.35)
	canvas.draw_rect(Rect2(hub - Vector2.ONE * 1.3, Vector2.ONE * (2.1 + pulse * 1.2)), Color(CORE, opacity * .88))


static func _sag(start: Vector2, end: Vector2, bend: Vector2) -> PackedVector2Array:
	return PackedVector2Array([start, start.lerp(end, .30) + bend * .76, start.lerp(end, .68) + bend, end])
