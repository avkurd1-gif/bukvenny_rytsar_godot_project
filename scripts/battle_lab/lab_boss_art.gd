extends RefCounted

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const ATLAS := preload("res://assets/battle_lab/fighters/klaksa/front.png")
const IDLE_HEIGHT := 116.0
const Water := preload("res://scripts/battle_lab/lab_water_fx.gd")
const Tentacle := preload("res://scripts/battle_lab/lab_ink_tentacle.gd")
const InkCollapse := preload("res://scripts/battle_lab/lab_ink_collapse.gd")
const GOLD := Color("#ffd487")
const VIOLET := Color("#db8dfe")
const CORE_ANCHOR := Vector2(95, 114)
const CORE_SHAPE := [Vector2(-7, 1), Vector2(-4, -2), Vector2(-1, -3), Vector2(2, -2),
	Vector2(5, -2), Vector2(7, 1), Vector2(3, 3), Vector2(-3, 3)]

var stage := 0


static func core_offset(height: float) -> Vector2:
	return (CORE_ANCHOR - Sprites.FEET) * (height * .91 / IDLE_HEIGHT)


func draw_attack(canvas: CanvasItem, feet: Vector2, target: Vector2, age: float) -> void:
	# Silhouette motion only. The arena draws the separate impact and owns its hitbox.
	var lead := -1.0 if target.x < feet.x else 1.0
	for index: int in range(2):
		var side := lead if index == 1 else -lead
		var time := age - (.075 if index == 0 else 0.0)
		var coil := smoothstep(-.58, -.20, time) * (1.0 - smoothstep(-.20, .04, time))
		var whip := smoothstep(-.21, .045, time) * (1.0 - smoothstep(.10, .46, time))
		var strength := maxf(coil, whip)
		if strength < .025:
			continue
		var root := feet + Vector2(67.0 * side, -6.0 - index * 6.0)
		var toward := root.direction_to(target)
		var distance := clampf(root.distance_to(target) * .52, 40.0, 100.0)
		var spread := toward.orthogonal() * side * 16.0
		var tip := root + Vector2(48.0 * side, -15.0) * coil + (toward * distance + spread) * whip
		Tentacle.draw(canvas, root, tip, (22.0 + index * 6.0) * strength,
			side * (30.0 * coil - 23.0 * whip), 24.0 * coil + 12.0 * whip, strength,
			27.0 * coil + 4.0 * whip, .82)


func draw_actor(canvas: CanvasItem, feet: Vector2, height: float, transition: float,
		hit: float, defeat: float, clock: float) -> void:
	if defeat > 0.0:
		_sink_below_water(canvas, feet, height, defeat, clock)
		return
	var tint := Color.WHITE.lerp(Color("#ffd487"), hit * .65)
	var scale := Vector2.ONE * (height * .91 / IDLE_HEIGHT)
	if transition >= 0.0:
		var wave := sin(transition * PI)
		_ripples(canvas, feet + Vector2(0, 5), transition, Color(VIOLET, wave))
	Sprites.draw(canvas, ATLAS, Sprites.Pose.IDLE, feet, scale, tint)
	if stage == 2:
		var reveal := smoothstep(.25, .92, transition) if transition >= 0.0 else 1.0
		var pulse := .86 + .13 * sin(clock * 8.0)
		_draw_core(canvas, feet + core_offset(height), scale * pulse, GOLD if hit > 0.0 else VIOLET, reveal)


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


func _sink_below_water(canvas: CanvasItem, feet: Vector2, height: float, progress: float, clock: float) -> void:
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
	if stage == 2 and progress < .24:
		var fade := 1.0 - smoothstep(.035, .24, progress)
		_draw_core(canvas, body.position + CORE_ANCHOR * scale, scale * lerpf(.45, 1.0, fade), GOLD, fade)
	var churn := smoothstep(.09, .29, progress) * (1.0 - smoothstep(.67, .99, progress))
	if churn > .01:
		Water.bubbles(canvas, surface + Vector2(-height * .24, 1), height * .47, clock, churn * .84)
		Water.bubbles(canvas, surface + Vector2(height * .22, 4), height * .41, clock + .29, churn * .76)
		Water.splash(canvas, surface, Vector2.DOWN, height * .67, inverse_lerp(.20, .86, progress))
	_ripples(canvas, surface, smoothstep(.13, 1.0, progress), Color("#a3abd5", churn))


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
