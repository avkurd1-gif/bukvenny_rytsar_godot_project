extends RefCounted

const LAKE := preload("res://assets/battle_lab/backdrops/black-lake.webp")
const FRAMES := preload("res://assets/battle_lab/fighters/klaksa/frames.tres")
const Water := preload("res://scripts/battle_lab/lab_water_fx.gd")
const GOLD := Color("#ffd487")
const VIOLET := Color("#db8dfe")
const RITUAL := "АВГДЖЗКЛМНОПРСТУ"

var stage := 0
var tentacles := 3
var shake := true


func render(canvas: Control, pose: StringName, animation: String, progress: float, clock: float, firing: bool) -> Vector2:
	var span := canvas.size
	var center := Vector2(span.x * .60, span.y - 6.0)
	var ratio := span.x / span.y
	var region_width := minf(480.0, ratio * 210.0)
	var lake_view := Rect2((480.0 - region_width) * .5, 0, region_width, region_width / ratio)
	canvas.draw_texture_rect_region(LAKE, Rect2(Vector2.ZERO, span), lake_view)
	canvas.draw_rect(Rect2(Vector2.ZERO, span), Color("#0e1028", .16))
	var size_scale := 1.0 + .022 * sin(clock * 5.2)
	var tint := Color.WHITE
	if stage == 1:
		size_scale *= .91
		tint = Color("#c4a8e7")
	if animation == "phase_in":
		var ripple := sin(progress * PI)
		center.y += ripple * span.y * (.54 if stage == 1 else .27)
		if shake:
			center.x += sin(progress * 56.0) * ripple * 5.0
		_ripples(canvas, center, progress, GOLD if stage == 2 else VIOLET)
	if animation == "victory":
		center.y += smoothstep(.10, .72, progress) * span.y * .45
		tint.a = 1.0 - smoothstep(.11, .65, progress)
		_ripples(canvas, center, minf(progress * 1.32, 1.0), GOLD)
	var texture := FRAMES.get_frame_texture(pose, 0)
	var height := span.y * .91 * size_scale
	var dimensions := texture.get_size() * height / 139.0
	var at := (center - Vector2(dimensions.x * .50, dimensions.y)).round()
	_draw_body(canvas, texture, Rect2(at, dimensions.round()), tint)
	if animation == "phase_in" and stage == 1:
		var water := Vector2(span.x * .60, span.y * .87)
		Water.bubbles(canvas, water - Vector2(32, 0), 33.0, clock, sin(progress * PI))
		Water.bubbles(canvas, water + Vector2(29, 5), 41.0, clock + .22, sin(progress * PI))
	if stage == 0:
		_draw_arm_count(canvas, center, span, tint)
	elif stage == 2:
		_core(canvas, center + Vector2(span.y * .02, -span.y * .47), animation, progress, clock, pose, firing, tint.a)
	if animation == "victory":
		_ritual(canvas, Vector2(span.x * .53, span.y * .76), span, smoothstep(.39, .87, progress))
	return center


func _draw_body(canvas: Control, texture: Texture2D, target: Rect2, tint: Color) -> void:
	if stage != 0 or tentacles >= 3:
		canvas.draw_texture_rect(texture, target, false, tint)
		return
	var source := Rect2(Vector2.ZERO, texture.get_size())
	var left := .18 if tentacles <= 1 else 0.0
	var right := .18
	var keep := 1.0 - left - right
	_piece(canvas, texture, target, source, left, keep, tint)
	var receding := Color(tint, tint.a * .27)
	_piece(canvas, texture, target, source, left + keep, right, receding)
	if left > 0.0:
		_piece(canvas, texture, target, source, 0.0, left, receding)


func _piece(canvas: Control, texture: Texture2D, target: Rect2, source: Rect2,
		left: float, width: float, tint: Color) -> void:
	var destination := Rect2(target.position + Vector2(left * target.size.x, 0), target.size * Vector2(width, 1))
	var region := Rect2(source.position + Vector2(left * source.size.x, 0), source.size * Vector2(width, 1))
	canvas.draw_texture_rect_region(texture, destination, region, tint)


func _draw_arm_count(canvas: Control, center: Vector2, span: Vector2, tint: Color) -> void:
	for index: int in tentacles:
		var offset := (index - (tentacles - 1) * .5) * 13.0
		var point := center + Vector2(offset, -span.y * .04)
		canvas.draw_line(point - Vector2(3, 0), point + Vector2(3, 0), Color(VIOLET, tint.a), 3)


func _core(canvas: Control, point: Vector2, animation: String, progress: float, clock: float,
		pose: StringName, firing: bool, opacity: float) -> void:
	if opacity <= 0.0:
		return
	var radius := 7.0 + 1.5 * sin(clock * 8.0)
	if pose == &"windup" or firing:
		radius += 3.0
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


func _ripples(canvas: Control, point: Vector2, progress: float, color: Color) -> void:
	for index: int in range(3):
		var radius := 18.0 + progress * 52.0 + index * 13.0
		var line := PackedVector2Array()
		for step: int in range(29):
			var angle := TAU * step / 28.0
			line.append(point + Vector2(cos(angle) * radius, sin(angle) * radius * .24))
		canvas.draw_polyline(line, Color(color, (1.0 - progress) * .67), 2)


func _ritual(canvas: Control, point: Vector2, span: Vector2, opacity: float) -> void:
	if opacity <= 0.0:
		return
	var x := span.y * .58
	var y := span.y * .18
	_ellipse(canvas, point, Vector2(x, y), Color(GOLD, opacity * .90))
	_ellipse(canvas, point, Vector2(x * .74, y * .70), Color(GOLD, opacity * .55))
	var font := ThemeDB.fallback_font
	for index: int in RITUAL.length():
		var angle := TAU * index / RITUAL.length()
		var at := point + Vector2(cos(angle) * x * .87, sin(angle) * y * .83)
		canvas.draw_string(font, at + Vector2(-4, 3), RITUAL[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(GOLD, opacity))
	for index: int in range(5):
		var first := TAU * index / 5.0
		var last := TAU * (index + 2) / 5.0
		canvas.draw_line(point + Vector2(cos(first) * x * .60, sin(first) * y * .59),
			point + Vector2(cos(last) * x * .60, sin(last) * y * .59), Color(GOLD, opacity * .62), 1)


func _ellipse(canvas: Control, point: Vector2, radius: Vector2, tint: Color) -> void:
	var line := PackedVector2Array()
	for step: int in range(33):
		line.append(point + Vector2.from_angle(TAU * step / 32.0) * radius)
	canvas.draw_polyline(line, tint, 2)
