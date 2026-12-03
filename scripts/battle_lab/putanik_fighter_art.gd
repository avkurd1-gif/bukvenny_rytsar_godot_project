extends RefCounted

const BODY := preload("res://assets/battle_lab/fighters/putanik/front-body.png")
const STAFF := preload("res://assets/battle_lab/fighters/putanik/staff.png")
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
	return _staff_point(FLAME_UV, _body_point(GRIP_UV, feet, motion, 0.0, 0.0), motion, 0.0)


static func draw(canvas: CanvasItem, feet: Vector2, motion: Vector2, clock: float, tint: Color,
		vanish: float) -> Vector2:
	for index: int in range(ROWS.size() - 1):
		var top: float = ROWS[index]
		var bottom: float = ROWS[index + 1]
		var uv := PackedVector2Array([Vector2(0, top), Vector2(1, top),
			Vector2(1, bottom), Vector2(0, bottom)])
		var vertices := PackedVector2Array()
		for point: Vector2 in uv:
			vertices.append(_body_point(point, feet, motion, clock, vanish))
		canvas.draw_primitive(vertices, PackedColorArray([tint]), uv, BODY)
	var grip := _body_point(GRIP_UV, feet, motion, clock, vanish)
	var staff_uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	var staff := PackedVector2Array()
	for point: Vector2 in staff_uv:
		staff.append(_staff_point(point, grip, motion, vanish))
	canvas.draw_primitive(staff, PackedColorArray([tint]), staff_uv, STAFF)
	var hand := PackedVector2Array([GRIP_UV + Vector2(-.045, -.028), GRIP_UV + Vector2(.034, -.028),
		GRIP_UV + Vector2(.034, .032), GRIP_UV + Vector2(-.045, .032)])
	var knuckles := PackedVector2Array()
	for point: Vector2 in hand:
		knuckles.append(_body_point(point, feet, motion, clock, vanish))
	canvas.draw_primitive(knuckles, PackedColorArray([tint]), hand, BODY)
	return _staff_point(FLAME_UV, grip, motion, vanish)


static func _body_point(uv: Vector2, feet: Vector2, motion: Vector2, clock: float, vanish: float) -> Vector2:
	var height := BODY_HEIGHT * (1.0 - .38 * vanish)
	var extent := Vector2(height * BODY.get_size().aspect(), height)
	var upper := 1.0 - uv.y
	var sweep := Vector2(-18.0 * motion.x + 23.0 * motion.y, -9.0 * motion.x + 13.0 * motion.y) * upper
	var cloth := smoothstep(.48, 1.0, uv.y) * sin(clock * 5.2 - uv.y * 3.8) * (2.0 + 5.0 * motion.y)
	return feet + (uv - Vector2(.51, 1.0)) * extent + sweep + Vector2(cloth, 0)


static func _staff_point(uv: Vector2, grip: Vector2, motion: Vector2, vanish: float) -> Vector2:
	var length := STAFF_HEIGHT * (1.0 + .07 * motion.x - .10 * motion.y - .38 * vanish)
	var size := Vector2(STAFF_HEIGHT * STAFF.get_size().aspect(), length)
	var angle := -.08 - .62 * motion.x + 2.27 * motion.y
	return grip + ((uv - STAFF_GRIP) * size).rotated(angle)
