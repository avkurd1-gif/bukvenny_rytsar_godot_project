extends RefCounted

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const AttackShadows := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
const ATLAS := preload("res://assets/battle_lab/fighters/blot/front.png")
const TENTACLE_TIP := Vector2(46, 110) - Sprites.FEET


static func pose(windup: float, release: float, hit: float) -> int:
	if release >= .48:
		return Sprites.Pose.SWING
	if release > 0.0 or hit > .08:
		return Sprites.Pose.RECOVERY
	if windup > .20:
		return Sprites.Pose.WINDUP
	return Sprites.Pose.IDLE


static func draw(canvas: CanvasItem, foot: Vector2, clock: float, windup: float,
		release: float, hit: float, opacity: float, sink: float) -> Vector2:
	var pigment := Color.WHITE.lerp(Color("#ffd8a1"), hit * .72)
	pigment.a = opacity
	var sway := sin(clock * 4.0) * .019
	var size := Vector2(1.0 + sway + sink * .22, (1.0 - sway) * (1.0 - sink * .87))
	var frame := pose(windup, release, hit)
	var tip := foot + TENTACLE_TIP * size
	if frame == Sprites.Pose.SWING:
		var ground := Vector2(tip.x + 3, foot.y + 5)
		var handle := foot.lerp(ground, .49) + Vector2(2, 4)
		AttackShadows.trail(canvas, PackedVector2Array([foot, handle, ground]), Vector2.ZERO, 9.0, pigment.a * .60)
	Sprites.draw(canvas, ATLAS, frame, foot, size, pigment)
	return tip
