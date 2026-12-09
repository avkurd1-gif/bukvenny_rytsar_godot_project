extends Control

const Art := preload("res://scripts/battle_lab/lab_boss_art.gd")
const InkMaterial := preload("res://scripts/experiments/klyaksa_diorama/ink_material.gd")
const FEET := Vector2(128.0, 172.0)
const HEIGHT := 159.0
const IDLE_TILE := Vector2(128.0, 128.0)
const IDLE_ANCHOR := Vector2(64.0, 111.0)
const IDLE_HEIGHT := 95.0
const IDLE_COLUMNS := 8
const IDLE_FRAME_COUNT := 64
const IDLE_FPS := 28.0

var flare := 0.0
var defeat := 0.0
var clock := 0.0
var attack_age := INF
var idle_pulse := true
var animated_idle := false
var _idle_time := 0.0


func advance_idle(delta: float) -> void:
	if _plays_idle():
		_idle_time = fposmod(_idle_time + delta, IDLE_FRAME_COUNT / IDLE_FPS)
	else:
		_idle_time = 0.0


func _plays_idle() -> bool:
	return animated_idle and defeat <= 0.0 and flare <= 0.0 and (
		attack_age <= -Art.WINDUP_TIME or attack_age >= Art.RECOVERY_TIME)


func _idle_frame() -> int:
	return mini(floori(_idle_time * IDLE_FPS), IDLE_FRAME_COUNT - 1)


func _draw() -> void:
	if _plays_idle():
		var frame := _idle_frame()
		@warning_ignore("integer_division")
		var tile := Vector2(frame % IDLE_COLUMNS, frame / IDLE_COLUMNS)
		var sprite_scale := HEIGHT * .91 / IDLE_HEIGHT
		var destination := Rect2((FEET - IDLE_ANCHOR * sprite_scale).round(), (IDLE_TILE * sprite_scale).round())
		draw_texture_rect_region(InkMaterial.IDLE_ATLAS, destination, Rect2(tile * IDLE_TILE, IDLE_TILE))
	else:
		Art.draw_actor(self, FEET, HEIGHT, flare, defeat, clock, attack_age, idle_pulse)
