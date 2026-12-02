extends RefCounted

const BODY := preload("res://assets/battle_lab/inkling_duel/inkling.png")
const Lash := preload("res://scripts/battle_lab/inkling_lash.gd")
const LEFT_EYE := [Vector2(41, 138), Vector2(47, 141), Vector2(53, 147), Vector2(48, 147), Vector2(44, 144)]
const RIGHT_EYE := [Vector2(85, 138), Vector2(84, 144), Vector2(79, 147), Vector2(74, 148), Vector2(78, 142)]


static func draw(canvas: CanvasItem, foot: Vector2, axis: Vector2, clock: float, windup: float,
		release: float, hit: float, opacity: float, sink: float) -> Vector2:
	if opacity <= 0.0:
		return foot
	var sweep := smoothstep(0.0, .14, 1.0 - release) * smoothstep(.10, .65, release)
	var held_coil := 1.0 - smoothstep(0.0, .20, 1.0 - release)
	var gather := maxf(windup * (1.0 - release), held_coil)
	var sway := sin(clock * 4.0)
	var width := 102.0 * (1.0 + sway * .025 + gather * .17 + sweep * .22 + sink * .30)
	var height := 94.0 * (1.0 - sway * .027 - gather * .17 - sweep * .21 - sink * .88)
	var lean := (gather * -15.0 + sweep * 38.0) * axis.x
	lean += (gather * 10.0 - sweep * 13.0) * sin(clock * 3.2)
	var pose := Transform2D(hit * sin(clock * 31.0) * .10, Vector2(width, height), 0.0, foot)
	_draw_curls(canvas, pose, clock, gather, sweep, opacity)
	_draw_drops(canvas, pose, clock, opacity)
	var pigment := Color.WHITE.lerp(Color("#ffd8a1"), hit * .72)
	pigment.a = opacity
	_draw_body(canvas, pose, lean, clock, pigment)
	var eyes := Color("#fff1ff").lerp(Color("#fff0b0"), hit)
	eyes.a = opacity * (1.0 - sink)
	_draw_eye(canvas, LEFT_EYE, pose, lean, clock, eyes)
	_draw_eye(canvas, RIGHT_EYE, pose, lean, clock, eyes)
	if gather > .02 or release > 0.0:
		var base := pose * Vector2(.04, -.44)
		return Lash.draw(canvas, base, axis, gather, release)
	return foot


static func _draw_curls(canvas: CanvasItem, pose: Transform2D, clock: float, gather: float,
		sweep: float, opacity: float) -> void:
	for side: float in [-1.0, 1.0]:
		var drift := sin(clock * 4.0 + side * .9) * .045
		var sideways := .20 * sweep - .09 * gather
		var reach := .08 if side < 0.0 else 0.0
		var mouth := pose * Vector2(side * .31, -.13)
		var arc := pose * Vector2(side * (.92 + sideways), -.07 + drift)
		var hook := pose * Vector2(side * (.76 + sideways), -.87 - reach + drift * 2.0)
		var tip := pose * Vector2(side * (.45 + sideways), -.50 - reach + drift)
		Lash.draw_ribbon(canvas, mouth, arc, hook, tip, opacity, pose.x.length() * .113)


static func _draw_drops(canvas: CanvasItem, pose: Transform2D, clock: float, opacity: float) -> void:
	for index: int in range(3):
		var side := -1.0 if index == 1 else 1.0
		var motion := sin(clock * (3.4 + index * .3) + index) * .04
		var point := pose * Vector2(side * (.42 + index * .075 + motion), -.67 + index * .17 + motion)
		var radius := 3.0 - index * .6
		canvas.draw_circle(point.round(), radius, Color("#281535", opacity))
		canvas.draw_rect(Rect2((point - Vector2(1, 2)).round(), Vector2(2, 1)), Color("#b771dd", opacity * .76))


static func _draw_body(canvas: CanvasItem, pose: Transform2D, lean: float, clock: float, pigment: Color) -> void:
	var colors := PackedColorArray([pigment, pigment, pigment, pigment])
	for row: int in range(8):
		var top := row / 8.0
		var bottom := (row + 1) / 8.0
		var uv := PackedVector2Array([Vector2(0, top), Vector2(1, top), Vector2(1, bottom), Vector2(0, bottom)])
		var points := PackedVector2Array()
		for corner: Vector2 in uv:
			points.append(_point(corner, pose, lean, clock))
		canvas.draw_primitive(points, colors, uv, BODY)


static func _draw_eye(canvas: CanvasItem, contour: Array, pose: Transform2D, lean: float,
		clock: float, pigment: Color) -> void:
	var points := PackedVector2Array()
	for pixel: Vector2 in contour:
		points.append(_point(pixel / BODY.get_size(), pose, lean, clock))
	canvas.draw_colored_polygon(points, pigment)


static func _point(uv: Vector2, pose: Transform2D, lean: float, clock: float) -> Vector2:
	var lift := 1.0 - uv.y
	var drift := (lean + sin(clock * 5.0 - uv.y * 5.0) * 9.0) * lift * lift
	return pose * Vector2(uv.x - .5, -lift) + Vector2(drift, 0.0)
