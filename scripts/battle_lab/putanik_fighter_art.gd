extends RefCounted

const BODY := preload("res://assets/battle_lab/fighters/putanik/front-body.png")
const STAFF := preload("res://assets/battle_lab/fighters/putanik/staff.png")
const DEFEAT := preload("res://assets/battle_lab/fighters/putanik/defeat.png")
const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const Shadows := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
const WINDUP := .50
const RECOVERY := .53
const STRIKE := Vector2(0, 1)
const GRIP_UV := Vector2(.262, .288)
const STAFF_GRIP := Vector2(.465, .406)
const FLAME_UV := Vector2(.467, .155)
const ROWS := [0.0, GRIP_UV.y, .58, .78, 1.0]
const BODY_HEIGHT := 146.0
const STAFF_HEIGHT := 170.0


static func pose(age: float) -> Vector2:
	var windup := smoothstep(-WINDUP, -.16, age) * (1.0 - smoothstep(-.16, 0.0, age))
	var thrust := smoothstep(-.16, 0.0, age) * (1.0 - smoothstep(.12, RECOVERY, age))
	return Vector2(windup, thrust)


static func muzzle(feet: Vector2, motion: Vector2) -> Vector2:
	return _staff_point(FLAME_UV, _body_point(GRIP_UV, feet, motion, 0.0), motion)


static func draw(canvas: CanvasItem, feet: Vector2, motion: Vector2, clock: float, tint: Color) -> Vector2:
	for index: int in range(ROWS.size() - 1):
		var top: float = ROWS[index]
		var bottom: float = ROWS[index + 1]
		var uv := PackedVector2Array([Vector2(0, top), Vector2(1, top),
			Vector2(1, bottom), Vector2(0, bottom)])
		var vertices := PackedVector2Array()
		for point: Vector2 in uv:
			vertices.append(_body_point(point, feet, motion, clock))
		canvas.draw_primitive(vertices, PackedColorArray([tint]), uv, BODY)
	var grip := _body_point(GRIP_UV, feet, motion, clock)
	var staff_uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	var staff := PackedVector2Array()
	for point: Vector2 in staff_uv:
		staff.append(_staff_point(point, grip, motion))
	canvas.draw_primitive(staff, PackedColorArray([tint]), staff_uv, STAFF)
	var hand := PackedVector2Array([GRIP_UV + Vector2(-.045, -.028), GRIP_UV + Vector2(.034, -.028),
		GRIP_UV + Vector2(.034, .032), GRIP_UV + Vector2(-.045, .032)])
	var knuckles := PackedVector2Array()
	for point: Vector2 in hand:
		knuckles.append(_body_point(point, feet, motion, clock))
	canvas.draw_primitive(knuckles, PackedColorArray([tint]), hand, BODY)
	return _staff_point(FLAME_UV, grip, motion)


static func _body_point(uv: Vector2, feet: Vector2, motion: Vector2, clock: float) -> Vector2:
	var height := BODY_HEIGHT
	var extent := Vector2(height * BODY.get_size().aspect(), height)
	var upper := 1.0 - uv.y
	var sweep := Vector2(-18.0 * motion.x + 23.0 * motion.y, -9.0 * motion.x + 13.0 * motion.y) * upper
	var cloth := smoothstep(.48, 1.0, uv.y) * sin(clock * 5.2 - uv.y * 3.8) * (2.0 + 5.0 * motion.y)
	return feet + (uv - Vector2(.51, 1.0)) * extent + sweep + Vector2(cloth, 0)


static func _staff_point(uv: Vector2, grip: Vector2, motion: Vector2) -> Vector2:
	var length := STAFF_HEIGHT * (1.0 + .07 * motion.x - .10 * motion.y)
	var size := Vector2(STAFF_HEIGHT * STAFF.get_size().aspect(), length)
	var angle := -.08 - .62 * motion.x + 2.27 * motion.y
	return grip + ((uv - STAFF_GRIP) * size).rotated(angle)


static func defeat_pose(progress: float) -> int:
	if progress >= .64:
		return 3
	if progress >= .43:
		return 2
	return 1 if progress >= .20 else 0


static func draw_defeat(canvas: CanvasItem, feet: Vector2, clock: float, progress: float) -> void:
	var frame := defeat_pose(progress)
	var fall := smoothstep(.10, .36, progress)
	var shiver := sin(progress * 63.0) * (1.0 - fall) * 3.2
	var ground := feet + Vector2(shiver, 5.0 * fall)
	Shadows.shadow(canvas, ground + Vector2(0, 3), 54.0 + 8.0 * fall, .76)
	_fallen_staff(canvas, feet, progress)
	var breathing := sin(clock * 2.8) * .007 * fall
	Sprites.draw(canvas, DEFEAT, frame, ground, Vector2(1.02 - breathing, 1.03 + breathing), Color.WHITE)
	var last_glow := smoothstep(.36, .51, progress) * (1.0 - smoothstep(.63, .93, progress))
	for index: int in range(7):
		var rise := fposmod(clock * .64 + index * .173, 1.0)
		var at := ground + Vector2((index - 3) * 3.2 + sin(rise * PI + index) * 6.0, -89.0 - rise * 27.0)
		var tint := Color("#9e63c8", last_glow * sin(rise * PI) * .52)
		canvas.draw_rect(Rect2(at.round(), Vector2(2.0, 1.0 + index % 2)), tint)


static func _fallen_staff(canvas: CanvasItem, feet: Vector2, progress: float) -> void:
	var fall := smoothstep(.07, .56, progress)
	var magic := 1.0 - smoothstep(.03, .57, progress)
	var base := feet + Vector2(-26.0 - fall * 18.0, fall * 7.0 + 1.0)
	var angle := -.07 - fall * 1.41
	var extent := Vector2(STAFF_HEIGHT * STAFF.get_size().aspect(), STAFF_HEIGHT)
	var perspective := Vector2(1.0, lerpf(1.0, .39, fall))
	var shaft := (Vector2.UP * STAFF_HEIGHT).rotated(angle) * perspective
	Shadows.trail(canvas, PackedVector2Array([base, base + Vector2(shaft.x, shaft.y * fall) * fall]),
		Vector2(2, 4), 8.0, fall * .74)
	var tint := Color("#6d5879").lerp(Color.WHITE, magic)
	var uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	var points := PackedVector2Array()
	for corner: Vector2 in uv:
		var offset := (corner - Vector2(.51, .99)) * extent
		points.append(base + offset.rotated(angle) * perspective)
	canvas.draw_primitive(points, PackedColorArray([tint]), uv, STAFF)
