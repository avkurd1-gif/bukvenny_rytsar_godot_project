extends RefCounted

const ATLAS := preload("res://assets/battle_lab/inkling_duel/knight_rig.png")
const FRAME := Vector2(151, 184)
const FEET := Vector2(60, 181)
const SHOULDER := Vector2(95, 66)
const TIP := Vector2(148, 4)
const SIZE := 106.0 / FRAME.y

const RELEASE := .34
const CUT_END := .45

var _pace := 0.0
var _stride := 0.0
var _clock := 0.0
var _drift := Vector2.ZERO


func reset() -> void:
	_pace = 0.0
	_stride = 0.0
	_drift = Vector2.ZERO


func tick(delta: float, movement: Vector2) -> void:
	_clock += delta
	_pace = move_toward(_pace, movement.length(), delta * 8.0)
	_stride = fposmod(_stride + delta * _pace * 19.0, TAU)
	_drift = _drift.lerp(movement, 1.0 - exp(-delta * 9.0))


func tip_at(foot: Vector2, progress: float, aim: float) -> Vector2:
	var frame := _body(foot, progress)
	return frame * (SHOULDER - FEET + (TIP - SHOULDER).rotated(_swing(progress, aim)))


func render(canvas: CanvasItem, foot: Vector2, tint: Color, progress: float, aim: float) -> void:
	var frame := _body(foot, progress)
	_leg(canvas, frame, 1, Vector2(33, 118), _stride, tint)
	_leg(canvas, frame, 2, Vector2(91, 145), _stride + PI, tint)
	_part(canvas, frame, 4, SHOULDER, Vector2.ZERO, _swing(progress, aim), tint)
	_part(canvas, frame, 0, FEET, Vector2.ZERO, 0.0, tint)
	_cloak(canvas, frame, tint, progress)
	if progress > .27 and progress < CUT_END:
		_cut_trail(canvas, foot, progress, aim, tint.a)


func _body(foot: Vector2, progress: float) -> Transform2D:
	var step := sin(_stride) * _pace
	var lift := absf(step) * 2.5
	var yaw := _drift.x * .075 + step * .027
	if progress >= 0.0:
		yaw += sin(clampf(progress, 0.0, 1.0) * TAU) * .10
	return Transform2D(yaw, Vector2.ONE * SIZE, 0.0, foot + Vector2(0.0, -lift))


func _swing(progress: float, aim: float) -> float:
	var rest := sin(_clock * 2.3) * .033 + _pace * sin(_stride + PI) * .13
	if progress < 0.0:
		return rest
	var chamber := -1.32 + aim
	var finish := .90 + aim
	if progress <= .25:
		return lerpf(rest, chamber, smoothstep(0.0, .25, progress))
	if progress < CUT_END:
		return lerpf(chamber, finish, smoothstep(.25, CUT_END, progress))
	return lerpf(finish, rest, smoothstep(CUT_END, .94, progress))


func _leg(canvas: CanvasItem, frame: Transform2D, id: int, joint: Vector2, phase: float, tint: Color) -> void:
	var rhythm := cos(phase) * _pace
	var lift := maxf(0.0, sin(phase)) * _pace
	# Legs alternate forward reach and lift. The body stays over its collision point.
	var shift := Vector2(_drift.x * rhythm * 11.0, (_drift.y * rhythm * 11.0) - lift * 9.0)
	_part(canvas, frame, id, joint, shift, rhythm * (.10 + absf(_drift.x) * .08), tint)


func _part(canvas: CanvasItem, frame: Transform2D, id: int, joint: Vector2, shift: Vector2,
		angle: float, tint: Color) -> void:
	canvas.draw_set_transform_matrix(frame * Transform2D(angle, joint - FEET + shift))
	canvas.draw_texture_rect_region(ATLAS, Rect2(-joint, FRAME), Rect2(Vector2(id * FRAME.x, 0), FRAME), tint)


func _cloak(canvas: CanvasItem, frame: Transform2D, tint: Color, progress: float) -> void:
	canvas.draw_set_transform_matrix(frame)
	var colors := PackedColorArray([tint, tint, tint, tint])
	var top := 72.0
	var rows := 7
	for index: int in range(rows):
		var y0 := lerpf(top, FRAME.y, index / float(rows))
		var y1 := lerpf(top, FRAME.y, (index + 1) / float(rows))
		var left_top := Vector2(0, y0)
		var right_top := Vector2(FRAME.x, y0)
		var right_bottom := Vector2(FRAME.x, y1)
		var left_bottom := Vector2(0, y1)
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		for point: Vector2 in [left_top, right_top, right_bottom, left_bottom]:
			points.append(point - FEET + _cloth_offset(point, progress))
			uv.append((Vector2(FRAME.x * 3.0, 0) + point) / ATLAS.get_size())
		canvas.draw_primitive(points, colors, uv, ATLAS)


func _cloth_offset(point: Vector2, progress: float) -> Vector2:
	var hem := smoothstep(72.0, FRAME.y, point.y)
	var folds := sin(_clock * 5.2 - point.y * .078 + point.x * .019)
	var kick := 0.0
	if progress >= .23 and progress <= .77:
		kick = sin(inverse_lerp(.23, .77, progress) * PI) * 15.0
	return Vector2((folds * (4.0 + _pace * 10.0) - _drift.x * 21.0 + kick) * hem,
		(cos(_clock * 7.0 - point.y * .058) * (1.3 + _pace * 4.5) + _drift.y * 11.0) * hem)


func _cut_trail(canvas: CanvasItem, foot: Vector2, progress: float, aim: float, opacity: float) -> void:
	canvas.draw_set_transform(Vector2.ZERO)
	var points := PackedVector2Array()
	var start := maxf(.25, progress - .072)
	for step: int in range(10):
		var trailing := lerpf(start, progress, step / 9.0)
		points.append(tip_at(foot, trailing, aim))
	var fade := opacity * (1.0 - smoothstep(.35, CUT_END, progress))
	canvas.draw_polyline(points, Color("#f0ae59", fade * .4), 8.0, true)
	canvas.draw_polyline(points, Color("#ffedc4", fade * .85), 2.0, true)
