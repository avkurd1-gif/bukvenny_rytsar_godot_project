extends "res://scripts/battle_lab/inkling_arena.gd"

const Art := preload("res://scripts/battle_lab/slovozhor_art.gd")
const LetterRound := preload("res://scripts/battle_lab/slovozhor_letters.gd")
const BACKDROP := preload("res://assets/battle_lab/backdrops/ruins-topdown.webp")
const TOKEN_INK := Color("#12131e")
const TOKEN_EDGE := Color("#a29286")
const TOKEN_GLYPH := Color("#fbefda")
const TOKEN := [
	Vector2(-13, -16), Vector2(11, -16), Vector2(17, -10), Vector2(17, 9),
	Vector2(11, 15), Vector2(-12, 15), Vector2(-17, 9), Vector2(-17, -10),
]

var letter_round: LetterRound
var gesture := Art.Gesture.IDLE
var gesture_progress := 0.0
var scatter_progress := -1.0
var _actor := Art.new()
var _extraction_sources := PackedVector2Array()
var _visible_glyphs: Array[String] = []
var _feedback: Array[Dictionary] = []


func clear_word_fx() -> void:
	gesture = Art.Gesture.IDLE
	gesture_progress = 0.0
	scatter_progress = -1.0
	_extraction_sources.clear()
	_visible_glyphs.clear()
	_feedback.clear()


func begin_extraction(points: PackedVector2Array, glyphs: Array[String], full: bool) -> void:
	_extraction_sources = points
	_visible_glyphs = glyphs
	gesture = Art.Gesture.EXTRACT_ALL if full else Art.Gesture.EXTRACT_MISSING
	gesture_progress = 0.0


func begin_pattern(config: Dictionary, phase: Dictionary, first_attack: bool) -> void:
	var standing := knight.position
	var immune := knight.invulnerability
	start(config, phase["attack"], {"speed": 1.0}, float(phase["duration"]), false, [], first_attack)
	knight.position = standing
	knight.invulnerability = immune


func pickup_feedback(item: Dictionary, slot_point: Vector2) -> void:
	_feedback.append({"from": item["position"], "to": slot_point - _origin,
		"letter": item["letter"], "good": int(item["slot"]) >= 0, "time": 0.0})


func _process(delta: float) -> void:
	super._process(delta)
	for index: int in range(_feedback.size() - 1, -1, -1):
		var trail := _feedback[index]
		trail["time"] += delta
		if float(trail["time"]) > .32:
			_feedback.remove_at(index)


func _backdrop() -> Texture2D:
	return BACKDROP


func _enemy_feet() -> Vector2:
	return Vector2(size.x * .50 - _origin.x, -1.0)


func _enemy_spell_target() -> Vector2:
	return _enemy_feet() - Vector2(0, 67)


func _projectile_bounds(radius: float) -> Rect2:
	return super._projectile_bounds(radius).grow_side(SIDE_TOP, 35.0)


func _draw_enemy(cue: Dictionary) -> void:
	var windup := 0.0
	if not cue.is_empty():
		windup = 1.0 - clampf((float(cue["at"]) - elapsed) / _warning_time(cue), 0.0, 1.0)
	if gesture in [Art.Gesture.EXTRACT_MISSING, Art.Gesture.EXTRACT_ALL]:
		_draw_extraction()
	_actor.draw_actor(self, _enemy_feet(), _clock, gesture, gesture_progress, windup, release, flare)
	if release > .58:
		Art.embers(self, _enemy_feet() + Vector2(0, 8), Vector2.DOWN, _clock, release, 19.0)
	_draw_pickup_feedback()


func _draw_extraction() -> void:
	var time := gesture_progress
	var palm := _enemy_feet() - Vector2(0, 53.0)
	for index: int in _extraction_sources.size():
		var source := _extraction_sources[index] - _origin
		var life := smoothstep(.08 + index * .014, .77, time)
		var opacity := smoothstep(0.0, .30, time) * (1.0 - smoothstep(.82, 1.0, time))
		var hand := palm + Vector2(23.0 if index % 2 == 0 else -23.0, index % 3 * 3)
		Art.tether(self, source, hand, _clock + index * .31, opacity * .85)
		var end := source.lerp(hand, life) + Vector2(sin(life * PI) * (index % 2 * 2 - 1) * 8.0, 0)
		var symbol := _visible_glyphs[index]
		if symbol.is_empty():
			Art.embers(self, end, Vector2.DOWN, _clock, opacity, 6.0)
		else:
			_draw_glyph(symbol, end, Color("#f0a392", opacity), 21)


