extends RefCounted

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const Shadows := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
const PROFILE := [
	preload("res://assets/battle_lab/fighters/slovozhor/profile-idle.png"),
	preload("res://assets/battle_lab/fighters/slovozhor/profile-windup.png"),
	preload("res://assets/battle_lab/fighters/slovozhor/profile-attack.png"),
]
const FRONT := preload("res://assets/battle_lab/fighters/slovozhor/front.png")
const RUINS := preload("res://assets/battle_lab/fighters/slovozhor/ruins-attacks.png")
const FRONT_CHEST := [Vector2(96, 52), Vector2(96, 53), Vector2(96, 45), Vector2(96, 49)]
const PROFILE_CHEST := [Vector2(87, 51), Vector2(88, 52), Vector2(87, 48)]
const RUINS_CHEST := [Vector2(99, 48), Vector2(100, 45), Vector2(99, 75), Vector2(100, 62)]
const RUINS_HAND := [Vector2(58, 34), Vector2(79, 13), Vector2(88, 130), Vector2(72, 84)]
const ARMOR_CUTS := [Vector2(-17, -9), Vector2(17, -9), Vector2(-13, 9), Vector2(13, 9),
	Vector2(-24, -4), Vector2(24, -4), Vector2(-9, -12), Vector2(10, -12),
	Vector2(-8, 24), Vector2(10, 23), Vector2(-7, 0), Vector2(7, 1)]
const FRONT_SCALE := Vector2(1.28, 1.12)
const PROFILE_SCALE := Vector2(1.19, 1.19)
const RELEASE_END := .49
const HURT_END := .05
const CORE := Color("#ffb1b8")
const ENERGY := Color("#fb3652")
const SHADE := Color("#83142f")
const BLOOM := Color("#c51843")

enum Gesture { IDLE, EXTRACT_MISSING, EXTRACT_ALL, SCATTER, SHIFT, DOWN }
enum RuinsPose { HAUL, RAISE_FIST, GROUND_POUND, PALM }

var armor_lost := 0
var _chip_age := 1.0
static var _glow_texture: GradientTexture2D


func set_armor(loss: float, impact: bool) -> void:
	armor_lost = clampi(roundi(loss * ARMOR_CUTS.size()), 0, ARMOR_CUTS.size())
	_chip_age = 0.0 if impact else 1.0


func advance(delta: float) -> void:
	_chip_age = minf(1.0, _chip_age + delta / .48)


func draw_actor(canvas: CanvasItem, feet: Vector2, clock: float, gesture: Gesture,
		progress: float, charge: float, release: float, hurt: float, ruins_pose := -1, mirrored := false) -> void:
	var frame := _pose(gesture, progress, charge, release, hurt)
	if gesture != Gesture.IDLE or hurt > HURT_END:
		ruins_pose = -1
	var collapse := smoothstep(.08, .83, progress) if gesture == Gesture.DOWN else 0.0
	var gathering := sin(clampf(progress, 0.0, 1.0) * PI) if gesture != Gesture.IDLE else 0.0
	var breath := sin(clock * 4.1)
	var recoil := Vector2(sin(hurt * PI * 2.0) * hurt * 6.0, hurt * 3.0)
	var scale := FRONT_SCALE
	if frame != Sprites.Pose.SWING and ruins_pose < 0:
		scale *= Vector2(1.0 - breath * .012, (1.0 + breath * .014) * (1.0 - .64 * collapse))
	var tint := Color.WHITE.lerp(Color("#ffb4c0"), hurt * .56)
	tint = tint.lerp(Color("#6e5861"), collapse)
	tint.a = 1.0 - collapse
	Shadows.shadow(canvas, feet + Vector2(0, 1), 66, .88 * tint.a)
	var energy := maxf(gathering * .77, maxf(charge, release * .8))
	var vigor := lerpf(1.0, .39, float(armor_lost) / ARMOR_CUTS.size())
	var aura_opacity := tint.a * vigor * (1.0 - hurt * .78)
	_aura(canvas, feet + recoil, scale, clock, energy * vigor, aura_opacity)
	var destination := Sprites.destination(feet + recoil, scale)
	if gesture == Gesture.DOWN:
		_crumble(canvas, destination, Sprites.region(frame), tint, progress)
		return
	var atlas := FRONT if ruins_pose < 0 else RUINS
	var cell := frame if ruins_pose < 0 else ruins_pose
	var pivot: Vector2 = FRONT_CHEST[frame] if ruins_pose < 0 else RUINS_CHEST[ruins_pose]
	var sprite := destination
	if ruins_pose >= 0 and mirrored:
		pivot.x = Sprites.TILE.x - pivot.x
		sprite.size.x = -sprite.size.x
	var chest := _anchor(destination, pivot)
	canvas.draw_texture_rect_region(atlas, sprite, Sprites.region(cell), tint)
	_draw_armor(canvas, chest, scale)
	_aura_foreground(canvas, feet + recoil, scale, clock, energy * vigor, aura_opacity)
	if ruins_pose < 0 and frame == Sprites.Pose.WINDUP:
		_charge_core(canvas, chest, clock, energy * vigor)


