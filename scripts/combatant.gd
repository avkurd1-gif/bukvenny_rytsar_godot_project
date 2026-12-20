extends Node2D

@onready var sprite: AnimatedSprite2D = $Sprite

func play_idle() -> void:
	if sprite.sprite_frames and sprite.sprite_frames.has_animation("idle"):
		sprite.play("idle")

func play_attack() -> void:
	if sprite.sprite_frames and sprite.sprite_frames.has_animation("attack"):
		sprite.play("attack")

func play_hit() -> void:
	if sprite.sprite_frames and sprite.sprite_frames.has_animation("hit"):
		sprite.play("hit")

func play_defeat() -> void:
	if sprite.sprite_frames and sprite.sprite_frames.has_animation("defeat"):
		sprite.play("defeat")

func play_victory() -> void:
	if sprite.sprite_frames and sprite.sprite_frames.has_animation("victory"):
		sprite.play("victory")
