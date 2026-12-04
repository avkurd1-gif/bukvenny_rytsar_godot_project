extends "res://scripts/battle_lab/inkling_arena.gd"

const LAKE_BACKDROP := preload("res://assets/battle_lab/backdrops/black-lake-topdown.webp")
const Lake := preload("res://scripts/battle_lab/lab_lake_attacks.gd")
const Flood := preload("res://scripts/battle_lab/lab_flood_map.gd")
const Water := preload("res://scripts/battle_lab/lab_water_fx.gd")
const Boss := preload("res://scripts/battle_lab/lab_boss.gd")
const Art := preload("res://scripts/battle_lab/lab_boss_art.gd")
const BOSS_HEIGHT := 151.0

var boss: Boss
var transition := -1.0
var _actor := Art.new()
var _warning_at := -1.0
var _release_at := -1.0


func _ready() -> void:
	volley_warned.connect(func(at: float) -> void: _warning_at = maxf(_warning_at, at))
	volley_fired.connect(func(at: float) -> void: _release_at = at)


func stop() -> void:
	super.stop()
	_warning_at = -1.0
	_release_at = -1.0


func _backdrop() -> Texture2D:
	return LAKE_BACKDROP


func _enemy_feet() -> Vector2:
	return Vector2(bounds.get_center().x, 118)


func _enemy_spell_target() -> Vector2:
	if boss.stage == 2:
		var anchor: Vector2 = Art.CORE_ANCHORS[0]
		return _enemy_feet() + (anchor - Art.Sprites.FEET) * (BOSS_HEIGHT * .91 / Art.IDLE_HEIGHT)
	return _enemy_feet() - Vector2(10, BOSS_HEIGHT * .43)


func _draw_enemy(_cue: Dictionary) -> void:
	if boss == null:
		return
	_actor.stage = boss.stage
	_actor.tentacles = boss.tentacles
	var animation := ""
	var progress := 0.0
	var pose: StringName = &"idle"
	var motion := Vector2.ZERO
	if defeat_progress > 0.0:
		animation = "victory"
		progress = defeat_progress
	elif transition >= 0.0:
		animation = "phase_in"
		pose = &"recovery"
		progress = transition
	elif flare > 0.0:
		pose = &"hit"
		progress = 1.0 - flare
	elif active:
		var age := elapsed - _release_at
		if _release_at >= 0.0 and age < .20:
			pose = &"swing"
			motion.y = sin(clampf(age / .20, 0.0, 1.0) * PI)
		elif elapsed < _warning_at:
			pose = &"windup"
			motion.x = 1.0 - smoothstep(0.0, .66, _warning_at - elapsed)
		elif _release_at >= 0.0 and age < .44:
			pose = &"recovery"
	_actor.draw_actor(self, _enemy_feet(), BOSS_HEIGHT, pose, animation, progress, _clock, motion)


func _draw_floor_hazards() -> void:
	if active:
		var banks: Array[Rect2] = []
		for area: Dictionary in hazards.areas:
			if area["kind"] == "flood" or area.get("grow_from", "") in ["left", "right"]:
				banks.append_array(Hazards.rectangles(area, bounds, elapsed, false))
			else:
				Lake.hazard(self, area, bounds, elapsed, _clock)
		Flood.draw_banks(self, bounds, banks, _clock)
		for pool: Dictionary in puddles:
			Lake.blot(self, pool["position"], float(settings["puddle_radius"]), _clock,
				minf(1.0, float(pool["time"]) * 5.0))
	elif boss != null and boss.stage == 1:
		var tiles: Array[Array] = []
		for id: int in boss.flooded:
			tiles.append(boss.tile_rect(id))
		var show_cleanse := boss.last_clean >= 0 and spell_progress >= SHOT_HIT
		var cleaned := boss.tile_rect(boss.last_clean) if show_cleanse else []
		Flood.draw(self, bounds, tiles, cleaned, inverse_lerp(SHOT_HIT, 1.0, spell_progress), _clock)


func _draw_attack_cue(cue: Dictionary) -> void:
	var preview := has_preview(cue)
	var seconds := _warning_time(cue)
	if Hazards.accepts(cue["kind"]):
		Lake.warning(self, cue, bounds, elapsed, seconds, preview)
		return
	var radius := _radius(cue)
	var pulse := clampf(1.0 - (float(cue["at"]) - elapsed) / seconds, 0.0, 1.0)
	for source: Vector2 in Patterns.sources(cue, bounds, radius):
		var entry := source.clamp(bounds.position + Vector2.ONE * 3, bounds.end - Vector2.ONE * 3)
		Water.bubbles(self, entry, radius * (2.1 if preview else 1.24), elapsed,
			(.43 + pulse * .32) * (1.0 if preview else .68))
