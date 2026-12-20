extends "res://scripts/battle_lab/inkling_arena.gd"

signal first_attack_announced(kind: String)
signal ruins_impact(kind: String)

const Art := preload("res://scripts/battle_lab/slovozhor_art.gd")
const VFX := preload("res://scripts/battle_lab/slovozhor_energy.gd")
const Ruins := preload("res://scripts/battle_lab/slovozhor_ruins_attacks.gd")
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
var _rubble_random := RandomNumberGenerator.new()
var _rubble_taken: Array[int] = []
var _extraction_sources := PackedVector2Array()
var _visible_glyphs: Array[String] = []
var _feedback: Array[Dictionary] = []
var _decoy_origin := Vector2.ZERO
var _decoy_letter := ""


func reset_rubble(seed_value: int) -> void:
	_rubble_random.seed = seed_value
	_rubble_taken.clear()


func set_armor(loss: float, impact: bool) -> void:
	_actor.set_armor(loss, impact)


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
	_actor.advance(delta)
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


func step_wave(delta: float, movement: Vector2) -> void:
	super.step_wave(delta, movement)
	for cue: Dictionary in cues:
		if cue["kind"] == Ruins.SLAB and cue.get("announced", false) and _slab_tracking(cue):
			cue["center"] = knight.position


func _slab_tracking(cue: Dictionary) -> bool:
	return elapsed < float(cue["at"]) - float(cue["hold"])


func _lock_cue(cue: Dictionary) -> void:
	var feet := _enemy_feet()
	var target := knight.position
	cue["center"] = target
	cue["mirrored"] = target.x > feet.x
	match String(cue["kind"]):
		Ruins.SLAB:
			var index := _take_rubble()
			var source := Ruins.rubble_origin(feet, index)
			var mirrored := source.x > feet.x
			cue["rubble"] = index
			cue["source"] = source
			cue["mirrored"] = mirrored
			cue["hand"] = Art.ruins_hand(feet, Art.RuinsPose.HAUL, mirrored)
		Ruins.RIFT:
			var hand := Art.ruins_hand(feet, Art.RuinsPose.GROUND_POUND, cue["mirrored"])
			Ruins.prepare_rift(cue, bounds, Vector2(hand.x, bounds.position.y + 7), target)
		Ruins.PALM:
			var hand := Art.ruins_hand(feet, Art.RuinsPose.PALM, cue["mirrored"])
			cue["hand"] = hand
			cue["launch_floor"] = Vector2(hand.x, feet.y)
			cue["angle"] = Vector2.DOWN.angle_to(hand.direction_to(target))
	if has_preview(cue):
		first_attack_announced.emit(cue["kind"])


func _take_rubble() -> int:
	var previous := -1 if _rubble_taken.is_empty() else int(_rubble_taken.back())
	if _rubble_taken.size() == Ruins.RUBBLE_OFFSETS.size():
		_rubble_taken.clear()
	var available: Array[int] = []
	for index: int in Ruins.RUBBLE_OFFSETS.size():
		if not _rubble_taken.has(index) and index != previous:
			available.append(index)
	var chosen := available[_rubble_random.randi_range(0, available.size() - 1)]
	_rubble_taken.append(chosen)
	return chosen


func _launch(cue: Dictionary) -> void:
	release = 1.0
	hazards.add(cue, bounds, elapsed)
	ruins_impact.emit(cue["kind"])


func _hazard_hits(area: Dictionary) -> bool:
	return Ruins.touches(area, elapsed, knight.position, knight.radius)


func _draw_enemy(cue: Dictionary) -> void:
	_paint_enemy_actor(self, _enemy_feet(), cue)
	if gesture in [Art.Gesture.EXTRACT_MISSING, Art.Gesture.EXTRACT_ALL]:
		_draw_extraction()
	if not cue.is_empty() and cue["kind"] == Ruins.PALM:
		Ruins.draw_palm_cast(self, cue, elapsed, _clock)
	_draw_pickup_feedback()


func _paint_enemy_actor(canvas: CanvasItem, feet: Vector2, cue: Dictionary, floor_shadow := true) -> void:
	var windup := 0.0
	var pose := -1
	var mirrored := false
	if not cue.is_empty():
		mirrored = cue["mirrored"]
		windup = 1.0 - clampf((float(cue["at"]) - elapsed) / _warning_time(cue), 0.0, 1.0)
		if windup > .08:
			match String(cue["kind"]):
				Ruins.SLAB: pose = Art.RuinsPose.HAUL
				Ruins.RIFT: pose = Art.RuinsPose.RAISE_FIST
				Ruins.PALM: pose = Art.RuinsPose.PALM
	elif release > Art.RELEASE_END and not hazards.areas.is_empty():
		var previous: Dictionary = hazards.areas.back()
		mirrored = previous["mirrored"]
		match String(previous["kind"]):
			Ruins.RIFT: pose = Art.RuinsPose.GROUND_POUND
			Ruins.PALM: pose = Art.RuinsPose.PALM
	_actor.draw_actor(canvas, feet, _clock, gesture, gesture_progress, windup, release, flare, pose, mirrored, floor_shadow)


func _draw_extraction() -> void:
	var time := gesture_progress
	var palm := _enemy_feet() - Vector2(0, 85.0)
	for index: int in _extraction_sources.size():
		var source := _extraction_sources[index] - _origin
		var life := smoothstep(.08 + index * .014, .77, time)
		var opacity := smoothstep(0.0, .30, time) * (1.0 - smoothstep(.82, 1.0, time))
		var hand := palm + Vector2(39.0 if index % 2 == 0 else -39.0, index % 3 * 3)
		VFX.letter_thread(self, source, hand, _clock + index * .31, opacity * .86)
		var end := source.lerp(hand, life) + Vector2(sin(life * PI) * (index % 2 * 2 - 1) * 8.0, 0)
		var symbol := _visible_glyphs[index]
		if symbol.is_empty():
			Art.sparks(self, end, Vector2.DOWN, _clock, opacity, 6.0)
		else:
			_draw_glyph(symbol, end, Color("#f0a392", opacity), 21)


func _draw_floor_hazards() -> void:
	var feet := _enemy_feet()
	for index: int in Ruins.RUBBLE_OFFSETS.size():
		Ruins.draw_rubble(self, Ruins.rubble_origin(feet, index), index, not _rubble_taken.has(index))
	for area: Dictionary in hazards.areas:
		Ruins.draw_impact(self, area, elapsed)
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


func _draw_token(letter: String, point: Vector2, factor: float, canvas: CanvasItem = null) -> void:
	if canvas == null:
		canvas = self
	var shape := PackedVector2Array()
	var bevel := PackedVector2Array()
	for vertex: Vector2 in TOKEN:
		shape.append((point + vertex * factor).round())
		bevel.append((point + vertex * factor * .86).round())
	canvas.draw_colored_polygon(shape, TOKEN_EDGE)
	canvas.draw_colored_polygon(bevel, TOKEN_INK)
	_draw_glyph(letter, point, TOKEN_GLYPH, roundi(23.0 * factor), canvas)


func _draw_glyph(letter: String, point: Vector2, tint: Color, font_size: int, canvas: CanvasItem = null) -> void:
	if canvas == null:
		canvas = self
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var baseline := point + Vector2(-width * .5, font_size * .32)
	canvas.draw_string(font, baseline, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)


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


func _draw_attack_cue(cue: Dictionary) -> void:
	Ruins.draw_warning(self, cue, elapsed, _clock, has_preview(cue))