func _pose(gesture: Gesture, progress: float, charge: float, release: float, hurt: float) -> int:
	if hurt > HURT_END or gesture == Gesture.DOWN:
		return Sprites.Pose.RECOVERY
	if gesture in [Gesture.EXTRACT_MISSING, Gesture.EXTRACT_ALL, Gesture.SHIFT]:
		return Sprites.Pose.WINDUP
	if release > RELEASE_END or (gesture == Gesture.SCATTER and progress < .68):
		return Sprites.Pose.SWING
	if charge > .12:
		return Sprites.Pose.WINDUP
	return Sprites.Pose.IDLE


static func front_chest(feet: Vector2, frame: int) -> Vector2:
	return _anchor(Sprites.destination(feet, FRONT_SCALE), FRONT_CHEST[frame])


static func ruins_hand(feet: Vector2, pose: RuinsPose, mirrored: bool) -> Vector2:
	var hand: Vector2 = RUINS_HAND[pose]
	if mirrored:
		hand.x = Sprites.TILE.x - hand.x
	return _anchor(Sprites.destination(feet, FRONT_SCALE), hand)


static func _anchor(destination: Rect2, point: Vector2) -> Vector2:
	return (destination.position + point * destination.size / Sprites.TILE).round()


func _draw_armor(canvas: CanvasItem, chest: Vector2, scale: Vector2) -> void:
	for index: int in armor_lost:
		var cut: Vector2 = ARMOR_CUTS[index]
		var at := (chest + cut * scale).round()
		var side := signf(cut.x)
		var hole := PackedVector2Array([at + Vector2(-3, -3), at + Vector2(4, -2),
			at + Vector2(3, 3), at + Vector2(-2, 5)])
		canvas.draw_colored_polygon(hole, Color("#150c17"))
		canvas.draw_line(hole[1], hole[2], Color("#6d3548"), 1.2)
		canvas.draw_line(at + Vector2(side * 3, 0), at + Vector2(side * 8, 4), Color("#2b1425"), 1.5)
		if index == armor_lost - 1 and _chip_age < 1.0:
			for shard: int in range(6):
				var ray := Vector2.from_angle(shard * TAU / 6.0 + index * .7)
				var point := (at + ray * (4.0 + _chip_age * (28.0 + shard * 4.0))
					+ Vector2(0, _chip_age * _chip_age * 47.0)).round()
				var fade := 1.0 - _chip_age
				canvas.draw_colored_polygon(PackedVector2Array([point - ray * 4.0, point + ray * 3.0,
					point + ray.orthogonal() * 4.0]), Color("#493541", fade))
				canvas.draw_line(point - ray * 4.0, point + ray.orthogonal() * 4.0, Color("#edc78d", fade), 1.5)


func _crumble(canvas: CanvasItem, destination: Rect2, region: Rect2, tint: Color, progress: float) -> void:
	if tint.a <= .0:
		return
	for index: int in range(8):
		var left := index / 8.0
		var falling := smoothstep(.07 + absf(index - 3.5) * .041, .66, progress)
		var source := Rect2(region.position + Vector2(region.size.x * left, 0), region.size * Vector2(.125, 1.0))
		var shift := Vector2((index - 3.5) * 2.6, (5.0 + index % 3 * 8.0)) * falling
		var target := Rect2(destination.position + Vector2(destination.size.x * left, 0) + shift,
			destination.size * Vector2(.125, 1.0))
		canvas.draw_texture_rect_region(FRONT, target, source, Color(tint, tint.a * (1.0 - falling * .44)))


static func _aura(canvas: CanvasItem, feet: Vector2, scale: Vector2, clock: float,
		energy: float, opacity: float) -> void:
	if opacity <= .01:
		return
	var pulse := .90 + .10 * sin(clock * 4.6)
	glow(canvas, feet - Vector2(0, 65) * scale, Vector2(179, 169) * scale, BLOOM,
		opacity * pulse * (.38 + energy * .36))
	glow(canvas, feet + Vector2(0, 2), Vector2(151, 51) * scale, BLOOM, opacity * (.28 + energy * .24))
	for index: int in range(3):
		var spin := -1.0 if index == 1 else 1.0
		var center := feet - Vector2(0, 31.0 + index * 29.0) * scale
		var orbit := Vector2(49.0 + index * 2.5, 16.0 + index * 5.5) * scale
		var angle := index * 2.47 + (clock * (1.14 + index * .21) + energy * .85) * spin
		_current(canvas, center, orbit, angle, (2.09 + energy * .28) * spin, (.37 - index * .32),
			(7.0 + energy * 4.2) * pulse, opacity * (.75 + energy * .25))


