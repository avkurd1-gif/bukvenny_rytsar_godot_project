extends "res://scripts/battle_lab/inkling_arena.gd"

const LAKE_BACKDROP := preload("res://assets/battle_lab/backdrops/black-lake-topdown.webp")
const Lake := preload("res://scripts/battle_lab/lab_lake_attacks.gd")
const Boss := preload("res://scripts/battle_lab/lab_boss.gd")
const Art := preload("res://scripts/battle_lab/lab_boss_art.gd")
const BOSS_HEIGHT := 151.0

var boss: Boss
var transition := -1.0
var _actor := Art.new()


func _backdrop() -> Texture2D:
	return LAKE_BACKDROP


func _enemy_feet() -> Vector2:
	return Vector2(bounds.get_center().x, 118)


func _enemy_spell_target() -> Vector2:
	if boss.stage == 2:
		return _enemy_feet() + Art.core_offset(BOSS_HEIGHT)
	return _enemy_feet() - Vector2(10, BOSS_HEIGHT * .43)


func _lock_cue(cue: Dictionary) -> void:
	if cue["swing"] != "lane":
		super._lock_cue(cue)
		return
	var position := (knight.position - bounds.position) / bounds.size
	var width := float(cue["width"])
	if cue["axis"] == "v":
		width /= bounds.size.x
		cue["box"] = [clampf(position.x - width * .5, 0.0, 1.0 - width), 0.0, width, 1.0]
	else:
		width /= bounds.size.y
		cue["box"] = [0.0, clampf(position.y - width * .5, 0.0, 1.0 - width), 1.0, width]


func _draw_enemy(_cue: Dictionary) -> void:
	if boss == null:
		return
	_actor.stage = boss.stage
	_actor.draw_actor(self, _enemy_feet(), BOSS_HEIGHT, transition, flare, defeat_progress, _clock)


func _draw_floor_hazards() -> void:
	for area: Dictionary in hazards.areas:
		Lake.impact(self, area, bounds, elapsed, _clock)


func _draw_attack_cue(cue: Dictionary) -> void:
	Lake.warning(self, cue, bounds, elapsed, _warning_time(cue), _clock, has_preview(cue))
