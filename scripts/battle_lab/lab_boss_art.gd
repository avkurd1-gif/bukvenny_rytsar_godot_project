extends RefCounted

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const ATLAS := preload("res://assets/battle_lab/fighters/klaksa/front.png")
const IDLE_HEIGHT := 116.0
const WINDUP_TIME := .66
const SWING_TIME := .20
const RECOVERY_TIME := .44
const Water := preload("res://scripts/battle_lab/lab_water_fx.gd")
const InkCollapse := preload("res://scripts/battle_lab/lab_ink_collapse.gd")
const GOLD := Color("#ffd487")

static func draw_actor(canvas: CanvasItem, feet: Vector2, height: float,
		hit: float, defeat: float, clock: float, attack_age: float, idle_pulse := true) -> void:
	if defeat > 0.0:
		_sink_below_water(canvas, feet, height, defeat, clock)
		return
	var center := feet
	var frame := Sprites.Pose.IDLE
	var motion := Vector2.ZERO
	var size_scale := 1.0 + .022 * sin(clock * 5.2) if idle_pulse else 1.0
	var tint := Color.WHITE
	if hit > 0.0:
		frame = Sprites.Pose.RECOVERY
		var impact := 1.0 - smoothstep(.45, 1.0, 1.0 - hit)
		center.x += sin(clock * 44.0) * impact * 6.0
		tint = tint.lerp(GOLD, impact * .65)
	elif attack_age < 0.0:
		frame = Sprites.Pose.WINDUP
		motion.x = 1.0 - smoothstep(0.0, WINDUP_TIME, -attack_age)
	elif attack_age < SWING_TIME:
		frame = Sprites.Pose.SWING
		motion.y = sin(attack_age / SWING_TIME * PI)
	elif attack_age < RECOVERY_TIME:
		frame = Sprites.Pose.RECOVERY
	var scale := Vector2(1.0 - .065 * motion.x + .14 * motion.y, 1.0 + .16 * motion.x - .10 * motion.y)
	scale *= height * .91 * size_scale / IDLE_HEIGHT
	center.y += height * (.059 * motion.y - .024 * motion.x)
	if motion.length_squared() > .001:
		var water := feet + Vector2(sin(clock * 7.0) * 23.0, 4.0)
		Water.bubbles(canvas, water, 52.0, clock, motion.x * .58 + motion.y * .92)
	var body := Sprites.destination(center, scale)
	canvas.draw_texture_rect_region(ATLAS, body, Sprites.region(frame), tint)


static func _sink_below_water(canvas: CanvasItem, feet: Vector2, height: float, progress: float, clock: float) -> void:
	var fold := smoothstep(.04, .45, progress)
	var depth := smoothstep(.17, .90, progress)
	var surface := feet + Vector2(0, 3.0)
	var center := feet + Vector2(0, depth * height * 1.14)
	var scale := Vector2(1.0 - .20 * fold, 1.0 - .18 * fold) * height * .91 / IDLE_HEIGHT
	var frame := Sprites.Pose.IDLE
	var body := Sprites.destination(center, scale)
	var ink := Color("#8791b5").lerp(Color("#302942"), depth)
	ink.a = smoothstep(.09, .28, progress) * (1.0 - smoothstep(.72, 1.0, progress))
	InkCollapse.pool(canvas, surface, height * 1.32, smoothstep(.09, .55, progress), ink)
	var palette := Color.WHITE.lerp(Color("#997eb2"), depth * .88)
	_draw_above_surface(canvas, body, Sprites.region(frame), surface.y, clock, depth, palette)
	var churn := smoothstep(.09, .29, progress) * (1.0 - smoothstep(.67, .99, progress))
	if churn > .01:
		Water.bubbles(canvas, surface + Vector2(-height * .24, 1), height * .47, clock, churn * .84)
		Water.bubbles(canvas, surface + Vector2(height * .22, 4), height * .41, clock + .29, churn * .76)
		Water.splash(canvas, surface, Vector2.DOWN, height * .67, inverse_lerp(.20, .86, progress))
	_ripples(canvas, surface, smoothstep(.13, 1.0, progress), Color("#a3abd5", churn))


static func _draw_above_surface(canvas: CanvasItem, destination: Rect2, region: Rect2,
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


static func _ripples(canvas: CanvasItem, point: Vector2, progress: float, color: Color) -> void:
	for index: int in range(3):
		var radius := 18.0 + progress * 52.0 + index * 13.0
		var line := PackedVector2Array()
		for step: int in range(29):
			var angle := TAU * step / 28.0
			line.append(point + Vector2(cos(angle) * radius, sin(angle) * radius * .24))
		canvas.draw_polyline(line, Color(color, color.a * (1.0 - progress) * .67), 2)
