extends RefCounted

const KnightStyle := preload("res://scripts/battle_lab/knight_style.gd")
const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const ATLAS := preload("res://assets/battle_lab/fighters/knight/rear.png")
const TIPS := [Vector2(150, 62), Vector2(113, 24), Vector2(165, 28), Vector2(148, 55)]
const RELEASE := .34

var _atlas := KnightStyle.texture(ATLAS)
var _pace := 0.0
var _stride := 0.0
var _drift := Vector2.ZERO


func reset() -> void:
	_pace = 0.0
	_stride = 0.0
	_drift = Vector2.ZERO


func tick(delta: float, movement: Vector2) -> void:
	_pace = move_toward(_pace, movement.length(), delta * 8.0)
	_stride = fposmod(_stride + delta * _pace * 19.0, TAU)
	_drift = _drift.lerp(movement, 1.0 - exp(-delta * 9.0))


func tip_at(foot: Vector2, progress: float, aim: float) -> Vector2:
	var tip: Vector2 = TIPS[_pose(progress)]
	return _body(foot, progress, aim) * (tip - Sprites.FEET)


func render(canvas: CanvasItem, foot: Vector2, tint: Color, progress: float, aim: float) -> void:
	canvas.draw_set_transform_matrix(_body(foot, progress, aim))
	if progress < 0.0 and _pace > .02:
		_draw_stride(canvas, tint)
	else:
		Sprites.draw(canvas, _atlas, _pose(progress), Vector2.ZERO, Vector2.ONE, tint)


func _pose(progress: float) -> int:
	if progress < .05 or progress >= .94:
		return Sprites.Pose.IDLE
	if progress < RELEASE - .025:
		return Sprites.Pose.WINDUP
	if progress < .59:
		return Sprites.Pose.SWING
	return Sprites.Pose.RECOVERY


func _body(foot: Vector2, progress: float, aim: float) -> Transform2D:
	var step := sin(_stride) * _pace
	var yaw := _drift.x * .055 + step * .022
	if progress >= 0.0:
		yaw += sin(clampf(progress, 0.0, 1.0) * PI) * aim * .15
	return Transform2D(yaw, (foot - Vector2(0.0, absf(step) * 2.5)).round())


func _draw_stride(canvas: CanvasItem, tint: Color) -> void:
	# The left and right boots move in counterphase, and the cloak trails the body.
	var columns := [0.0, 75.0, 96.0, 115.0, Sprites.TILE.x]
	var rows := [0.0, 80.0, 113.0, 136.0, Sprites.TILE.y]
	var colors := PackedColorArray([tint, tint, tint, tint])
	for row: int in range(rows.size() - 1):
		for col: int in range(columns.size() - 1):
			var top_left := Vector2(columns[col], rows[row])
			var bottom_right := Vector2(columns[col + 1], rows[row + 1])
			var quad := [top_left, Vector2(bottom_right.x, top_left.y), bottom_right, Vector2(top_left.x, bottom_right.y)]
			var points := PackedVector2Array()
			var uv := PackedVector2Array()
			for point: Vector2 in quad:
				points.append(point - Sprites.FEET + _stride_offset(point))
				uv.append(point / _atlas.get_size())
			canvas.draw_primitive(points, colors, uv, _atlas)


func _stride_offset(point: Vector2) -> Vector2:
	var lower := smoothstep(108.0, 136.0, point.y)
	var side := clampf((point.x - Sprites.FEET.x) / 17.0, -1.0, 1.0)
	var step := sin(_stride) * _pace * side
	var cloth := smoothstep(73.0, 123.0, point.y) * (1.0 - lower)
	var sway := sin(_stride - point.y * .04) * 3.0 * _pace - _drift.x * 5.0
	return Vector2(sway * cloth + 4.0 * step * _drift.x * lower,
		(5.0 * step * _drift.y - 3.0 * maxf(0.0, step)) * lower)
