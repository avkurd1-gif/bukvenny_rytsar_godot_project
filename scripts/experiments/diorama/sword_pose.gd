extends RefCounted

const KnightStyle := preload("res://scripts/battle_lab/knight_style.gd")
const Art := preload("res://scripts/battle_lab/inkling_knight_art.gd")
const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const RELEASE := Art.RELEASE
const TIPS := Art.TIPS
const PIXEL_RATIO := 64.0 / 152.0

var _swing := AtlasTexture.new()


func _init() -> void:
	_swing.atlas = KnightStyle.texture(Art.ATLAS)
	_swing.filter_clip = true


func apply(sprite: Sprite3D, rest: Texture2D, rest_pixel: float, rest_height: float, progress: float) -> void:
	sprite.rotation.z = 0.0
	if progress < .05 or progress >= .94:
		sprite.texture = rest
		sprite.pixel_size = rest_pixel
		sprite.position.y = rest_height
		return
	_swing.region = Sprites.region(_pose(progress))
	sprite.texture = _swing
	sprite.pixel_size = rest_pixel * PIXEL_RATIO
	sprite.position.y = (Sprites.FEET.y - Sprites.TILE.y * .5) * sprite.pixel_size


func tip_at(feet: Vector3, camera: Camera3D, rest_pixel: float, progress: float, screen_aligned := false) -> Vector3:
	var tip: Vector2 = TIPS[_pose(progress)] - Sprites.FEET
	if screen_aligned:
		var basis := camera.global_basis.orthonormalized()
		return feet + (basis.x * tip.x - basis.y * tip.y) * rest_pixel * PIXEL_RATIO
	var to_camera := camera.global_position - feet
	to_camera.y = 0.0
	var right := Vector3.UP.cross(to_camera.normalized())
	return feet + (right * tip.x - Vector3.UP * tip.y) * rest_pixel * PIXEL_RATIO


static func _pose(progress: float) -> int:
	if progress < .05 or progress >= .94:
		return Sprites.Pose.IDLE
	if progress < RELEASE - .025:
		return Sprites.Pose.WINDUP
	if progress < .59:
		return Sprites.Pose.SWING
	return Sprites.Pose.RECOVERY
