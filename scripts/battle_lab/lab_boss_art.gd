extends RefCounted

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const ATLAS := preload("res://assets/battle_lab/fighters/klaksa/front.png")
const IDLE_HEIGHT := 116.0
const Water := preload("res://scripts/battle_lab/lab_water_fx.gd")
const GOLD := Color("#ffd487")
const VIOLET := Color("#db8dfe")
const CORE_ANCHORS := [Vector2(95, 114), Vector2(96, 114), Vector2(96, 111), Vector2(95, 116)]
const CORE_SHAPE := [Vector2(-7, 1), Vector2(-4, -2), Vector2(-1, -3), Vector2(2, -2),
	Vector2(5, -2), Vector2(7, 1), Vector2(3, 3), Vector2(-3, 3)]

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
	var frame := _frame(pose)
	var body := Sprites.destination(center, scale)
	_draw_body(canvas, frame, body, tint)
	if animation == "phase_in" and stage == 1:
		var water := feet + Vector2(0, -height_scale * .10)
		Water.bubbles(canvas, water - Vector2(32, 0), 33.0, clock, sin(progress * PI))
		Water.bubbles(canvas, water + Vector2(29, 5), 41.0, clock + .22, sin(progress * PI))
	if stage == 0:
		_draw_arm_count(canvas, center, height_scale, tint)
	if stage < 2:
		return center - Vector2(height_scale * .071, height_scale * .426)
	var texel := body.size / Sprites.TILE
	var anchor: Vector2 = CORE_ANCHORS[frame]
	var core := body.position + anchor * texel
	if animation == "victory":
		_dissolve_core(canvas, core, texel, progress, tint.a)
	else:
		var pulse := .86 + .13 * sin(clock * 8.0) + motion.dot(Vector2(.20, .24))
		var reveal := smoothstep(.38, .95, progress) if animation == "phase_in" else 1.0
		_draw_core(canvas, core, texel * pulse, GOLD if pose == &"hit" else VIOLET, reveal * tint.a)
	return core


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


func _draw_core(canvas: CanvasItem, point: Vector2, texel: Vector2, color: Color, opacity: float) -> void:
	if opacity <= 0.0:
		return
	var glow := PackedVector2Array()
	var seam := PackedVector2Array()
	for offset: Vector2 in CORE_SHAPE:
		glow.append(point + offset * texel * 1.62)
		seam.append(point + offset * texel)
	canvas.draw_colored_polygon(glow, Color(color, opacity * .29))
	canvas.draw_colored_polygon(seam, Color(color, opacity * .86))
	canvas.draw_line(point + Vector2(-4, .4) * texel, point + Vector2(3, -.9) * texel,
		Color("#fff0e7", opacity * .83), maxf(.6, texel.y * 1.2))


func _dissolve_core(canvas: CanvasItem, core: Vector2, texel: Vector2, progress: float, opacity: float) -> void:
	var flash := 1.0 - smoothstep(.06, .37, progress)
	_draw_core(canvas, core, texel * lerpf(.48, 1.4, flash), GOLD, flash * opacity)
	if progress >= .55:
		return
	for index: int in range(12):
		var spark := clampf((progress - index * .005) / .48, 0.0, 1.0)
		var spread := sin(index * 2.41) * lerpf(8.0, 32.0, spark)
		var drift := Vector2(spread, sin(index * 1.9) * 7.0 + spark * 15.0) * texel
		var point := (core + drift).round()
		var size := Vector2(1 + index % 3, 1) * texel
		var alpha := smoothstep(0.0, .13, spark) * (1.0 - spark) * opacity
		canvas.draw_rect(Rect2(point, size), Color(GOLD, alpha))


func _ripples(canvas: CanvasItem, point: Vector2, progress: float, color: Color) -> void:
	for index: int in range(3):
		var radius := 18.0 + progress * 52.0 + index * 13.0
		var line := PackedVector2Array()
		for step: int in range(29):
			var angle := TAU * step / 28.0
			line.append(point + Vector2(cos(angle) * radius, sin(angle) * radius * .24))
		canvas.draw_polyline(line, Color(color, (1.0 - progress) * .67), 2)
