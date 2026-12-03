extends RefCounted

const FRAMES := preload("res://assets/battle_lab/fighters/spider/original-motion.tres")
const FEET := Vector2(143, 155)
# Index 4 is the first authored frame with an open net. The values below
# follow the original abdomen height, measured away from the moving silk.
const CAST_FRAME := 4
const CROUCH := [0, 20, 22, 23, 23, 23, 23, 23, 23, 9, 1, 0, 0, 0, 0]
const WINDUP := .30
const RECOVERY := .84


static func idle(clock: float) -> Texture2D:
	var clip_position := fposmod(clock * FRAMES.get_animation_speed(&"idle"), _length(&"idle"))
	return FRAMES.get_frame_texture(&"idle", _index(&"idle", clip_position))


static func attack_index(age: float) -> int:
	var windup_length := _length(&"attack", CAST_FRAME)
	var clip_position := windup_length * smoothstep(-WINDUP, 0.0, age)
	if age >= 0.0:
		clip_position = lerpf(windup_length, _length(&"attack"), clampf(age / RECOVERY, 0.0, 1.0))
	return _index(&"attack", clip_position)


static func _length(animation: StringName, limit := -1) -> float:
	var weight := 0.0
	var end := FRAMES.get_frame_count(animation) if limit < 0 else limit
	for frame: int in range(end):
		weight += FRAMES.get_frame_duration(animation, frame)
	return weight


static func _index(animation: StringName, at: float) -> int:
	var last := FRAMES.get_frame_count(animation) - 1
	for frame: int in range(last):
		at -= FRAMES.get_frame_duration(animation, frame)
		if at < -.0001:
			return frame
	return last
