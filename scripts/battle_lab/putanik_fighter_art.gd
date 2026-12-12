extends RefCounted

const IDLE := preload("res://assets/battle_lab/fighters/putanik/idle_cycle.png")
const ATTACK := preload("res://assets/battle_lab/fighters/putanik/attack_cycle.png")
const DEFEAT := preload("res://assets/battle_lab/fighters/putanik/defeat_cycle.png")
const CELL := Vector2(128.0, 128.0)
const COLUMNS := 5
const FRAME_COUNT := 25
const FOOT := Vector2(64.0, 125.0)
const DRAW_SCALE := 1.34
const IDLE_FPS := 11.0
const WINDUP := .50
const RECOVERY := .53
const RELEASE_FRAME := 12
# Pixel coordinates of the flame on each attack frame, at the authored atlas scale.
const MUZZLES := [
	Vector2(39, 21), Vector2(39, 21), Vector2(39, 21), Vector2(39, 21), Vector2(39, 21),
	Vector2(39, 21), Vector2(41, 20), Vector2(45, 18), Vector2(50, 15), Vector2(55, 15),
	Vector2(52, 19), Vector2(47, 19), Vector2(39, 20), Vector2(39, 20), Vector2(37, 19),
	Vector2(38, 20), Vector2(38, 20), Vector2(40, 18), Vector2(39, 21), Vector2(39, 20),
	Vector2(39, 21), Vector2(39, 21), Vector2(39, 21), Vector2(39, 21), Vector2(39, 21),
]


static func idle_frame(clock: float) -> int:
	return posmod(floori(clock * IDLE_FPS), FRAME_COUNT)


static func attack_frame(age: float) -> int:
	if age < -WINDUP or age >= RECOVERY:
		return -1
	if age < 0.0:
		return mini(RELEASE_FRAME - 1, floori((age + WINDUP) * RELEASE_FRAME / WINDUP))
	return mini(FRAME_COUNT - 1, RELEASE_FRAME + floori(age * (FRAME_COUNT - RELEASE_FRAME) / RECOVERY))


static func defeat_pose(progress: float) -> int:
	return clampi(floori(progress * FRAME_COUNT), 0, FRAME_COUNT - 1)


static func release_glow(age: float) -> float:
	return smoothstep(-.16, 0.0, age) * (1.0 - smoothstep(.07, .28, age))


static func muzzle(feet: Vector2, age: float, scale := 1.0) -> Vector2:
	var frame := attack_frame(age)
	var flame: Vector2 = MUZZLES[frame] if frame >= 0 else Vector2(39.5, 21.0)
	return feet + (flame - FOOT) * (DRAW_SCALE * scale)


static func draw(canvas: CanvasItem, feet: Vector2, age: float, clock: float, tint: Color, scale := 1.0) -> void:
	var frame := attack_frame(age)
	if frame >= 0:
		_draw_frame(canvas, ATTACK, frame, feet, tint, DRAW_SCALE * scale)
	else:
		_draw_frame(canvas, IDLE, idle_frame(clock), feet, tint, DRAW_SCALE * scale)


static func draw_defeat(canvas: CanvasItem, feet: Vector2, progress: float) -> void:
	_draw_frame(canvas, DEFEAT, defeat_pose(progress), feet, Color.WHITE, DRAW_SCALE)


static func _draw_frame(canvas: CanvasItem, sheet: Texture2D, frame: int, feet: Vector2, tint: Color, scale: float) -> void:
	@warning_ignore("integer_division")
	var row := frame / COLUMNS
	var region := Rect2(Vector2(frame % COLUMNS, row) * CELL, CELL)
	canvas.draw_texture_rect_region(sheet, Rect2(feet - FOOT * scale, CELL * scale), region, tint, false, true)
