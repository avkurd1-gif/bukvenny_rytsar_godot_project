extends RefCounted

const BREAK_TIME := .57
const INK := Color("#12171d")
const DUST := Color("#a5adb5")


static func draw_stone(canvas: CanvasItem, at: Vector2, size: Vector2, angle: float, seed: int, opacity: float) -> void:
	var points := PackedVector2Array([
		Vector2(-.49, -.34), Vector2(-.33, -.54), Vector2(.31, -.49), Vector2(.47, -.27),
		Vector2(.49, .19), Vector2(.30, .39), Vector2(-.37, .33), Vector2(-.51, .12),
	])
	var crest := float(seed % 4) * .03
	points[2].y -= crest
	points[6].x += crest
	for index: int in points.size():
		points[index] = _point(at, size, angle, points[index])
	var thickness := Vector2(0, size.x * .135).rotated(angle).round()
	for index: int in range(3, 7):
		var a := points[index]
		var b := points[index + 1]
		canvas.draw_colored_polygon(PackedVector2Array([a, b, b + thickness, a + thickness]),
			Color(Color("#303940").lightened(float(index % 3) * .058), opacity))
		canvas.draw_line(a + thickness, b + thickness, Color(INK, opacity), 1.0)
	var tone := Color("#606971").lightened(float(seed % 4) * .022)
	canvas.draw_colored_polygon(points, Color(tone, opacity))
	var seam := _point(at, size, angle, Vector2(-.03, .04))
	_facet(canvas, [points[1], points[2], _point(at, size, angle, Vector2(.12, -.22)), seam, points[0]], tone.lightened(.13), opacity)
	_facet(canvas, [points[4], points[5], points[6], seam, _point(at, size, angle, Vector2(.14, .22))], tone.darkened(.21), opacity)
	var rim := points.duplicate()
	rim.append(points[0])
	canvas.draw_polyline(rim, Color(INK, opacity * .92), maxf(1.0, size.x * .017))
	canvas.draw_polyline(points.slice(0, 3), Color("#b0bec3", opacity * .82), maxf(1.0, size.x * .018))
	var crack := PackedVector2Array([
		_point(at, size, angle, Vector2(-.20, -.48)),
		_point(at, size, angle, Vector2(-.08, -.17)), seam,
		_point(at, size, angle, Vector2(.14, .12)), _point(at, size, angle, Vector2(.23, .36)),
	])
	canvas.draw_polyline(crack, Color("#292d32", opacity), maxf(1.0, size.x * .025))
	canvas.draw_line(seam, _point(at, size, angle, Vector2(-.39, .24)), Color(INK, opacity * .77), maxf(1.0, size.x * .014))
	for index: int in (16 if size.x > 40.0 else 6):
		var u := float((index * 17 + seed * 5) % 69) * .01 - .34
		var v := float((index * 31 + seed * 9) % 56) * .01 - .30
		var mark := _point(at, size, angle, Vector2(u, v))
		var tint := Color("#b0b8bf") if index % 3 == 0 else INK
		var grain := maxf(1.0, size.x * .025)
		canvas.draw_rect(Rect2(mark, Vector2(grain * (1.0 + index % 3), grain)), Color(tint, opacity * .37))


static func draw_break(canvas: CanvasItem, at: Vector2, size: Vector2, age: float, seed: int, count: int) -> void:
	if age < 0.0 or age >= BREAK_TIME:
		return
	var progress := age / BREAK_TIME
	var spread := 1.0 - pow(1.0 - progress, 2.0)
	var fade := 1.0 - smoothstep(.56, 1.0, progress)
	for index: int in count:
		var heading := Vector2.from_angle(seed * .57 + index * 2.39996)
		var reach := .49 + float((index * 3 + seed) % 11) * .062
		var part := .15 + (index % 4) * .043
		var ground := at + heading * size * (.19 + reach * spread)
		var loft := sin(minf(1.0, progress * (1.27 + index % 3 * .11)) * PI) * size.x * (.14 + part)
		var chip := ground - Vector2(0, loft)
		var shadow := Vector2.ONE * maxf(1.0, size.x * part * .15)
		canvas.draw_rect(Rect2(ground.round() - shadow, shadow * Vector2(2, 1)), Color(INK, fade * .56))
		if index < 3 and size.x > 35.0:
			draw_stone(canvas, chip, size * part, heading.x * spread * 1.3, seed + index, fade)
		else:
			var half_width := maxf(1.4, size.x * part * .22)
			var direction := Vector2.from_angle(heading.angle() + spread * 2.7) * half_width
			var side := direction.orthogonal() * .57
			_facet(canvas, [chip - direction, chip - side, chip + direction * 1.15, chip + side], Color("#687179"), fade)
			canvas.draw_line(chip - direction, chip - side, Color("#bac1c4", fade * .64), 1.0)
		var dust := size.x * (.07 + progress * .06)
		var puff := ground - Vector2(0, loft * .38)
		var dust_alpha := sin(progress * PI) * .22 * fade
		_facet(canvas, [puff - Vector2(dust, 0), puff + Vector2(-dust * .48, -dust * .62),
			puff + Vector2(dust * .64, -dust * .41), puff + Vector2(dust, dust * .21),
			puff + Vector2(-dust * .48, dust * .36)], DUST, dust_alpha)


static func _point(at: Vector2, size: Vector2, angle: float, uv: Vector2) -> Vector2:
	return (at + (size * uv).rotated(angle)).round()


static func _facet(canvas: CanvasItem, points: Array, color: Color, opacity: float) -> void:
	canvas.draw_colored_polygon(PackedVector2Array(points), Color(color, opacity))
