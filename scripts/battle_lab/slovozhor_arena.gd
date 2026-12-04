extends "res://scripts/battle_lab/inkling_arena.gd"

const Art := preload("res://scripts/battle_lab/slovozhor_art.gd")
const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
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
var decoy_progress := 1.0
var _actor := Art.new()
var _cast_axis := Vector2.DOWN
var _extraction_sources := PackedVector2Array()
var _visible_glyphs: Array[String] = []
var _feedback: Array[Dictionary] = []
var _decoy_origin := Vector2.ZERO
var _decoy_letter := ""


func clear_word_fx() -> void:
	gesture = Art.Gesture.IDLE
	gesture_progress = 0.0
	scatter_progress = -1.0
	decoy_progress = 1.0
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
		"letter": item["letter"], "time": 0.0})


func break_decoy(item: Dictionary) -> void:
	_decoy_origin = item["position"]
	_decoy_letter = item["letter"]
	decoy_progress = 0.0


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
	return Art.front_chest(_enemy_feet(), Sprites.Pose.IDLE)


func _projectile_bounds(radius: float) -> Rect2:
	return super._projectile_bounds(radius).grow_side(SIDE_TOP, 35.0)


func _launch(cue: Dictionary) -> void:
	var first := bullets.size()
	super._launch(cue)
	var direction := Vector2.ZERO
	for index: int in range(first, bullets.size()):
		var shot := bullets[index]
		shot["launch"] = shot["position"]
		var velocity: Vector2 = shot["velocity"]
		direction += velocity.normalized()
	_cast_axis = Vector2.DOWN if direction.is_zero_approx() else direction.normalized()


func _cast_chest() -> Vector2:
	return Art.front_chest(_enemy_feet(), Sprites.Pose.SWING)


func _ink_position(bullet: Dictionary, point: Vector2) -> Vector2:
	# Lower the airborne sprite onto its collision path before a hit is possible.
	var start: Vector2 = bullet["launch"]
	var contact_edge := bounds.position.y - float(bullet["radius"]) - 1.0
	var height := 1.0 - smoothstep(start.y, maxf(start.y + 1.0, contact_edge), point.y)
	return point + (_cast_chest() - start) * height


func _draw_enemy(cue: Dictionary) -> void:
	var windup := 0.0
	if not cue.is_empty():
		windup = 1.0 - clampf((float(cue["at"]) - elapsed) / _warning_time(cue), 0.0, 1.0)
	if gesture in [Art.Gesture.EXTRACT_MISSING, Art.Gesture.EXTRACT_ALL]:
		_draw_extraction()
	_actor.draw_actor(self, _enemy_feet(), _clock, gesture, gesture_progress, windup, release, flare)
	if release > Art.RELEASE_END and flare <= Art.HURT_END and gesture == Art.Gesture.IDLE:
		Art.discharge(self, _cast_chest(), _cast_axis, inverse_lerp(1.0, Art.RELEASE_END, release))
	_draw_pickup_feedback()


func _draw_extraction() -> void:
	var time := gesture_progress
	var palm := _enemy_feet() - Vector2(0, 85.0)
	for index: int in _extraction_sources.size():
		var source := _extraction_sources[index] - _origin
		var life := smoothstep(.08 + index * .014, .77, time)
		var opacity := smoothstep(0.0, .30, time) * (1.0 - smoothstep(.82, 1.0, time))
		var hand := palm + Vector2(39.0 if index % 2 == 0 else -39.0, index % 3 * 3)
		Art.tether(self, source, hand, _clock + index * .31, opacity * .85)
		var end := source.lerp(hand, life) + Vector2(sin(life * PI) * (index % 2 * 2 - 1) * 8.0, 0)
		var symbol := _visible_glyphs[index]
		if symbol.is_empty():
			Art.sparks(self, end, Vector2.DOWN, _clock, opacity, 6.0)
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
	if decoy_progress < .62:
		_draw_decoy_shards(decoy_progress / .62)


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
		var destination: Vector2 = effect["to"]
		var flying := origin.lerp(destination, smoothstep(0.0, 1.0, t))
		Art.sparks(self, flying, Vector2.UP, _clock, (1.0 - t) * .68, 8.0)
		_draw_glyph(effect["letter"], flying, Color(GOLD, 1.0 - t * .84), 22)


