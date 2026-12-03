extends RefCounted

const BRIGHT := Color("#f0c1ff")
const LILAC := Color("#c175fa")
const VIOLET := Color("#8539cd")
const INK := Color("#301048")


static func bowl_fire(canvas: CanvasItem, center: Vector2, clock: float) -> void:
	var flame_time := floorf(clock * 20.0) / 20.0
	_flame_tongue(canvas, center + Vector2(-12, 0), 13.0, 29.0, flame_time + .3, VIOLET)
	_flame_tongue(canvas, center + Vector2(12, 1), 12.0, 34.0, flame_time + .9, Color("#a452e4"))
	_flame_tongue(canvas, center, 17.0, 47.0, flame_time, Color("#a83bf0"))
	_flame_tongue(canvas, center + Vector2(-1, 2), 11.0, 34.0, flame_time, Color("#d37bff"))
	_flame_tongue(canvas, center + Vector2(2, 3), 6.0, 21.0, flame_time, Color("#f4d7ff"))
	for ember: int in range(5):
		var age := fposmod(clock * .79 + ember * .27, 1.0)
		var drift := sin(ember * 2.4 + age * 6.3) * (8.0 + age * 12.0)
		var point := (center + Vector2(drift, -19.0 - age * (34 + ember * 4))).round()
		var width := 3.0 - floorf(age * 2.0)
		canvas.draw_rect(Rect2(point, Vector2.ONE * width), Color(BRIGHT, sin(age * PI) * .74))


static func _flame_tongue(canvas: CanvasItem, base: Vector2, width: float, height: float,
		clock: float, tint: Color) -> void:
	var lit_height := height * (.91 + .10 * sin(clock * 11.0) + .055 * sin(clock * 19.0))
	var rows := ceili(lit_height / 3.0)
	for row: int in range(rows):
		var rise := float(row) / rows
		var sway := sin(clock * 9.6 - rise * 4.8) * (2.0 + rise * 8.0) * rise
		var pinch := 1.0 + .27 * sin(clock * 13.8 - rise * 10.0) * rise
		var half_width := maxf(1.0, roundf(width * pow(1.0 - rise, .86) * pinch))
		var point := (base + Vector2(sway - half_width, -row * 3)).round()
		canvas.draw_rect(Rect2(point, Vector2(half_width * 2.0, 3.0)), tint)


static func charge(canvas: CanvasItem, point: Vector2, clock: float, strength: float) -> void:
	var reach := lerpf(23.0, 6.0, strength)
	for index: int in range(3):
		var angle := clock * 5.0 + index * TAU / 3
		var head := Vector2.from_angle(angle) * reach
		var elbow := Vector2.from_angle(angle - .44) * (reach + 4)
		var trail := Vector2.from_angle(angle - .92) * (reach + 8)
		canvas.draw_polyline(PackedVector2Array([(point + trail).round(), (point + elbow).round(),
			(point + head).round()]), Color(VIOLET, strength * .95), 2)
		_diamond(canvas, (point + head).round(), Vector2.from_angle(angle - .3), 1.6, 3.5, 2, LILAC)
	_diamond(canvas, point, Vector2.UP, 2.0 + strength * 3, 3 + strength * 5, 3 + strength * 5, Color(BRIGHT, strength))


static func release(canvas: CanvasItem, point: Vector2, axis: Vector2, radius: float, progress: float) -> void:
	var opacity := 1.0 - progress
	var reach := radius * (1.0 + progress * 1.8)
	for ray: int in range(6):
		var direction := axis.rotated(ray * TAU / 6)
		var tip := (point + direction * reach * (1.5 if ray % 3 == 0 else .88)).round()
		_diamond(canvas, point.lerp(tip, .42), direction, 2.4 * opacity, reach * .60, reach * .25, Color(LILAC, opacity))
	_diamond(canvas, point, axis, radius * .55 * opacity, radius * 1.1, radius * .8, Color(BRIGHT, opacity))


static func bolt(canvas: CanvasItem, point: Vector2, axis: Vector2, radius: float,
		clock: float, trail_length: float = 0.0) -> void:
	var span := trail_length if trail_length > 0.0 else radius * 4.4
	var normal := axis.orthogonal()
	canvas.draw_colored_polygon(PackedVector2Array([point + axis * radius * .6,
		point - axis * span * .36 + normal * radius * .89, point - axis * span,
		point - axis * span * .49 - normal * radius * 1.04]), Color("#150d24"))
	for strand: int in range(-1, 2):
		var side := normal * float(strand)
		var sway := sin(clock * 21.0 + strand * 1.7) * radius * .29
		var root := point - axis * radius * .5
		var elbow := point - axis * span * .46 + side * (radius * .75 + sway)
		var tip := point - axis * span * (1.0 - absf(strand) * .20) + side * radius * .64
		canvas.draw_colored_polygon(PackedVector2Array([root, elbow + normal * radius * .33,
			tip, elbow - normal * radius * .21]), VIOLET if strand == 0 else Color(LILAC, .72))
		var particle := tip.lerp(elbow, fposmod(clock * 7.8 + strand * .64, 1.0)) + side * radius * .73
		canvas.draw_rect(Rect2(particle.round(), Vector2.ONE * maxf(1, floorf(radius * .22))), Color(LILAC, .83))
	_diamond(canvas, point, axis, radius, radius, radius * 1.77, INK)
	_diamond(canvas, point, axis, radius * .66, radius * .91, radius * 1.19, LILAC)
	_diamond(canvas, point + axis * radius * .13, axis, radius * .40, radius * .66, radius * .70, BRIGHT)


