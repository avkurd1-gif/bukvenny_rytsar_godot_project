extends RefCounted

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const AttackShadows := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
const InkCollapse := preload("res://scripts/battle_lab/lab_ink_collapse.gd")
const ATLAS := preload("res://assets/battle_lab/fighters/blot/front.png")
const IDLE_CYCLE := preload("res://assets/battle_lab/fighters/blot/idle_cycle.png")
const ATTACK_CYCLE := preload("res://assets/battle_lab/fighters/blot/attack_cycle.png")
const CELL := Vector2(128, 128)
const IDLE_ORIGIN := Vector2(65, 99)
const ATTACK_ORIGIN := Vector2(65, 100)
const SCALE := 1.25
const STRIKE_FRAME := 5
const RECOVERY_FRAME := 14
const ATTACK_FPS := 15.0
const IDLE_FRAME_COUNT := 22 # The final three cells repeat the opening pose.
const IDLE_FPS := 11.0
const TENTACLE_TIP := Vector2(46, 110) - Sprites.FEET


static func draw(canvas: CanvasItem, foot: Vector2, clock: float, windup: float,
		release: float, hit: float, opacity: float, attack_age: float) -> Vector2:
	var pigment := Color.WHITE.lerp(Color("#ffd8a1"), hit * .72)
	pigment.a = opacity
	var frame := attack_frame(windup, attack_age)
	var cycle := ATTACK_CYCLE
	var origin := ATTACK_ORIGIN
	if frame < 0:
		cycle = IDLE_CYCLE
		origin = IDLE_ORIGIN
		var idle_time := maxf(0.0, attack_age - (RECOVERY_FRAME - STRIKE_FRAME) / ATTACK_FPS) if is_finite(attack_age) else clock
		frame = floori(idle_time * IDLE_FPS) % IDLE_FRAME_COUNT
	var tip := foot + TENTACLE_TIP
	if release >= .48:
		var ground := Vector2(tip.x + 3, foot.y + 5)
		var handle := foot.lerp(ground, .49) + Vector2(2, 4)
		AttackShadows.trail(canvas, PackedVector2Array([foot, handle, ground]), Vector2.ZERO, 9.0, pigment.a * .60)
	@warning_ignore("integer_division")
	var cell := Vector2(frame % 5, frame / 5) * CELL
	var destination := Rect2((foot - origin * SCALE).round(), CELL * SCALE)
	canvas.draw_texture_rect_region(cycle, destination, Rect2(cell, CELL), pigment)
	return tip


static func attack_frame(windup: float, attack_age: float) -> int:
	var recovery := STRIKE_FRAME + floori(attack_age * ATTACK_FPS) if is_finite(attack_age) else RECOVERY_FRAME
	if recovery < RECOVERY_FRAME:
		return recovery
	if windup > 0.0:
		return mini(floori(windup * STRIKE_FRAME), STRIKE_FRAME - 1)
	return -1


static func draw_defeat(canvas: CanvasItem, foot: Vector2, progress: float) -> void:
	var fall := smoothstep(.045, .55, progress)
	var opacity := 1.0 - smoothstep(.33, .71, progress)
	var ground := foot + Vector2(0, 3.0 * fall)
	AttackShadows.shadow(canvas, ground + Vector2(0, 1), 49.0 + 17.0 * fall, .59 * opacity)
	InkCollapse.pool(canvas, ground, 157.0, smoothstep(.14, .72, progress), Color("#af92d3"))
	if opacity > .0:
		var shiver := sin(progress * 45.0) * (1.0 - fall) * 5.0
		var extent := Vector2(1.0 + fall * .36, 1.0 - .88 * fall)
		var ink := Color.WHITE.lerp(Color("#855da4"), fall * .71)
		Sprites.draw(canvas, ATLAS, Sprites.Pose.RECOVERY, ground + Vector2(shiver, 0), extent, Color(ink, opacity))
	InkCollapse.drops(canvas, ground, 112.0, progress)
