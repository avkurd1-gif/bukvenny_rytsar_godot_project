extends RefCounted

const InkDrop := preload("res://scripts/battle_lab/lab_ink_drop.gd")
const AttackShadows := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
const BRIGHT := Color("#f0c1ff")
const LILAC := Color("#c175fa")
const VIOLET := Color("#8539cd")
const INK := Color("#301048")


static func energy_hint(canvas: CanvasItem, point: Vector2, axis: Vector2, clock: float, strength: float) -> void:
	var curl := axis.orthogonal() * sin(clock * 10.0) * 4.0
	var sides := PackedVector2Array([point - axis * 8.0, point - axis * 4.0 + curl, point,
		point + axis * 6.0 + curl * .62])
	canvas.draw_polyline(sides, Color(VIOLET, strength * .60), 4.0, true)
	canvas.draw_polyline(sides, Color(LILAC, strength * .77), 1.5, true)
	_diamond(canvas, point + curl * .83, axis, 1.5, 2.4, 2.4, Color(BRIGHT, strength))


static func bolt(canvas: CanvasItem, point: Vector2, axis: Vector2, radius: float, clock: float) -> void:
	var heading := axis if not axis.is_zero_approx() else Vector2.DOWN
	var side := heading.orthogonal()
	var flex := .12 * sin(clock * 14.0 + point.x * .02)
	InkDrop.draw(canvas, point, heading, radius, flex)
	for index: int in 3:
		var step := float(index)
		var drift := sin(clock * 17.0 + step * 2.4) * radius * .26
		var behind := point - heading * radius * (1.95 + step * .69) + side * drift
		InkDrop.draw(canvas, behind, heading, maxf(1.0, radius * (.26 - step * .05)), .09, .66 - step * .16)


static func seal_marker(canvas: CanvasItem, center: Vector2, radius: float, clock: float,
		strength: float) -> void:
	var round_edge := PackedVector2Array()
	var opacity := .65 + strength * .23
	for index: int in range(57):
		var i := index % 56
		var axis := Vector2.from_angle(i * TAU / 56.0)
		var edge := radius + sin(i * 2.7) * 1.05 + sin(i * .84) * .7
		round_edge.append(center + axis * edge)
	canvas.draw_polyline(round_edge, Color("#190d28", opacity), 5.0, true)
	canvas.draw_polyline(round_edge, Color(VIOLET, opacity * .78), 1.9, true)
	for index: int in range(0, 56, 4):
		var along := round_edge[index].direction_to(round_edge[index + 2])
		var point := round_edge[index + 1]
		_diamond(canvas, point, along, 2.5 + float(index % 3), 6.0, 3.5, Color(INK, opacity))
		if index % 3 != 1:
			var gleam := .49 + .14 * sin(clock * 5.7 - index * .31)
			canvas.draw_polyline(round_edge.slice(index, index + 3), Color(LILAC, opacity * gleam), 1.7, true)
	for index: int in 4:
		var inward := Vector2.from_angle(float(index) * TAU / 4.0 + .37)
		var reach := radius * lerpf(.79, .29, smoothstep(0.0, 1.0, strength))
		var point := center + inward * reach
		InkDrop.draw(canvas, point, -inward, 2.35 + strength * .60, .09, opacity)


static func seal_limits(canvas: CanvasItem, outline: PackedVector2Array, center: Vector2) -> void:
	if outline.size() < 3:
		return
	var perimeter := 0.0
	for index: int in outline.size():
		perimeter += outline[index].distance_to(outline[(index + 1) % outline.size()])
	var mark := perimeter / 14.0
	var travelled := 0.0
	for index: int in outline.size():
		var start := outline[index]
		var finish := outline[(index + 1) % outline.size()]
		var length := start.distance_to(finish)
		while length > .01 and mark < travelled + length:
			var at := start.lerp(finish, (mark - travelled) / length)
			InkDrop.draw(canvas, at, at.direction_to(center), 1.7, .0, .55)
			mark += perimeter / 7.0
		travelled += length


static func wave_warning(canvas: CanvasItem, left: Vector2, right: Vector2, forward: Vector2,
		clock: float, strength: float) -> void:
	var length := left.distance_to(right)
	if length < 2.0:
		return
	var samples := clampi(ceili(length / 10.0), 4, 64)
	var leading := PackedVector2Array()
	var underside := PackedVector2Array()
	var ridge := PackedVector2Array()
	var opacity := .73 + strength * .16
	for index: int in range(samples + 1):
		var t := float(index) / samples
		var point := left.lerp(right, t)
		var taper := smoothstep(0.0, .07, t) * (1.0 - smoothstep(.93, 1.0, t))
		var notch := sin(index * 1.73 + clock * 3.0) * .93 + sin(index * 2.49) * .68
		var curl := maxf(0.0, sin(index * 1.73 + clock * 3.0))
		var tip := point + forward * (notch - .4) * taper
		var base := point - forward * (6.5 + notch + curl * 6.4) * taper
		leading.append(tip)
		underside.append(base)
		ridge.append(base.lerp(tip, .39 + curl * .18))
	var pigment := leading.duplicate()
	underside.reverse()
	pigment.append_array(underside.slice(1, underside.size() - 1))
	canvas.draw_colored_polygon(pigment, Color("#22102f", opacity))
	canvas.draw_polyline(ridge, Color("#632d88", opacity * .70), 2.8, true)
	canvas.draw_polyline(leading, Color("#ad65d7", opacity * .82), 2.0, true)
	for index: int in range(1, samples - 1, 4):
		var glint := .59 + .18 * sin(clock * 7.0 + index * .45)
		canvas.draw_polyline(leading.slice(index, index + 3), Color(LILAC, opacity * glint), 1.65, true)
		var travel := fposmod(clock * 2.6 + index * .27, 1.0)
		var bead := leading[index] + forward * (2.6 + travel * 7.8)
		InkDrop.draw(canvas, bead, forward, 2.1, .03, opacity * sin(travel * PI) * .73)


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


static func seal_shadow(canvas: CanvasItem, center: Vector2, radius: float, progress: float) -> void:
	var rise := _seal_rise(progress)
	var ground := center + Vector2(3.0 + rise * 10.0, radius * .18 + 5.0)
	var width := radius * (.15 + rise * .28)
	AttackShadows.shadow(canvas, ground, width, .71 * rise)


static func seal_burst(canvas: CanvasItem, center: Vector2, radius: float, progress: float) -> void:
	var rise := _seal_rise(progress)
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
		var droplet := base + axis * (height * .68 + radius * progress * .25)
		InkDrop.draw(canvas, droplet, axis, maxf(1.0, radius * .062 * rise), .12, rise)
	_diamond(canvas, core, Vector2.UP, radius * .13 * rise, radius * .55 * rise,
		radius * .14 * rise, Color(BRIGHT, rise))


static func _seal_rise(progress: float) -> float:
	return smoothstep(0.0, .14, progress) * (1.0 - smoothstep(.28, .91, progress))


static func _diamond(canvas: CanvasItem, point: Vector2, axis: Vector2,
		width: float, front: float, back: float, tint: Color) -> void:
	if width < .1 or front + back < .1 or tint.a < .01:
		return
	var side := axis.orthogonal() * width
	canvas.draw_colored_polygon(PackedVector2Array([point + axis * front, point + side,
		point - axis * back, point - side]), tint)