func _draw_floor_hazards() -> void:
	if letter_round == null or scatter_progress < 0:
		return
	var origin := _enemy_feet() - Vector2(0, 53.0)
	for index: int in letter_round.pickups.size():
		var item := letter_round.pickups[index]
		var destination: Vector2 = item["position"]
		var fraction := smoothstep(index % 4 * .04, 1.0, scatter_progress)
		var ground := _enemy_feet().lerp(destination, fraction)
		var lift := sin(fraction * PI) * (21.0 + index % 3 * 7.0)
		var point := origin.lerp(destination, fraction) - Vector2(0, lift)
		AttackShadows.shadow(self, ground + Vector2(3, 5), 14.0, .70)
		_draw_token(item["letter"], point, lerpf(.54, 1.0, fraction))


func _draw_token(letter: String, point: Vector2, factor: float) -> void:
	var shape := PackedVector2Array()
	var bevel := PackedVector2Array()
	for vertex: Vector2 in TOKEN:
		shape.append((point + vertex * factor).round())
		bevel.append((point + vertex * factor * .86).round())
	draw_colored_polygon(shape, TOKEN_EDGE)
	draw_colored_polygon(bevel, TOKEN_INK)
	_draw_glyph(letter, point, TOKEN_GLYPH, roundi(23.0 * factor))


func _draw_glyph(letter: String, point: Vector2, tint: Color, font_size: int) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var baseline := point + Vector2(-width * .5, font_size * .32)
	draw_string(font, baseline, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)


func _draw_pickup_feedback() -> void:
	for effect: Dictionary in _feedback:
		var t := clampf(float(effect["time"]) / .30, 0.0, 1.0)
		var origin: Vector2 = effect["from"]
		if effect["good"]:
			var destination: Vector2 = effect["to"]
			var flying := origin.lerp(destination, smoothstep(0.0, 1.0, t))
			Art.embers(self, flying, Vector2.UP, _clock, (1.0 - t) * .68, 8.0)
			_draw_glyph(effect["letter"], flying, Color(GOLD, 1.0 - t * .84), 22)
		else:
			Art.embers(self, origin, Vector2.UP, _clock, 1.0 - t, 11.0 + t * 9.0)
			_draw_glyph(effect["letter"], origin + Vector2(0, -t * 18), Color(Art.EMBER, 1.0 - t), 22)


func _draw_ink(bullet: Dictionary) -> void:
	var velocity: Vector2 = bullet["velocity"]
	Art.bolt(self, bullet["position"], velocity.normalized(), float(bullet["radius"]), _clock)


func _draw_attack_cue(cue: Dictionary) -> void:
	var origin := Patterns.sources(cue, bounds, _radius(cue))[0]
	var pulse := clampf(1.0 - (float(cue["at"]) - elapsed) / _warning_time(cue), 0.0, 1.0)
	var preview := has_preview(cue)
	if cue["kind"] == "aim":
		_draw_cinders(origin, origin.direction_to(cue["target"]), pulse, preview)
	else:
		var rays := int(cue["rays"])
		var skipped := _skipped_rays(cue)
		for ray: int in rays:
			if not skipped.has(ray):
				var axis := Vector2.from_angle(TAU * ray / rays + float(cue["angle"]))
				_draw_cinders(origin, axis, pulse, preview)


func _draw_cinders(origin: Vector2, axis: Vector2, pulse: float, preview: bool) -> void:
	if axis.is_zero_approx():
		return
	var length := origin.distance_to(_ray_end(origin, axis))
	var reach := length if preview else minf(length, 62.0)
	var interval := 47.0 if preview else 23.0
	for index: int in range(ceili(reach / interval)):
		var phase := fposmod(_clock * 2.2 + index * .31, 1.0)
		var distance := interval * (index + .2 + phase * .47)
		if distance < reach:
			var point := origin + axis * distance
			var tint := Color(Art.EMBER, sin(phase * PI) * (.42 + pulse * .47))
			draw_line(point - axis * (3.0 + phase * 7.0), point, tint, 1.6)
			draw_rect(Rect2((point + axis.orthogonal() * 2.0).round(), Vector2(1.4, 1.4)), tint)