static func _aura_foreground(canvas: CanvasItem, feet: Vector2, scale: Vector2, clock: float,
		energy: float, opacity: float) -> void:
	if opacity <= .02:
		return
	_current(canvas, feet - Vector2(0, 26) * scale, Vector2(49, 15) * scale,
		.32 + .39 * sin(clock * 2.6), 2.10, -.23, 4.7 + energy * 3.3, opacity * (.55 + energy * .31))
	for index: int in range(18):
		var travel := fposmod(clock * (.32 + index % 4 * .04) + index * .171, 1.0)
		var angle := travel * TAU + index * 2.39
		var offset := Vector2(cos(angle) * (45.0 + index % 5 * 4), sin(angle) * 12.0 - 20.0 - travel * 96.0)
		var at := (feet + offset * scale).round()
		var alpha := sin(travel * PI) * opacity * (.53 + energy * .44)
		var tint := CORE if index % 4 == 0 else ENERGY
		canvas.draw_rect(Rect2(at, Vector2(2.0 + index % 3, 2.0)), Color(tint, alpha))
		if index % 4 == 0:
			glow(canvas, at, Vector2(16, 16), ENERGY, alpha * .66)


static func _current(canvas: CanvasItem, center: Vector2, orbit: Vector2, start: float,
		span: float, tilt: float, width: float, opacity: float) -> void:
	var path := PackedVector2Array()
	for index: int in range(18):
		var t := index / 17.0
		var phase := start + span * t
		var bend := sin(phase * 2.0 + start * .46) * 5.0
		var step := Vector2.from_angle(phase) * (orbit + Vector2.ONE * bend)
		step.y += step.x * tilt + sin(t * TAU) * 3.4
		path.append(center + step)
	_ribbon(canvas, path, width * 2.1, Color(BLOOM, opacity * .24))
	_ribbon(canvas, path, width, Color(ENERGY, opacity * .64))
	_ribbon(canvas, path.slice(3, 16), width * .30, Color(CORE, opacity * .83))


static func _ribbon(canvas: CanvasItem, path: PackedVector2Array, width: float, tint: Color) -> void:
	var near := PackedVector2Array()
	var far := PackedVector2Array()
	var last := path.size() - 1
	for index: int in path.size():
		var tangent := path[maxi(0, index - 1)].direction_to(path[mini(last, index + 1)])
		var taper := pow(maxf(0.0, sin(float(index) / last * PI)), .63)
		var offset := tangent.orthogonal() * lerpf(.3, width * .5, taper)
		near.append(path[index] - offset)
		far.append(path[index] + offset)
	far.reverse()
	near.append_array(far)
	if Geometry2D.triangulate_polygon(near).is_empty():
		canvas.draw_polyline(path, tint, width, true)
	else:
		canvas.draw_colored_polygon(near, tint)


static func glow(canvas: CanvasItem, center: Vector2, size: Vector2, tint: Color, strength: float) -> void:
	if strength < .01:
		return
	if _glow_texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color.WHITE)
		gradient.set_color(1, Color(1, 1, 1, 0.0))
		gradient.add_point(.23, Color(1, 1, 1, .76))
		gradient.add_point(.61, Color(1, 1, 1, .29))
		_glow_texture = GradientTexture2D.new()
		_glow_texture.width = 96
		_glow_texture.height = 96
		_glow_texture.fill = GradientTexture2D.FILL_RADIAL
		_glow_texture.fill_from = Vector2(.5, .5)
		_glow_texture.fill_to = Vector2(1.0, .5)
		_glow_texture.gradient = gradient
	canvas.draw_texture_rect(_glow_texture, Rect2(center - size * .5, size), false, Color(tint, strength))


static func profile(canvas: CanvasItem, feet: Vector2, frame: int, clock: float, energy: float) -> Vector2:
	var scale := PROFILE_SCALE
	if frame == Sprites.Pose.IDLE:
		scale.y += sin(clock * 4.4) * .016
	var target := Sprites.destination(feet, scale)
	Shadows.shadow(canvas, feet + Vector2(0, 2), 49.0, .74)
	_aura(canvas, feet, scale, clock, energy, .91)
	canvas.draw_texture_rect(PROFILE[frame], target, false)
	_aura_foreground(canvas, feet, scale, clock, energy, .91)
	var chest := _anchor(target, PROFILE_CHEST[frame])
	if frame == Sprites.Pose.WINDUP:
		_charge_core(canvas, chest, clock, energy)
	return chest


