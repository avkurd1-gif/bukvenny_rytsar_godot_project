extends RefCounted

const KnightArt := preload("res://scripts/battle_lab/inkling_knight_art.gd")
const ATLAS := preload("res://assets/battle_lab/fighters/knight/brod_exit_128.png")
const CELL := Vector2(128.0, 128.0)
const FEET := Vector2(64.0, 120.0)
const COLUMNS := 25
const ATTACK_ROW := 8
const ATTACK_FRAMES := 16
const RELEASE_FRAME := 10
const RELEASE := KnightArt.RELEASE
const ATTACK_TIPS := [
	Vector2(108, 47), Vector2(108, 47), Vector2(121, 51), Vector2(78, 6), Vector2(49, 23),
	Vector2(48, 25), Vector2(48, 24), Vector2(48, 25), Vector2(52, 12), Vector2(97, 76),
	Vector2(110, 52),
]


static func region(facing: int, moving: bool, time: float, attack: float) -> Rect2:
	if attack >= 0.0:
		return Rect2(Vector2(attack_frame(attack), ATTACK_ROW) * CELL, CELL)
	var row := facing + (4 if moving else 0)
	var column := floori(time * (17.0 if moving else 5.88)) % COLUMNS
	return Rect2(Vector2(column, row) * CELL, CELL)


static func place(sprite: Sprite3D, camera: Camera3D, feet: Vector3, world_scale := 1.0) -> void:
	# Facing the projection plane prevents the shoulders and helmet from shearing off axis.
	var basis := camera.global_basis.orthonormalized()
	var foot_offset := (FEET.y - CELL.y * .5) * sprite.pixel_size * world_scale
	sprite.global_transform = Transform3D(basis.scaled_local(Vector3.ONE * world_scale),
		feet + basis.y * foot_offset)


static func attack_frame(progress: float) -> int:
	# The first follow-through pose meets the existing projectile release cue.
	if progress < RELEASE:
		return clampi(floori(progress / RELEASE * RELEASE_FRAME), 0, RELEASE_FRAME - 1)
	var follow_through := inverse_lerp(RELEASE, 1.0, progress)
	return mini(RELEASE_FRAME + floori(follow_through * (ATTACK_FRAMES - RELEASE_FRAME)),
		ATTACK_FRAMES - 1)


static func blade_tip(camera: Camera3D, feet: Vector3, world_pixel: float, progress: float) -> Vector3:
	var tip: Vector2 = ATTACK_TIPS[mini(attack_frame(progress), RELEASE_FRAME)] - FEET
	var basis := camera.global_basis.orthonormalized()
	return feet + (basis.x * tip.x - basis.y * tip.y) * world_pixel
