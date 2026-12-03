extends RefCounted

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
# Timing and abdomen height measured against Spider.tscn as a motion reference.
const CAST_FRAME := 4
const WEIGHTS := [.4, .3, .4, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
const CROUCH := [0, 20, 22, 23, 23, 23, 23, 23, 23, 9, 1, 0, 0, 0, 0]
const WINDUP := .30
const RECOVERY := .84
const RELEASE_WEIGHT := 2.1
const TOTAL_WEIGHT := 13.1


static func attack_index(age: float) -> int:
	var clip_position := RELEASE_WEIGHT * smoothstep(-WINDUP, 0.0, age)
	if age >= 0.0:
		clip_position = lerpf(RELEASE_WEIGHT, TOTAL_WEIGHT, clampf(age / RECOVERY, 0.0, 1.0))
	for frame: int in range(WEIGHTS.size() - 1):
		clip_position -= float(WEIGHTS[frame])
		if clip_position < -.0001:
			return frame
	return WEIGHTS.size() - 1


static func pose(frame: int) -> int:
	if frame == 0 or frame >= 12:
		return Sprites.Pose.IDLE
	if frame < CAST_FRAME:
		return Sprites.Pose.WINDUP
	return Sprites.Pose.SWING if frame < 9 else Sprites.Pose.RECOVERY


static func draw_profile(canvas: CanvasItem, texture: Texture2D, feet: Vector2,
		frame: int, clock: float) -> void:
	var extent := texture.get_size()
	var stance := pose(frame)
	var anchor := .64 if stance == Sprites.Pose.SWING else .50
	var crouch := float(CROUCH[frame]) / 23.0
	var weight_shift := sin(clock * 4.1) * 1.5 * (1.0 - crouch)
	var rows := [0.0, .36, .66, 1.0]
	var columns := [0.0, .24, .51, .76, 1.0]
	for row: int in range(rows.size() - 1):
		for col: int in range(columns.size() - 1):
			var left: float = columns[col]
			var right: float = columns[col + 1]
			var top: float = rows[row]
			var bottom: float = rows[row + 1]
			var uv := PackedVector2Array([Vector2(left, top), Vector2(right, top),
				Vector2(right, bottom), Vector2(left, bottom)])
			var points := PackedVector2Array()
			for point: Vector2 in uv:
				var body := 1.0 - smoothstep(.33, 1.0, point.y)
				var foreleg := (1.0 - smoothstep(.07, .56, point.x)) * sin(point.y * PI)
				var offset := Vector2(weight_shift * body - 6.0 * crouch * foreleg,
					13.0 * crouch * body - weight_shift * foreleg)
				points.append(feet + (point - Vector2(anchor, 1.0)) * extent + offset)
			canvas.draw_primitive(points, PackedColorArray([Color.WHITE]), uv, texture)
