extends RefCounted

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const ATLAS := preload("res://assets/battle_lab/fighters/klaksa/front.png")
const IDLE_HEIGHT := 116.0
const Water := preload("res://scripts/battle_lab/lab_water_fx.gd")
const GOLD := Color("#ffd487")
const VIOLET := Color("#db8dfe")

var stage := 0
var tentacles := 3
var shake := true


func draw_actor(canvas: CanvasItem, feet: Vector2, height_scale: float, pose: StringName,
		animation: String, progress: float, clock: float, motion: Vector2) -> Vector2:
	var center := feet
	var size_scale := 1.0 + .022 * sin(clock * 5.2)
	var tint := Color.WHITE
	if stage == 1:
		size_scale *= .91
		tint = Color("#c4a8e7")
	if animation == "phase_in":
		var ripple := sin(progress * PI)
		center.y += ripple * height_scale * (.54 if stage == 1 else .27)
		if shake:
			center.x += sin(progress * 56.0) * ripple * 5.0
		_ripples(canvas, center, progress, GOLD if stage == 2 else VIOLET)
	if animation == "victory":
		center.y += smoothstep(.10, .72, progress) * height_scale * .45
		tint.a = 1.0 - smoothstep(.11, .65, progress)
		_ripples(canvas, feet, minf(progress * 1.32, 1.0), Color("#a2bcda"))
	elif pose == &"hit":
		var impact := 1.0 - smoothstep(.45, 1.0, progress)
		center.x += sin(clock * 44.0) * impact * 6.0
		tint = tint.lerp(GOLD, impact * .65)
	var scale := Vector2(1.0 - .065 * motion.x + .14 * motion.y, 1.0 + .16 * motion.x - .10 * motion.y)
	scale *= height_scale * .91 * size_scale / IDLE_HEIGHT
	center.y += height_scale * (.059 * motion.y - .024 * motion.x)
	if motion.length_squared() > .001:
		var water := feet + Vector2(sin(clock * 7.0) * 23.0, 4.0)
		Water.bubbles(canvas, water, 52.0, clock, motion.x * .58 + motion.y * .92)
	if pose == &"down":
		scale.y *= lerpf(1.0, .26, smoothstep(.10, .65, progress))
	_draw_body(canvas, _frame(pose), Sprites.destination(center, scale), tint)
	if animation == "phase_in" and stage == 1:
		var water := feet + Vector2(0, -height_scale * .10)
		Water.bubbles(canvas, water - Vector2(32, 0), 33.0, clock, sin(progress * PI))
		Water.bubbles(canvas, water + Vector2(29, 5), 41.0, clock + .22, sin(progress * PI))
	if stage == 0:
		_draw_arm_count(canvas, center, height_scale, tint)
	elif stage == 2:
		_core(canvas, center + Vector2(height_scale * .02, -height_scale * .54), animation, progress, clock, pose, motion.y, tint.a)
	return center


func _frame(pose: StringName) -> int:
	match pose:
		&"windup":
			return Sprites.Pose.WINDUP
		&"swing":
			return Sprites.Pose.SWING
		&"recovery", &"hit", &"down":
			return Sprites.Pose.RECOVERY
	return Sprites.Pose.IDLE


func _draw_body(canvas: CanvasItem, frame: int, target: Rect2, tint: Color) -> void:
	var source := Sprites.region(frame)
	if stage != 0 or tentacles >= 3:
		canvas.draw_texture_rect_region(ATLAS, target, source, tint)
		return
	var left := .23 if tentacles <= 1 else 0.0
	var right := .23
	var keep := 1.0 - left - right
	_piece(canvas, target, source, left, keep, tint)
	var receding := Color(tint, tint.a * .27)
	_piece(canvas, target, source, left + keep, right, receding)
	if left > 0.0:
		_piece(canvas, target, source, 0.0, left, receding)


func _piece(canvas: CanvasItem, target: Rect2, source: Rect2,
		left: float, width: float, tint: Color) -> void:
	var destination := Rect2(target.position + Vector2(left * target.size.x, 0), target.size * Vector2(width, 1))
	var region := Rect2(source.position + Vector2(left * source.size.x, 0), source.size * Vector2(width, 1))
	canvas.draw_texture_rect_region(ATLAS, destination, region, tint)


func _draw_arm_count(canvas: CanvasItem, center: Vector2, height: float, tint: Color) -> void:
	for index: int in tentacles:
		var offset := (index - (tentacles - 1) * .5) * 13.0
		var point := center + Vector2(offset, -height * .04)
		canvas.draw_line(point - Vector2(3, 0), point + Vector2(3, 0), Color(VIOLET, tint.a), 3)


func _core(canvas: CanvasItem, point: Vector2, animation: String, progress: float, clock: float,
		pose: StringName, firing: float, opacity: float) -> void:
	if opacity <= 0.0:
		return
	var radius := 7.0 + 1.5 * sin(clock * 8.0)
	radius += firing * 4.0 + (2.0 if pose == &"windup" else 0.0)
	var color := GOLD if animation == "victory" or pose == &"hit" else VIOLET
	canvas.draw_circle(point, radius + 5.0, Color(color, opacity * .24))
	canvas.draw_arc(point, radius + 2.0, 0.0, TAU, 12, Color(color, opacity), 2)
	var diamond := PackedVector2Array([point + Vector2.UP * radius, point + Vector2.RIGHT * radius,
		point + Vector2.DOWN * radius, point + Vector2.LEFT * radius])
	canvas.draw_colored_polygon(diamond, Color(color, opacity))
	canvas.draw_rect(Rect2(point.round() - Vector2.ONE * 2, Vector2.ONE * 4), Color("#f9e3ff", opacity))
	if animation == "victory":
		for index: int in range(7):
			var ray := Vector2.from_angle(index * TAU / 7.0)
			var bend := point + ray * 17.0 + ray.orthogonal() * (3 + index % 4)
			var end := bend + ray * (12.0 + progress * 35.0)
			canvas.draw_polyline(PackedVector2Array([point, bend, end]), Color(GOLD, opacity), 2)


func _ripples(canvas: CanvasItem, point: Vector2, progress: float, color: Color) -> void:
	for index: int in range(3):
		var radius := 18.0 + progress * 52.0 + index * 13.0
		var line := PackedVector2Array()
		for step: int in range(29):
			var angle := TAU * step / 28.0
			line.append(point + Vector2(cos(angle) * radius, sin(angle) * radius * .24))
		canvas.draw_polyline(line, Color(color, (1.0 - progress) * .67), 2)