static func _charge_core(canvas: CanvasItem, center: Vector2, clock: float, energy: float) -> void:
	canvas.draw_circle(center, 4.0 + energy * 5.0, Color(SHADE, energy * .54))
	for index: int in range(6):
		var progress := fposmod(clock * 3.0 + index / 6.0, 1.0)
		var ray := Vector2.from_angle(index * TAU / 6.0 + .28)
		var head := (center + ray * lerpf(23.0, 4.0, progress)).round()
		canvas.draw_line(head + ray * 4.0, head, Color(ENERGY, energy * sin(progress * PI)), 1.5)
	canvas.draw_circle(center, 1.0 + energy * 1.3, Color(CORE, energy))


static func discharge(canvas: CanvasItem, chest: Vector2, axis: Vector2, progress: float) -> void:
	var fade := 1.0 - smoothstep(.08, 1.0, progress)
	var reach := lerpf(31.0, 19.0, progress)
	var side := axis.orthogonal()
	var elbow := chest + axis * (reach * .27) + side * (3.0 + progress * 5.0)
	var point := chest + axis * (reach * .62) - side * (2.0 + progress * 4.0)
	var spark := PackedVector2Array([chest, elbow.round(), point.round(), (chest + axis * reach).round()])
	canvas.draw_polyline(spark, Color(SHADE, fade * .88), 9.0 * fade + 1.0)
	canvas.draw_polyline(spark, Color(ENERGY, fade), 4.0 * fade + 1.0)
	canvas.draw_polyline(spark, Color(CORE, fade), 1.5)
	canvas.draw_line(elbow, elbow + axis * 10.0 + side * 9.0, Color(ENERGY, fade), 1.5)
	canvas.draw_circle(chest, 3.2 * fade, Color(CORE, fade))
	sparks(canvas, chest, axis, progress * .44, fade, 19.0)


static func bolt(canvas: CanvasItem, center: Vector2, axis: Vector2, radius: float, clock: float) -> void:
	var side := axis.orthogonal()
	var lead := center + axis * radius * .85
	var tail := center - axis * radius * (2.70 + .36 * sin(clock * 16.0))
	var shell := PackedVector2Array([lead, center + side * radius * .56, tail,
		center - side * radius * .61])
	canvas.draw_colored_polygon(shell, SHADE)
	var spine := PackedVector2Array([lead, center - side * radius * .24,
		center - axis * radius * .76 + side * radius * .32, tail])
	canvas.draw_polyline(spine, ENERGY, maxf(2.0, radius * .31))
	canvas.draw_line(lead - axis * 2.0, center - side * radius * .14, CORE, maxf(1.3, radius * .18))


static func sparks(canvas: CanvasItem, center: Vector2, axis: Vector2, age: float,
		opacity: float, radius: float) -> void:
	for index: int in range(8):
		var beat := fposmod(age * 2.4 + index * .169, 1.0)
		var path := axis.rotated((index - 3.5) * .33)
		var p := center + path * radius * (.26 + beat) + Vector2(0, -beat * 4.0)
		canvas.draw_line(p - path * (3.0 - beat * 2.0), p,
			Color(CORE if index % 3 == 0 else ENERGY, opacity * sin(beat * PI)), 1.4)


static func tether(canvas: CanvasItem, start: Vector2, end: Vector2, clock: float, opacity: float,
		width := 1.6) -> void:
	var curve := PackedVector2Array()
	var normal := start.direction_to(end).orthogonal()
	for index: int in range(12):
		var t := index / 11.0
		var sway := sin(t * PI) * sin(t * 11.0 - clock * 9.0) * 7.0
		curve.append(start.lerp(end, t) + normal * sway)
	if width >= 3.0:
		canvas.draw_polyline(curve, Color(BLOOM, opacity * .28), width * 3.15)
	canvas.draw_polyline(curve, Color(SHADE, opacity * .83), width * 2.5)
	canvas.draw_polyline(curve, Color(ENERGY, opacity * .92), width)
	if width >= 3.0:
		canvas.draw_polyline(curve, Color(CORE, opacity * .63), width * .35)
		for index: int in range(3):
			var travel := fposmod(clock * 2.1 + index / 3.0, 1.0) * (curve.size() - 1)
			var step := floori(travel)
			var point := curve[step].lerp(curve[step + 1], travel - step)
			glow(canvas, point, Vector2(19, 19), ENERGY, opacity * .67)
			canvas.draw_rect(Rect2(point.round(), Vector2(3.0, 2.0)), Color(CORE, opacity))
