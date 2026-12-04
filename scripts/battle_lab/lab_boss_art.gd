extends RefCounted

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const ATLAS := preload("res://assets/battle_lab/fighters/klaksa/front.png")
const IDLE_HEIGHT := 116.0
const Water := preload("res://scripts/battle_lab/lab_water_fx.gd")
const InkCollapse := preload("res://scripts/battle_lab/lab_ink_collapse.gd")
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
	if animation == "victory":
		return _sink_below_water(canvas, feet, height_scale, progress, clock)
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
	if pose == &"hit":
		var impact := 1.0 - smoothstep(.45, 1.0, progress)
		center.x += sin(clock * 44.0) * impact * 6.0
		tint = tint.lerp(GOLD, impact * .65)
	var scale := Vector2(1.0 - .065 * motion.x + .14 * motion.y, 1.0 + .16 * motion.x - .10 * motion.y)
	scale *= height_scale * .91 * size_scale / IDLE_HEIGHT
	center.y += height_scale * (.059 * motion.y - .024 * motion.x)
	if motion.length_squared() > .001:
		var water := feet + Vector2(sin(clock * 7.0) * 23.0, 4.0)
		Water.bubbles(canvas, water, 52.0, clock, motion.x * .58 + motion.y * .92)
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


func _sink_below_water(canvas: CanvasItem, feet: Vector2, height: float, progress: float, clock: float) -> Vector2:
	var fold := smoothstep(.04, .45, progress)
	var depth := smoothstep(.17, .90, progress)
	var surface := feet + Vector2(0, 3.0)
	var tremor := sin(progress * 43.0) * (1.0 - fold) * 6.0 if shake else 0.0
	var center := feet + Vector2(tremor, depth * height * 1.14)
	var scale := Vector2(1.0 - .20 * fold, 1.0 - .18 * fold) * height * .91 / IDLE_HEIGHT
	var frame := Sprites.Pose.RECOVERY
	var body := Sprites.destination(center, scale)
	var ink := Color("#8791b5").lerp(Color("#302942"), depth)
	ink.a = smoothstep(.09, .28, progress) * (1.0 - smoothstep(.72, 1.0, progress))
	InkCollapse.pool(canvas, surface, height * 1.32, smoothstep(.09, .55, progress), ink)
	var palette := Color.WHITE.lerp(Color("#997eb2"), depth * .88)
	_draw_above_surface(canvas, body, Sprites.region(frame), surface.y, clock, depth, palette)
	if stage == 2 and progress < .24:
		var anchor: Vector2 = CORE_ANCHORS[frame]
		var fade := 1.0 - smoothstep(.035, .24, progress)
		_draw_core(canvas, body.position + anchor * scale, scale * lerpf(.45, 1.0, fade), GOLD, fade)
	var churn := smoothstep(.09, .29, progress) * (1.0 - smoothstep(.67, .99, progress))
	if churn > .01:
		Water.bubbles(canvas, surface + Vector2(-height * .24, 1), height * .47, clock, churn * .84)
		Water.bubbles(canvas, surface + Vector2(height * .22, 4), height * .41, clock + .29, churn * .76)
		Water.splash(canvas, surface, Vector2.DOWN, height * .67, inverse_lerp(.20, .86, progress))
	_ripples(canvas, surface, smoothstep(.13, 1.0, progress), Color("#a3abd5", churn))
	return surface - Vector2(0, height * .44)


func _draw_above_surface(canvas: CanvasItem, destination: Rect2, region: Rect2,
		waterline: float, clock: float, depth: float, tint: Color) -> void:
	const SLICES := 9
	var x := destination.size.x / SLICES
	var u := region.size.x / SLICES
	for index: int in SLICES:
		var wave := sin(index * 1.8 + clock * 12.0) * sin(depth * PI) * 4.0
		var height := clampf(waterline + wave - destination.position.y, 0.0, destination.size.y)
		if height < 1.0:
			continue
		var target := Rect2(destination.position + Vector2(index * x, 0), Vector2(x, height))
		var source := Rect2(region.position + Vector2(index * u, 0), Vector2(u, region.size.y * height / destination.size.y))
		canvas.draw_texture_rect_region(ATLAS, target, source, tint)


func _ripples(canvas: CanvasItem, point: Vector2, progress: float, color: Color) -> void:
	for index: int in range(3):
		var radius := 18.0 + progress * 52.0 + index * 13.0
		var line := PackedVector2Array()
		for step: int in range(29):
			var angle := TAU * step / 28.0
			line.append(point + Vector2(cos(angle) * radius, sin(angle) * radius * .24))
		canvas.draw_polyline(line, Color(color, color.a * (1.0 - progress) * .67), 2)
