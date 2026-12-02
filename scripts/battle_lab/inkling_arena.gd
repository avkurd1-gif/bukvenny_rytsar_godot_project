extends "res://scripts/battle_lab/lab_arena.gd"

const COURTYARD := preload("res://assets/battle_lab/inkling_duel/courtyard.webp")
const INKLING := preload("res://assets/battle_lab/inkling_duel/inkling.png")
const KnightArt := preload("res://scripts/battle_lab/inkling_knight_art.gd")
const Lash := preload("res://scripts/battle_lab/inkling_lash.gd")
const ORIGIN := Vector2(91, 147)
const CUE_COLOR := Color("#d5a2f5")
const INK_CORE := Color("#241833")
const FLASH := Color("#fff0b6")
const SHOT_HIT := .73

var spawn_progress := 0.0
var defeat_progress := 0.0
var spell_progress := -1.0
var flare := 0.0
var release := 0.0
var hurt := 0.0
var walk := Vector2.ZERO
var show_tracks := true
var _clock := 0.0
var _move_speed := 0.0
var _art := KnightArt.new()
var _spell_from := Vector2.ZERO
var _spell_to := Vector2.ZERO
var _spell_aim := 0.0
var _lash_axis := Vector2.DOWN


func reset_view(config: Dictionary) -> void:
	stop()
	settings = config["arena"]
	_move_speed = float(config["hero"]["speed"])
	bounds = Rect2(0, 0, float(settings["width"]), float(settings["height"]))
	knight.setup(config["hero"], config["shield"], Patterns.point(settings["spawn"], bounds))
	spawn_progress = 0.0
	defeat_progress = 0.0
	spell_progress = -1.0
	release = 0.0
	flare = 0.0
	hurt = 0.0
	walk = Vector2.ZERO
	show_tracks = true
	_art.reset()


func prepare_spell() -> void:
	_spell_to = _enemy_feet() + Vector2(0, -39)
	var heading := knight.position.direction_to(_spell_to)
	_spell_aim = clampf(Vector2.UP.angle_to(heading) * .67, -.94, .94)
	_spell_from = _art.tip_at(ORIGIN + knight.position, KnightArt.RELEASE, _spell_aim) - ORIGIN
	spell_progress = 0.0
	walk = Vector2.ZERO


func step_wave(delta: float, movement: Vector2) -> void:
	var before := knight.position
	advance(delta, movement, false)
	walk = ((knight.position - before) / maxf(delta * _move_speed, .001)).limit_length() if active else Vector2.ZERO


func _launch(cue: Dictionary) -> void:
	_lash_axis = _attack_axis(cue)
	release = 1.0
	super._launch(cue)