static func shield_impact(canvas: CanvasItem, point: Vector2, age: float) -> void:
	var progress := clampf(age / .32, 0, 1)
	var opacity := 1.0 - progress
	var travel := ease(progress, .48)
	var ring := 5.0 + 22.0 * travel
	for piece: int in range(3):
		var angle := -.90 + piece * .86
		canvas.draw_arc(point, ring, angle, angle + .44, 8, Color(LILAC, opacity), 1.8)
	for spark: int in range(10):
		var direction := Vector2.from_angle((spark - 4.5) * .29)
		var reach := travel * (17 + (spark * 11) % 37)
		var tip := (point + direction * reach + Vector2.DOWN * progress * progress * 11).round()
		var tint := Color("#ffe5a1") if spark % 3 != 0 else LILAC
		_diamond(canvas, tip, direction, maxf(1.0, 2.3 * opacity), 4.0 * opacity, 7.0 * opacity, Color(tint, opacity))
	_diamond(canvas, point, Vector2.UP, 4.0 * opacity, 14.0 * opacity, 12.0 * opacity, Color("#fff3bd", opacity))


static func seal_warning(canvas: CanvasItem, center: Vector2, radius: float, clock: float,
		strength: float) -> void:
	for index: int in range(13):
		var axis := Vector2.from_angle(index * 2.4 + clock * .21)
		var drift := fposmod(clock * (1.1 + index % 3 * .14) + index * .37, 1.0)
		var reach := radius * lerpf(.92, .18, drift)
		var opacity := (.26 + sin(drift * PI) * .74) * (.66 + strength * .34)
		var point := (center + axis * reach).round()
		_diamond(canvas, point, -axis, 2.0 + strength * 1.4, 4.0, 7.0, Color(LILAC, opacity))
		_diamond(canvas, point - axis * 2.0, -axis, 1.0, 2.2, 2.0, Color(BRIGHT, opacity))


static func seal_splatter(canvas: CanvasItem, center: Vector2, radius: float, clock: float) -> void:
	for index: int in range(17):
		var axis := Vector2.from_angle(index * 2.399 + .4)
		var spread := sqrt(float(index) / 17.0)
		var ripple := .75 + sin(clock * 13.0 - index * 1.3) * .25
		var point := (center + axis * radius * .88 * spread).round()
		var length := radius * lerpf(.31, .068, spread)
		_diamond(canvas, point, axis, length * .64, length * 1.4, length * .8, Color(INK, .83))
		_diamond(canvas, point, axis, length * .20, length, length * .48, Color(VIOLET, .61 * ripple))
		_diamond(canvas, point + axis * length * .21, axis, 1.4, length * .24, length * .14,
			Color(LILAC, .72 * ripple))


static func seal_burst(canvas: CanvasItem, center: Vector2, radius: float, progress: float) -> void:
	var rise := smoothstep(0.0, .14, progress) * (1.0 - smoothstep(.28, .91, progress))
	var core := center + Vector2(0, radius * .18)
	for index: int in range(-3, 4):
		var lean := index * .29
		var axis := Vector2.UP.rotated(lean)
		var height := radius * (.95 - absf(lean) * .20) * rise
		var base := core + Vector2(index * radius * .085, 0)
		var point := base + axis * height * .62
		_diamond(canvas, point.round(), axis, radius * .19 * rise, height * .43, height * .66, INK)
		_diamond(canvas, point.round(), axis, maxf(1.0, radius * .12 * rise),
			height * .43, height * .62, VIOLET if index % 2 == 0 else LILAC)
		var droplet := base + axis * (height * .61 + radius * progress * .20)
		_diamond(canvas, droplet.round(), axis, radius * .045 * rise, 4 * rise, 5 * rise, Color(BRIGHT, rise))
	_diamond(canvas, core, Vector2.UP, radius * .13 * rise, radius * .55 * rise,
		radius * .14 * rise, Color(BRIGHT, rise))


static func _diamond(canvas: CanvasItem, point: Vector2, axis: Vector2,
		width: float, front: float, back: float, tint: Color) -> void:
	if width < .1 or front + back < .1 or tint.a < .01:
		return
	var side := axis.orthogonal() * width
	canvas.draw_colored_polygon(PackedVector2Array([point + axis * front, point + side,
		point - axis * back, point - side]), tint)