func _draw_decoy_shards(age: float) -> void:
	var fade := 1.0 - smoothstep(.30, 1.0, age)
	draw_circle(_decoy_origin, 13.0 + age * 11.0, Color(Art.SHADE, fade * .56))
	for index: int in range(8):
		var ray := Vector2.from_angle(index * TAU / 8.0 + .22 * sin(index * 3.3))
		var reach := 9.0 + index % 4 * 5.0
		var floor_point := _decoy_origin + ray * (7.0 + age * reach)
		var lift := sin(age * PI) * (8.0 + index % 3 * 5.0)
		var point := (floor_point - Vector2(0, lift)).round()
		var side := ray.orthogonal()
		var edge := point + ray * (4.0 - age * 2.0)
		var chip := PackedVector2Array([edge, point + side * 2.7, point - ray * 4.0, point - side * 2.2])
		AttackShadows.shadow(self, floor_point + Vector2(1, 2), 3.0, fade * .52)
		draw_colored_polygon(chip, Color(Art.SHADE, fade))
		draw_line(edge, point + side * 2.7, Color(Art.ENERGY, fade), 1.5)
	var burn := 1.0 - smoothstep(.02, .38, age)
	if burn > 0.0:
		var glyph := _decoy_origin - Vector2(0, age * 18.0)
		_draw_glyph(_decoy_letter, glyph, Color(Art.ENERGY, burn), 23)


func _draw_knight() -> void:
	super._draw_knight()
	if decoy_progress >= 1.0:
		return
	var t := decoy_progress
	var wrist := knight.position + Vector2(24, -45) + walk * Vector2(3, 1.5)
	if t > .01 and t < .32:
		var travel := smoothstep(0.0, .25, t)
		var tail := _decoy_origin.lerp(wrist, travel * .71)
		var head := _decoy_origin.lerp(wrist, travel)
		Art.tether(self, tail, head, _clock, (1.0 - smoothstep(.19, .32, t)) * .88)
	var curl := smoothstep(.08, .28, t) * (1.0 - smoothstep(.58, .92, t))
	if curl > 0.01:
		for strand: int in range(2):
			var arc := PackedVector2Array()
			for point: int in range(13):
				var step := point / 12.0
				var angle := step * TAU * .76 + t * TAU * 1.7 + strand * 1.85
				var offset := Vector2(cos(angle) * 11.0, sin(angle) * 3.7)
				arc.append((wrist + offset + Vector2(0, -3.0 + step * 6.0 + strand * 4.0)).round())
			draw_polyline(arc, Color(Art.SHADE, curl * .91), 3.8)
			draw_polyline(arc, Color(Art.ENERGY, curl * .96), 1.6)
	var uncoil := smoothstep(.46, .74, t)
	Art.sparks(self, wrist + Vector2(uncoil * 11, -uncoil * 6), Vector2.UP, _clock,
		maxf(curl * .75, uncoil * (1.0 - t)), 8.0 + uncoil * 9.0)


func _draw_ink(bullet: Dictionary) -> void:
	var point: Vector2 = bullet["position"]
	var velocity: Vector2 = bullet["velocity"]
	var sprite := _ink_position(bullet, point)
	var heading := sprite.direction_to(_ink_position(bullet, point + velocity.normalized() * 2.0))
	Art.bolt(self, sprite, heading, float(bullet["radius"]), _clock)


func _draw_attack_cue(cue: Dictionary) -> void:
	var origin := Patterns.sources(cue, bounds, _radius(cue))[0]
	var pulse := clampf(1.0 - (float(cue["at"]) - elapsed) / _warning_time(cue), 0.0, 1.0)
	var preview := has_preview(cue)
	if cue["kind"] == "aim":
		_draw_warning_sparks(origin, origin.direction_to(cue["target"]), pulse, preview)
	else:
		var rays := int(cue["rays"])
		var skipped := _skipped_rays(cue)
		for ray: int in rays:
			if not skipped.has(ray):
				var axis := Vector2.from_angle(TAU * ray / rays + float(cue["angle"]))
				_draw_warning_sparks(origin, axis, pulse, preview)


func _draw_warning_sparks(origin: Vector2, axis: Vector2, pulse: float, preview: bool) -> void:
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
			var tint := Color(Art.ENERGY, sin(phase * PI) * (.42 + pulse * .47))
			draw_line(point - axis * (3.0 + phase * 7.0), point, tint, 1.6)
			draw_rect(Rect2((point + axis.orthogonal() * 2.0).round(), Vector2(1.4, 1.4)), tint)
