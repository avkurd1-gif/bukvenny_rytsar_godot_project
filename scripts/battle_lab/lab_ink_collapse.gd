extends RefCounted

const INK := preload("res://assets/battle_lab/fighters/klaksa/down.png")
const DROP := preload("res://scripts/battle_lab/lab_ink_drop.gd")
const SHADOW := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
# The lower strip is the flattened ink at the base of the painted sprite.
const SURFACE := Rect2(0, 42, 207, 37)


static func pool(canvas: CanvasItem, at: Vector2, width: float, progress: float, pigment: Color) -> void:
	if progress <= .001 or pigment.a <= .01:
		return
	var spread := ease(clampf(progress, 0.0, 1.0), .46)
	var extent := Vector2(width * lerpf(.24, 1.0, spread), width * lerpf(.058, .123, spread))
	SHADOW.shadow(canvas, at + Vector2(0, 3), extent.x * .44, pigment.a * .64)
	var destination := Rect2((at - extent * Vector2(.5, .76)).round(), extent.round())
	canvas.draw_texture_rect_region(INK, destination, SURFACE, Color(pigment, pigment.a * minf(spread * 3.0, 1.0)))


static func drops(canvas: CanvasItem, at: Vector2, width: float, progress: float) -> void:
	for index: int in range(12):
		var launch := .03 + index % 4 * .071
		var life := (progress - launch) / (.52 + index % 3 * .052)
		if life <= 0.0 or life >= 1.0:
			continue
		var axis := Vector2.from_angle(index * 2.40)
		var from := axis * Vector2(width * .18, 5.0)
		var scatter := axis * Vector2(width * (.17 + index % 3 * .035), 16.0 + index % 4 * 3.0)
		var ground := at + from + life * scatter
		var altitude := (1.0 - life) * (8.0 + index % 4 * 4.5) + sin(life * PI) * (7.0 + index % 5 * 4.0)
		var point := ground - Vector2(0, altitude)
		var size := lerpf(4.0 + index % 4, 1.8, life)
		var fade := smoothstep(0.0, .13, life) * (1.0 - smoothstep(.71, 1.0, life))
		SHADOW.shadow(canvas, ground + Vector2(2, 2), size, fade * .56)
		DROP.draw(canvas, point, scatter + Vector2(0, lerpf(-16.0, 38.0, life)), size, .12, fade)
