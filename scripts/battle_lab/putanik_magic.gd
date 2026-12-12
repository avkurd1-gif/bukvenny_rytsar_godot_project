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


static func seal_outline(canvas: CanvasItem, outline: PackedVector2Array, clock: float,
		strength: float) -> void:
	if outline.size() < 3:
		return
	var edge := outline.duplicate()
	edge.append(outline[0])
	var opacity := .54 + strength * .26
	canvas.draw_polyline(edge, Color(INK, opacity), 3.6, true)
	canvas.draw_polyline(edge, Color(LILAC, opacity), 1.30, true)
	var stride := maxi(2, roundi(outline.size() / 9.0))
	for index: int in range(0, outline.size(), stride):
		var end := mini(index + 3, outline.size())
		var glint := sin(clock * 7.0 - index * .42) * .17 + .53
		canvas.draw_polyline(edge.slice(index, end + 1), Color(BRIGHT, opacity * glint), 1.65, true)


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
