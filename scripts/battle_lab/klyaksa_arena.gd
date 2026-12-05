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
	cue["locked_target"] = knight.position
	if cue["swing"] != "lane":
		super._lock_cue(cue)
		return
	var position := (knight.position - bounds.position) / bounds.size
	var vertical: bool = cue["axis"] == "v"
	var axis := 0 if vertical else 1
	var half_width := float(cue["width"]) * .5 / bounds.size[axis]
	var start := maxf(0.0, position[axis] - half_width)
	var end := minf(1.0, position[axis] + half_width)
	cue["box"] = [start, 0.0, end - start, 1.0] if vertical else [0.0, start, 1.0, end - start]


func _draw_enemy(cue: Dictionary) -> void:
	if boss == null:
		return
	var feet := _enemy_feet()
	_actor.stage = boss.stage
	var age := INF
	var aim := Vector2.DOWN
	if transition < 0.0 and defeat_progress <= 0.0:
		var attack := hazards.areas.back() as Dictionary if not hazards.areas.is_empty() else cue
		if not attack.is_empty():
			age = elapsed - float(attack.get("start", attack["at"]))
			var target: Vector2 = attack["locked_target"]
			var forward := target - (feet - Vector2(0.0, 34.0))
			if forward.length_squared() > 1.0:
				aim = forward.normalized()
	_actor.draw_actor(self, feet, BOSS_HEIGHT, transition, flare, defeat_progress, _clock, age, aim)


func _draw_floor_hazards() -> void:
	for area: Dictionary in hazards.areas:
		Lake.impact(self, area, bounds, elapsed, _clock)


func _draw_attack_cue(cue: Dictionary) -> void:
	Lake.warning(self, cue, bounds, elapsed, _warning_time(cue), _clock, has_preview(cue))
