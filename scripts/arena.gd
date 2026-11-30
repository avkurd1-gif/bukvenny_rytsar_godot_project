extends Node2D

signal impact
signal sequence_finished

const Effects := preload("res://scripts/arena_effects.gd")
const KNIGHT_FRAMES := preload("res://assets/fighters/knight/frames.tres")
const CONTACT := 0.660
const RECOVERED := 1.080
const DEFEATED := 1.510

@onready var backdrop: Sprite2D = $Backdrop
@onready var knight: AnimatedSprite2D = $Knight
@onready var enemy: AnimatedSprite2D = $Enemy
@onready var knight_reflection: Sprite2D = $KnightReflection
@onready var enemy_reflection: Sprite2D = $EnemyReflection
@onready var effects: Effects = $Effects

var profile: Dictionary = {}
var active: Dictionary = {}
var scene_time := 0.0
var elapsed := 0.0
var entrance := 0.0
var struck := false
var collapsed := false
var victory := false


func load_encounter(layout: Dictionary) -> void:
	profile = layout
	backdrop.texture = load("res://assets/backgrounds/%s.webp" % profile["background"]) as Texture2D
	knight.sprite_frames = KNIGHT_FRAMES
	enemy.sprite_frames = load("res://assets/fighters/%s/frames.tres" % profile["enemyArt"]) as SpriteFrames
	restart()


func restart() -> void:
	active = {}
	elapsed = 0.0
	entrance = 0.0 if profile.has("entry") or profile.get("water", false) else 1.0
	victory = false
	knight.play(&"idle")
	enemy.play(&"idle")
	_update_pose()


func begin(result: Dictionary) -> void:
	active = result
	elapsed = 0.0
	struck = false
	collapsed = false
	entrance = 1.0
	var attacker := knight if result["correct"] else enemy
	attacker.play(&"attack")


func _process(delta: float) -> void:
	if profile.is_empty():
		return
	scene_time += delta
	entrance = minf(1.0, entrance + delta / .87)
	if not active.is_empty():
		elapsed += delta
		var defender := enemy if active["correct"] else knight
		if not struck and elapsed >= CONTACT:
			struck = true
			defender.play(&"hit")
			impact.emit()
		if active["lethal"] and not collapsed and elapsed >= CONTACT + .315:
			collapsed = true
			defender.play(&"down")
		if elapsed >= (DEFEATED if active["lethal"] else RECOVERED):
			_finish()
	_update_pose()


func _finish() -> void:
	if not active["lethal"] or active["correct"]:
		knight.play(&"idle")
	if not active["lethal"] or not active["correct"]:
		enemy.play(&"idle")
	victory = active["lethal"] and active["correct"]
	active = {}
	sequence_finished.emit()


func _update_pose() -> void:
	var floor_y := float(profile["floor"])
	var hero_x := float(profile["heroX"])
	var enemy_x := float(profile["enemyX"])
	var hero_y := floor_y
	var enemy_y := floor_y
	var sway := sin(scene_time * 4.1)
	var hero_size := float(profile["heroSize"])
	var hero_scale := Vector2(1.0 - sway * .016, 1.0 + sway * .018) * hero_size
	var enemy_scale := Vector2(1.0 - sway * .012, 1.0 + sway * .011)
	var enemy_opacity := 1.0
	var hero_flash := false
	var enemy_flash := false
	if not active.is_empty():
		var correct: bool = active["correct"]
		var offset := _attack_offset(float(profile["heroRush"] if correct else profile["enemyRush"]))
		if correct:
			hero_x += offset
		else:
			enemy_x -= offset
		if struck and not collapsed:
			var progress := clampf((elapsed - CONTACT) / .315, 0.0, 1.0)
			var jolt := (1.0 - progress) * 15.0
			var flash := elapsed - CONTACT < .12 and floori(elapsed * 33.0) % 2 == 0
			if correct:
				enemy_x += jolt
				enemy_flash = flash
			else:
				hero_x -= jolt
				hero_flash = flash
	elif entrance < 1.0:
		var progress := smoothstep(0.0, 1.0, entrance)
		if profile.get("water", false):
			enemy_y += (1.0 - progress) * 76.0
			enemy_opacity = progress
		elif profile.get("entry") == "ceiling":
			enemy_y -= (1.0 - progress) * 196.0
		else:
			enemy_opacity = progress
	_place(knight, knight_reflection, Vector2(hero_x, hero_y), hero_scale, 1.0, hero_flash, true)
	_place(enemy, enemy_reflection, Vector2(enemy_x, enemy_y), enemy_scale, enemy_opacity, enemy_flash, false)
	effects.profile = profile
	effects.result = active
	effects.elapsed = elapsed
	effects.entrance = smoothstep(0.0, 1.0, entrance)
	effects.victory = victory
	effects.time = scene_time
	effects.queue_redraw()


func _attack_offset(distance: float) -> float:
	if elapsed < .225:
		return -11.0 * smoothstep(0.0, .225, elapsed)
	if elapsed < .760:
		return distance * smoothstep(.225, .405, elapsed)
	return distance * (1.0 - smoothstep(.760, RECOVERED, elapsed))


func _place(fighter: AnimatedSprite2D, reflection: Sprite2D, feet: Vector2, visual_scale: Vector2,
		opacity: float, flash: bool, is_knight: bool) -> void:
	var texture := fighter.sprite_frames.get_frame_texture(fighter.animation, fighter.frame)
	var attacking := fighter.animation == &"attack" and fighter.frame == 1
	var anchor := (.47 if is_knight else .64) if attacking else (.53 if is_knight else .5)
	var size := texture.get_size()
	fighter.offset = Vector2(-size.x * anchor, -size.y)
	fighter.position = feet.round()
	fighter.scale = visual_scale
	fighter.modulate = Color(1.62, 1.62, 1.62, opacity) if flash else Color(1, 1, 1, opacity)
	reflection.texture = texture
	reflection.offset = fighter.offset
	reflection.position = Vector2(fighter.position.x, float(profile["floor"]) + 1.0)
	reflection.scale = Vector2(visual_scale.x, -.25 * visual_scale.y)
	reflection.modulate = Color(0.64, 0.72, 0.91, (.25 if profile.get("water", false) else .13) * opacity)
