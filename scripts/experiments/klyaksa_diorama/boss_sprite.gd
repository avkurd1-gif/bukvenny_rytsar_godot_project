extends Control

const Art := preload("res://scripts/battle_lab/lab_boss_art.gd")
const InkMaterial := preload("res://scripts/experiments/klyaksa_diorama/ink_material.gd")
const FEET := Vector2(128.0, 172.0)
const HEIGHT := 159.0
const IDLE_TILE := Vector2(128.0, 128.0)
const IDLE_BASE_Y := 109.0
const IDLE_ANCHOR := Vector2(64.0, 111.0)
const IDLE_HEIGHT := 95.0
const IDLE_BASE_GAP := (IDLE_ANCHOR.y - IDLE_BASE_Y) * HEIGHT * .91 / IDLE_HEIGHT
const IDLE_COLUMNS := 8
const IDLE_FRAME_COUNT := 64
const IDLE_FPS := 28.0
const ATTACK_TILE := Vector2(156.0, 114.0)
const ATTACK_CENTER_X := 78.0
## Bottom of the central body in each frame, excluding the side splashes.
const ATTACK_BASE_Y := [108, 108, 108, 108, 108, 109, 108, 108, 110, 110, 110, 110, 112, 112, 112, 112]
const ATTACK_COLUMNS := 4
const ATTACK_FRAME_COUNT := 16
const ATTACK_IMPACT_FRAME := 6
const ATTACK_HEIGHT := 100.0

var flare := 0.0
var defeat := 0.0
var clock := 0.0
var attack_age := INF
var idle_pulse := true
var animated_idle := false
var animated_attack := false
var attack_lead := Art.WINDUP_TIME
var attack_duration := Art.RECOVERY_TIME
var _idle_time := 0.0


func advance_idle(delta: float) -> void:
	if _plays_idle():
		_idle_time = fposmod(_idle_time + delta, IDLE_FRAME_COUNT / IDLE_FPS)
	else:
		_idle_time = 0.0


func _plays_idle() -> bool:
	return animated_idle and defeat <= 0.0 and flare <= 0.0 and (
		attack_age < -attack_lead or attack_age >= attack_duration)


func _idle_frame() -> int:
	return mini(floori(_idle_time * IDLE_FPS), IDLE_FRAME_COUNT - 1)


func _attack_frame() -> int:
	if not animated_attack or defeat > 0.0 or flare > 0.0:
		return -1
	if attack_age < -attack_lead or attack_age >= attack_duration:
		return -1
	if attack_age < 0.0:
		var phase := inverse_lerp(-attack_lead, 0.0, attack_age)
		return mini(floori(phase * ATTACK_IMPACT_FRAME), ATTACK_IMPACT_FRAME - 1)
	var recovery := attack_age / attack_duration
	return mini(ATTACK_IMPACT_FRAME + floori(recovery * (ATTACK_FRAME_COUNT - ATTACK_IMPACT_FRAME)),
		ATTACK_FRAME_COUNT - 1)


func _draw() -> void:
	var attack := _attack_frame()
	if attack >= 0:
		var base_gap := IDLE_BASE_GAP * ATTACK_HEIGHT / (HEIGHT * .91)
		var anchor := Vector2(ATTACK_CENTER_X, ATTACK_BASE_Y[attack] + base_gap)
		_draw_frame(InkMaterial.ATTACK_ATLAS, attack, ATTACK_COLUMNS, ATTACK_TILE, anchor, ATTACK_HEIGHT)
	elif _plays_idle():
		_draw_frame(InkMaterial.IDLE_ATLAS, _idle_frame(), IDLE_COLUMNS, IDLE_TILE, IDLE_ANCHOR, IDLE_HEIGHT)
	else:
		var feet := FEET
		# The legacy reaction pose already anchors its base to the supplied feet.
		if animated_idle and flare > 0.0 and defeat <= 0.0:
			feet.y -= IDLE_BASE_GAP
		Art.draw_actor(self, feet, HEIGHT, flare, defeat, clock, attack_age, idle_pulse)


func _draw_frame(atlas: Texture2D, frame: int, columns: int, tile: Vector2, anchor: Vector2, height: float) -> void:
	@warning_ignore("integer_division")
	var cell := Vector2(frame % columns, frame / columns)
	var sprite_scale := HEIGHT * .91 / height
	var destination := Rect2((FEET - anchor * sprite_scale).round(), (tile * sprite_scale).round())
	draw_texture_rect_region(atlas, destination, Rect2(cell * tile, tile))
