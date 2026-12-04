extends RefCounted

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const Shadows := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
const PROFILE := [
	preload("res://assets/battle_lab/fighters/slovozhor/profile-idle.png"),
	preload("res://assets/battle_lab/fighters/slovozhor/profile-windup.png"),
	preload("res://assets/battle_lab/fighters/slovozhor/profile-attack.png"),
	preload("res://assets/battle_lab/fighters/slovozhor/profile-recover.png"),
]
const FRONT := preload("res://assets/battle_lab/fighters/slovozhor/front.png")
const AMBER := Color("#ffb078")
const EMBER := Color("#e85e56")
const SHADE := Color("#681f2b")

enum Gesture { IDLE, EXTRACT_MISSING, EXTRACT_ALL, SCATTER, SHIFT, DOWN }

func draw_actor(canvas: CanvasItem, feet: Vector2, clock: float, gesture: Gesture,
		progress: float, charge: float, release: float, hurt: float) -> void:
	var frame := _pose(gesture, progress, charge, release, hurt)
	var collapse := smoothstep(.08, .83, progress) if gesture == Gesture.DOWN else 0.0
	var gathering := sin(clampf(progress, 0.0, 1.0) * PI) if gesture != Gesture.IDLE else 0.0
	var attack := sin(clampf(release, 0.0, 1.0) * PI)
	var breath := sin(clock * 4.1)
	var recoil := sin(clock * 44.0) * hurt * 4.0
	var lean := Vector2(recoil, attack * 6.0 - gathering * 3.0)
	var scale := Vector2(1.12 + attack * .055 - breath * .016, 1.10 + breath * .016 + gathering * .05)
	scale.y *= 1.0 - .64 * collapse
	var tint := Color.WHITE.lerp(Color("#ffb4a1"), hurt * .78)
	tint = tint.lerp(Color("#6e5861"), collapse)
	tint.a = 1.0 - collapse
	var shade := .88 * (1.0 - collapse)
	Shadows.shadow(canvas, feet + Vector2(0, 1), 75, shade)
	_smoke(canvas, feet, clock, maxf(gathering * .77, maxf(charge * .78, collapse * .85)), 1.0 - collapse * .66)
	var destination := Sprites.destination(feet + lean, scale)
	if gesture == Gesture.DOWN:
		_crumble(canvas, destination, Sprites.region(frame), tint, progress)
	else:
		canvas.draw_texture_rect_region(FRONT, destination, Sprites.region(frame), tint)
	if charge > .0 or gesture in [Gesture.EXTRACT_ALL, Gesture.EXTRACT_MISSING, Gesture.SCATTER]:
		var glow := maxf(charge, gathering * .78) * tint.a
		var center := feet + lean + Vector2(0, -57.0)
		embers(canvas, center, Vector2.DOWN, clock * .66, glow, 12.0)


func _pose(gesture: Gesture, progress: float, charge: float, release: float, hurt: float) -> int:
	if hurt > .21 or gesture == Gesture.DOWN:
		return Sprites.Pose.RECOVERY
	if gesture in [Gesture.EXTRACT_MISSING, Gesture.EXTRACT_ALL, Gesture.SHIFT]:
		return Sprites.Pose.WINDUP
	if gesture == Gesture.SCATTER:
		return Sprites.Pose.SWING if progress < .79 else Sprites.Pose.RECOVERY
	if release > .58:
		return Sprites.Pose.SWING
	if charge > .12:
		return Sprites.Pose.WINDUP
	return Sprites.Pose.RECOVERY if release > .11 else Sprites.Pose.IDLE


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


static func _smoke(canvas: CanvasItem, feet: Vector2, clock: float, heat: float, opacity: float) -> void:
	for index: int in range(13):
		var breath := fposmod(clock * (.21 + heat * .14) + index * .171, 1.0)
		var sign := -1.0 if index % 2 == 0 else 1.0
		var x := sign * (34.0 + index % 5 * 8.0 + 29.0 * breath)
		var y := 10.0 + breath * (87.0 + 41.0 * heat)
		var rise := feet + Vector2(x, -y)
		var drift := 6.0 * sin(clock * 2.4 + index * 1.23)
		var ribbon := PackedVector2Array([rise + Vector2(-4.0, 12.0), rise + Vector2(drift, 2.0),
			rise + Vector2(drift * .5 + 6.0, -6.0), rise + Vector2(drift - 3.0, -13.0)])
		var alpha := sin(breath * PI) * opacity * (.23 + heat * .29)
		canvas.draw_polyline(ribbon, Color("#110e18", alpha * .89), 8.0 + 4.0 * heat)
		canvas.draw_polyline(ribbon, Color(SHADE, alpha), 2.0 + heat * 1.4)


static func profile(canvas: CanvasItem, feet: Vector2, frame: int, clock: float) -> Vector2:
	var texture: Texture2D = PROFILE[frame]
	var extent := texture.get_size() * Vector2(.92, .92 + sin(clock * 4.4) * .012)
	var pivot := .67 if frame == Sprites.Pose.SWING else .5
	var target := Rect2((feet - Vector2(extent.x * pivot, extent.y)).round(), extent.round())
	Shadows.shadow(canvas, feet + Vector2(0, 2), 49.0, .74)
	_smoke(canvas, feet, clock, .68 if frame == Sprites.Pose.WINDUP else .14, .82)
	canvas.draw_texture_rect(texture, target, false)
	return target.position + extent * Vector2(.10 if frame == Sprites.Pose.SWING else .32, .48)


static func bolt(canvas: CanvasItem, center: Vector2, axis: Vector2, radius: float, clock: float) -> void:
	var side := axis.orthogonal()
	var lead := center + axis * radius * .85
	var tail := center - axis * radius * (2.70 + .36 * sin(clock * 16.0))
	var ember := PackedVector2Array([lead, center + side * radius * .56, tail,
		center - side * radius * .61])
	canvas.draw_colored_polygon(ember, Color("#822535"))
	var flame := PackedVector2Array([lead, center + side * radius * .30,
		center - axis * radius * 1.6, center - side * radius * .34])
	canvas.draw_colored_polygon(flame, EMBER)
	canvas.draw_line(lead - axis * 2.0, center - axis * radius * .49, AMBER, maxf(1.6, radius * .20))


static func embers(canvas: CanvasItem, center: Vector2, axis: Vector2, age: float,
		opacity: float, radius: float) -> void:
	for index: int in range(8):
		var beat := fposmod(age * 2.4 + index * .169, 1.0)
		var path := axis.rotated((index - 3.5) * .33)
		var p := center + path * radius * (.26 + beat) + Vector2(0, -beat * 4.0)
		canvas.draw_line(p - path * (3.0 - beat * 2.0), p,
			Color(AMBER if index % 3 == 0 else EMBER, opacity * sin(beat * PI)), 1.4)


static func tether(canvas: CanvasItem, start: Vector2, end: Vector2, clock: float, opacity: float) -> void:
	var curve := PackedVector2Array()
	var normal := start.direction_to(end).orthogonal()
	for index: int in range(12):
		var t := index / 11.0
		var sway := sin(t * PI) * sin(t * 11.0 - clock * 9.0) * 7.0
		curve.append(start.lerp(end, t) + normal * sway)
	canvas.draw_polyline(curve, Color(SHADE, opacity * .83), 4.0)
	canvas.draw_polyline(curve, Color(EMBER, opacity * .88), 1.6)