func _process(delta: float) -> void:
	_clock += delta
	_art.tick(delta, walk)
	hurt = move_toward(hurt, 0.0, delta * 4.0)
	release = move_toward(release, 0.0, delta * 2.85)
	flare = move_toward(flare, 0.0, delta * 2.5)
	var zoom := 0.0
	if spell_progress >= 0.0:
		zoom = sin(clampf(spell_progress, 0.0, 1.0) * PI) * .055
	pivot_offset = ORIGIN + (knight.position + _enemy_feet()) * .5 - Vector2(0, 28)
	scale = Vector2.ONE * (1.0 + zoom)
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(COURTYARD, Rect2(Vector2.ZERO, size), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#050a1440"))
	_draw_air()
	if settings.is_empty():
		return
	draw_set_transform(ORIGIN)
	_draw_edges()
	for cue: Dictionary in cues:
		if cue.get("announced", false):
			if show_tracks:
				_draw_attack_cue(cue)
			elif cue["kind"] == "v":
				_draw_lane_splashes(cue)
	_draw_enemy(_next_attack())
	for bullet: Dictionary in bullets:
		_draw_ink(bullet)
	_draw_knight()
	if spell_progress >= 0.0:
		_draw_spell()


func _draw_air() -> void:
	for index: int in range(13):
		var height := 4 + index % 4 * 3
		var point := Vector2(fposmod(_clock * (8.0 + index % 4) + index * 149.0, size.x + 140.0) - 55.0,
			89.0 + fmod(index * 47.0, 425.0))
		draw_rect(Rect2(point, Vector2(25 + index % 5 * 9, height)), Color("#b0c6d008"))
		draw_rect(Rect2(point + Vector2(-14, height * .35), Vector2(31 + index % 4 * 11, height * .5)), Color("#bbd2d409"))


func _draw_edges() -> void:
	var pigment := Color("#b9d1c48c")
	var length := 16.0
	for corner: Vector2 in [bounds.position, Vector2(bounds.end.x, 0), Vector2(0, bounds.end.y), bounds.end]:
		var inward := corner.direction_to(bounds.get_center()).sign()
		draw_line(corner, corner + Vector2(length * inward.x, 0), pigment, 2)
		draw_line(corner, corner + Vector2(0, length * inward.y), pigment, 2)


func _enemy_feet() -> Vector2:
	return Vector2(bounds.get_center().x, 13.0)


func _draw_enemy(cue: Dictionary) -> void:
	var foot := _enemy_feet()
	var height := 109.0
	var fraction := smoothstep(0.0, .85, spawn_progress)
	var sink := smoothstep(.2, 1.0, defeat_progress)
	var breath := sin(_clock * 4.1)
	var windup := 0.0
	if not cue.is_empty():
		windup = smoothstep(0.0, 1.0, 1.0 - (float(cue["at"]) - elapsed) / _warning_time(cue))
	height *= (1.0 + breath * .028 + windup * .17 - release * .11) * maxf(.12, 1.0 - sink * .87)
	var width_scale := 1.0 - windup * .06 + release * .20 + sink * .35
	var pigment := Color.WHITE.lerp(Color("#ffd8a1"), flare * .70)
	pigment.a = fraction * (1.0 - sink)
	foot += Vector2(sin(_clock * 25.0) * flare * 4.0, (1.0 - fraction) * 11 - flare * 11)
	_shadow(_enemy_feet() + Vector2(0, 5), Vector2(61 + sink * 18, 13), Color("#170f2bc4"))
	_sprite(INKLING, foot, height, width_scale, sin(_clock * 11.0) * flare * .07, pigment)
	if windup > .02 or release > 0.0:
		var axis := _lash_axis if release > 0.0 else _attack_axis(cue)
		var tip := Lash.draw(self, foot + Vector2(5, -53.0), axis, windup, release)
		if release > .13:
			_draw_sparks(tip, 1.0 - release, 15, Color("#cf9cf8"), Color("#653b86"))
			draw_arc(tip, 11.0 + (1.0 - release) * 29.0, 0.0, TAU, 22,
				Color("#bc78da", release * .52), 2.0, true)


func _draw_knight() -> void:
	var foot := knight.position
	var pigment := Color.WHITE.lerp(Color("#ffd8cb"), hurt * .8)
	if knight.invulnerability > 0.0 and floori(knight.invulnerability * 16.0) % 2 == 0:
		pigment.a = .5
	_shadow(foot + Vector2(0, 2), Vector2(29, 9), Color("#070d19ce"))
	_art.render(self, ORIGIN + foot, pigment, spell_progress, _spell_aim)
	draw_set_transform(ORIGIN)


func _sprite(texture: Texture2D, foot: Vector2, height: float, width_scale: float, angle: float, tint: Color) -> void:
	var width := height * texture.get_width() / float(texture.get_height()) * width_scale
	draw_set_transform(ORIGIN + foot.round(), angle)
	draw_texture_rect(texture, Rect2(-width * .50, -height, width, height), false, tint)
	draw_set_transform(ORIGIN)


func _shadow(point: Vector2, radius: Vector2, tint: Color) -> void:
	var vertices := PackedVector2Array()
	for step: int in range(24):
		vertices.append(point + Vector2.from_angle(TAU * step / 24.0) * radius)
	draw_colored_polygon(vertices, tint)


func _next_attack() -> Dictionary:
	for cue: Dictionary in cues:
		if cue.get("announced", false):
			return cue
	return {}


func _attack_axis(cue: Dictionary) -> Vector2:
	if cue.get("kind") == "aim":
		var source := Patterns.point(cue["origin"], bounds)
		var target: Vector2 = cue["target"]
		var direction := source.direction_to(target)
		if not direction.is_zero_approx():
			return direction
	return Vector2.DOWN


func _draw_lane_splashes(cue: Dictionary) -> void:
	var ready := clampf(1.0 - (float(cue["at"]) - elapsed) / _warning_time(cue), 0.0, 1.0)
	for origin: Vector2 in Patterns.sources(cue, bounds, _radius(cue)):
		var entry := Vector2(origin.x, 6)
		var pigment := Color(CUE_COLOR, .24 + ready * .57)
		draw_arc(entry, 6.0 + ready * 9.0, .28, PI - .28, 12, pigment, 2.0, true)
		draw_rect(Rect2(entry - Vector2(1.5, 5 + ready * 6), Vector2(3, 5)), pigment)


func _draw_attack_cue(cue: Dictionary) -> void:
	var radius := _radius(cue)
	var origins := Patterns.sources(cue, bounds, radius)
	var tint := Color(CUE_COLOR, .18 + .09 * sin(_clock * 18))
	match String(cue["kind"]):
		"aim":
			var origin := origins[0]
			var target: Vector2 = cue["target"]
			var axis := origin.direction_to(target)
			if not axis.is_zero_approx():
				_draw_track(origin, _ray_end(origin, axis), radius, tint)
			draw_arc(target, radius + 9.0, 0.0, TAU, 22, CUE_COLOR, 2, true)
		"v":
			for origin: Vector2 in origins:
				var entry := Vector2(origin.x, 0)
				_draw_track(entry, Vector2(origin.x, bounds.end.y), radius, tint)
				_shadow(entry + Vector2(0, 6), Vector2(radius, 5), Color("#c990dc6e"))
		"ring":
			var rays := int(cue["rays"])
			for index: int in rays:
				if cue["skip"].has(index):
					continue
				var axis := Vector2.from_angle(TAU * index / rays + float(cue["angle"]))
				_draw_track(origins[0], _ray_end(origins[0], axis), radius, Color(CUE_COLOR, .13))


func _ray_end(point: Vector2, axis: Vector2) -> Vector2:
	var horizontal := INF
	var vertical := INF
	if absf(axis.x) > .001:
		horizontal = ((bounds.end.x if axis.x > 0.0 else 0.0) - point.x) / axis.x
	if absf(axis.y) > .001:
		vertical = ((bounds.end.y if axis.y > 0.0 else 0.0) - point.y) / axis.y
	return point + axis * minf(horizontal, vertical)


func _draw_track(start: Vector2, end: Vector2, radius: float, tint: Color) -> void:
	var side := start.direction_to(end).orthogonal() * radius
	draw_colored_polygon(PackedVector2Array([start + side, end + side, end - side, start - side]), tint)
	draw_line(start + side, end + side, Color(CUE_COLOR, .46), 1.2, true)
	draw_line(start - side, end - side, Color(CUE_COLOR, .46), 1.2, true)
	draw_dashed_line(start, end, Color(CUE_COLOR, .53), 1.1, 7.0)


func _draw_ink(bullet: Dictionary) -> void:
	var point: Vector2 = bullet["position"]
	var speed: Vector2 = bullet["velocity"]
	var axis := speed.normalized()
	var radius := float(bullet["radius"])
	var tail := point - axis * (radius * 1.4 + 8.0)
	_shadow(point + Vector2(0, 7), Vector2(radius, radius * .55), Color("#0a0a15a6"))
	draw_line(tail, point, Color("#74458e75"), radius * 1.2, true)
	draw_circle(point, radius + 3.0, Color("#a165d34d"), true, -1.0, true)
	draw_circle(point, radius, INK_CORE, true, -1.0, true)
	draw_arc(point, radius - 1.0, -.4, 3.2, 21, Color("#bf8bf0"), 2, true)
	draw_rect(Rect2(point + Vector2(-radius * .27, -radius * .49), Vector2(4, 3)), Color("#edc3f6"))


func _draw_spell() -> void:
	if spell_progress < KnightArt.RELEASE:
		var charge := spell_progress / KnightArt.RELEASE
		var tip := _art.tip_at(ORIGIN + knight.position, spell_progress, _spell_aim) - ORIGIN
		_draw_sparks(tip, 1.0 - charge, 14, GOLD, FLASH)
		draw_circle(tip, 8.0 + charge * 10, Color(FLASH, charge * .20), true, -1.0, true)
	elif spell_progress < SHOT_HIT:
		var travel := inverse_lerp(KnightArt.RELEASE, SHOT_HIT, spell_progress)
		var point := _spell_from.lerp(_spell_to, ease(travel, .75))
		var axis := _spell_from.direction_to(_spell_to)
		var normal := axis.orthogonal()
		var tail := point - axis * (38.0 + travel * 30)
		draw_line(tail, point, Color("#e0a65365"), 17.0, true)
		draw_line(tail, point, Color("#efb66ea9"), 7.0, true)
		draw_line(tail.lerp(point, .36), point, FLASH, 2.5, true)
		var rotation := axis.angle()
		draw_arc(point, 19.0, rotation - 1.30, rotation + 1.30, 30, GOLD, 7.0, true)
		draw_arc(point, 19.0, rotation - 1.21, rotation + 1.21, 28, FLASH, 2.0, true)
		_draw_sparks(point - axis * 8.0 + normal * 3.0, travel, 14, FLASH, GOLD)
	else:
		var impact := inverse_lerp(SHOT_HIT, 1.0, minf(spell_progress, 1.0))
		draw_circle(_spell_to, 52.0 * (1.0 - impact) + 10, Color(GOLD, .19 * (1.0 - impact)), true, -1.0, true)
		draw_arc(_spell_to, 12.0 + impact * 58.0, 0.0, TAU, 36, Color(FLASH, (1.0 - impact) * .73), 3.0, true)
		_draw_sparks(_spell_to, impact, 27, FLASH, Color("#b879e2"))


func _draw_sparks(origin: Vector2, progress: float, count: int, warm: Color, cool: Color) -> void:
	for index: int in range(count):
		var radius := float(13 + (index * 17) % 67) * progress
		var point := origin + Vector2.from_angle(index * 2.40) * radius
		var color := warm if index % 3 != 0 else cool
		color.a *= (1.0 - progress) * .92
		draw_rect(Rect2(point.round(), Vector2(2 + index % 4, 2 + index % 2)), color)
