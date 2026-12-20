extends RefCounted

const InkDrop := preload("res://scripts/battle_lab/lab_ink_drop.gd")
const AttackShadows := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
const FOAM := Color("#d9a1f2")


static func bubbles(canvas: CanvasItem, origin: Vector2, width: float, clock: float, strength: float) -> void:
	for index: int in range(3):
		var life := fposmod(clock * 2.0 + index / 3.0, 1.0)
		var radius := width * (.23 + life * .75)
		_ripple(canvas, origin, Vector2(radius, radius * .31), Color(FOAM, (1.0 - life) * strength * .60))
	for index: int in range(7):
		var life := fposmod(clock * (1.45 + index % 3 * .19) + index * .29, 1.0)
		var drift := (float(index) / 6.0 - .5) * width * 1.22
		var point := origin + Vector2(drift + sin(life * PI) * (index % 2 - .5) * 7.0,
			-life * (5.0 + width * .27))
		var radius := 1.3 + (index % 3) * .75 + life
		canvas.draw_circle(point.round(), radius, Color("#22152f", (1.0 - life) * strength))
		canvas.draw_arc(point.round(), radius, PI * 1.04, TAU * .90, 8,
			Color(FOAM, (1.0 - life) * strength * .85), 1.0)


static func splash(canvas: CanvasItem, origin: Vector2, axis: Vector2, width: float, progress: float) -> void:
	if progress <= 0.0 or progress >= 1.0:
		return
	var radius := width * (.36 + progress)
	_ripple(canvas, origin, Vector2(radius, radius * .34), Color(FOAM, (1.0 - progress) * .74))
	for index: int in range(9):
		var ray := axis.rotated((index - 4.0) * .52)
		var reach := 9.0 + (index * 11) % 21
		var arc := 6.0 + index % 4 * 3.8
		var ground := origin + ray * progress * reach
		var point := ground + Vector2.UP * sin(progress * PI) * arc
		var direction := ray * reach + Vector2.UP * cos(progress * PI) * PI * arc
		var size := (1.55 + index % 3 * .55) * lerpf(1.0, .66, progress)
		var opacity := 1.0 - smoothstep(.47, 1.0, progress)
		AttackShadows.shadow(canvas, ground + Vector2(1.5, 1), size, opacity * .40)
		InkDrop.draw(canvas, point, direction, size, .08, opacity)


static func _ripple(canvas: CanvasItem, center: Vector2, radius: Vector2, tint: Color) -> void:
	var vertices := PackedVector2Array()
	for step: int in range(23):
		vertices.append(center + Vector2.from_angle(TAU * step / 22.0) * radius)
	canvas.draw_polyline(vertices, tint, 1.3)
