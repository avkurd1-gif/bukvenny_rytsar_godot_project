extends "res://scripts/battle_lab/lab_arena.gd"

const COURTYARD := preload("res://assets/battle_lab/inkling_duel/courtyard.webp")
const KnightArt := preload("res://scripts/battle_lab/inkling_knight_art.gd")
const InklingArt := preload("res://scripts/battle_lab/inkling_creature_art.gd")
const ORIGIN := Vector2(91, 147)
const CUE_COLOR := Color("#d5a2f5")
const INK_CORE := Color("#241833")
const DROP_OUTLINE := [
	Vector2(.98, 0), Vector2(.73, .47), Vector2(.32, .76), Vector2(-.16, .79),
	Vector2(-.66, .53), Vector2(-1.65, .04), Vector2(-.74, -.51),
	Vector2(-.25, -.78), Vector2(.28, -.75), Vector2(.74, -.43),
]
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
var _origin := ORIGIN
var _art := KnightArt.new()
var _spell_from := Vector2.ZERO
var _spell_to := Vector2.ZERO
var _spell_aim := 0.0


func reset_view(config: Dictionary) -> void:
	stop()
	settings = config["arena"]
	var location: Array = settings.get("view_origin", [ORIGIN.x, ORIGIN.y])
	_origin = Vector2(float(location[0]), float(location[1]))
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
	_spell_to = _enemy_spell_target()
	var heading := knight.position.direction_to(_spell_to)
	_spell_aim = clampf(Vector2.UP.angle_to(heading) * .67, -.94, .94)
	_spell_from = _art.tip_at(_origin + knight.position, KnightArt.RELEASE, _spell_aim) - _origin
	spell_progress = 0.0
	walk = Vector2.ZERO


func step_wave(delta: float, movement: Vector2) -> void:
	var before := knight.position
	advance(delta, movement, false)
	walk = ((knight.position - before) / maxf(delta * _move_speed, .001)).limit_length() if active else Vector2.ZERO


func _launch(cue: Dictionary) -> void:
	release = 1.0
	if cue["kind"] == "ring":
		cue["skip"] = _skipped_rays(cue)
	super._launch(cue)


func _skipped_rays(cue: Dictionary) -> Array[int]:
	var result: Array[int] = []
	for ray: float in cue.get("skip", []):
		result.append(int(ray))
	return result


func _process(delta: float) -> void:
	_clock += delta
	_art.tick(delta, walk)
	hurt = move_toward(hurt, 0.0, delta * 4.0)
	release = move_toward(release, 0.0, delta * 2.85)
	flare = move_toward(flare, 0.0, delta * 2.5)
	var zoom := 0.0
	if spell_progress >= 0.0:
		zoom = sin(clampf(spell_progress, 0.0, 1.0) * PI) * .055
	pivot_offset = _origin + (knight.position + _enemy_feet()) * .5 - Vector2(0, 28)
	scale = Vector2.ONE * (1.0 + zoom)
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(_backdrop(), Rect2(Vector2.ZERO, size), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#050a1440"))
	_draw_air()
	if settings.is_empty():
		return
	draw_set_transform(_origin)
	_draw_edges()
	_draw_floor_hazards()
	for cue: Dictionary in cues:
		if cue.get("announced", false):
			if _show_attack_cue(cue) or cue["kind"] == "v":
				_draw_attack_cue(cue)
	_draw_projectile_shadows()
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


func _backdrop() -> Texture2D:
	return COURTYARD


func _enemy_spell_target() -> Vector2:
	return _enemy_feet() + Vector2(0, -39)


func _draw_floor_hazards() -> void:
	pass


func _show_attack_cue(_cue: Dictionary) -> bool:
	return show_tracks


func _draw_enemy(cue: Dictionary) -> void:
	var foot := _enemy_feet()
	var fraction := smoothstep(0.0, .85, spawn_progress)
	var sink := smoothstep(.2, 1.0, defeat_progress)
	var windup := 0.0
	if not cue.is_empty():
		windup = smoothstep(0.0, 1.0, 1.0 - (float(cue["at"]) - elapsed) / _warning_time(cue))
		if not show_tracks and cue["kind"] != "v":
			_draw_attack_cue(cue)
	foot += Vector2(sin(_clock * 25.0) * flare * 5.0, 8 + (1.0 - fraction) * 11 - flare * 8)
	_shadow(_enemy_feet() + Vector2(0, 9), Vector2(68 + sink * 18, 13), Color("#170f2bc4"))
	var tip := InklingArt.draw(self, foot, _clock, windup, release, flare, fraction * (1.0 - sink), sink)
	if release >= .48:
		_draw_sparks(tip, 1.0 - release, 15, Color("#cf9cf8"), Color("#653b86"))
		draw_arc(tip, 11.0 + (1.0 - release) * 29.0, 0.0, TAU, 22,
			Color("#bc78da", release * .52), 2.0, true)


func _draw_knight() -> void:
	var foot := knight.position
	var pigment := Color.WHITE.lerp(Color("#ffd8cb"), hurt * .8)
	if knight.invulnerability > 0.0 and floori(knight.invulnerability * 16.0) % 2 == 0:
		pigment.a = .5
	_shadow(foot + Vector2(0, 2), Vector2(29, 9), Color("#070d19ce"))
	_art.render(self, _origin + foot, pigment, spell_progress, _spell_aim)
	draw_set_transform(_origin)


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


func _draw_attack_cue(cue: Dictionary) -> void:
	var strength := clampf(1.0 - (float(cue["at"]) - elapsed) / _warning_time(cue), 0.0, 1.0)
	var origins := Patterns.sources(cue, bounds, _radius(cue))
	match String(cue["kind"]):
		"aim":
			var origin := origins[0]
			var target: Vector2 = cue["target"]
			_draw_ink_specks(origin, origin.direction_to(target), strength)
		"v":
			var axis := Vector2.UP if cue.get("reverse", false) else Vector2.DOWN
			var edge := bounds.end.y - 1.0 if axis.y < 0.0 else bounds.position.y + 1.0
			for origin: Vector2 in origins:
				_draw_ink_specks(Vector2(origin.x, edge), axis, strength)
		"ring":
			var rays := int(cue["rays"])
			var skipped := _skipped_rays(cue)
			for index: int in range(rays):
				if not skipped.has(index):
					var axis := Vector2.from_angle(TAU * index / rays + float(cue["angle"]))
					_draw_ink_specks(origins[0], axis, strength)


func _draw_ink_specks(origin: Vector2, axis: Vector2, strength: float) -> void:
	if axis.is_zero_approx():
		return
	var length := origin.distance_to(_ray_end(origin, axis))
	var preview := minf(96.0, length) if not show_tracks else length
	var spacing := 62.0 if show_tracks else 42.0
	for index: int in range(ceili(preview / spacing)):
		var phase := fposmod(_clock * 2.2 + index * .43, 1.0)
		var distance := spacing * (index + .20 + phase * .42)
		if distance >= preview:
			break
		var center := (origin + axis * distance).round()
		if not bounds.has_point(center):
			continue
		var alpha := (.36 + .64 * sin(phase * PI)) * lerpf(.38, .82, strength)
		var radius := 2.0 + (index % 3) * .54
		draw_circle(center, radius, Color("#ad74d3", alpha))
		draw_circle((center - axis * (radius + 2.8) + axis.orthogonal() * 2).round(), 1.5, Color(CUE_COLOR, alpha * .66))


func _ray_end(point: Vector2, axis: Vector2) -> Vector2:
	var horizontal := INF
	var vertical := INF
	if absf(axis.x) > .001:
		horizontal = ((bounds.end.x if axis.x > 0.0 else 0.0) - point.x) / axis.x
	if absf(axis.y) > .001:
		vertical = ((bounds.end.y if axis.y > 0.0 else 0.0) - point.y) / axis.y
	return point + axis * minf(horizontal, vertical)


func _draw_ink(bullet: Dictionary) -> void:
	var point: Vector2 = bullet["position"]
	var speed: Vector2 = bullet["velocity"]
	var axis := speed.normalized() if not speed.is_zero_approx() else Vector2.DOWN
	var side := axis.orthogonal()
	var radius := float(bullet["radius"])
	var vertices := PackedVector2Array()
	var sheen := PackedVector2Array()
	var flex := .12 * sin(_clock * 14.0 + point.x * .02)
	for vertex: Vector2 in DROP_OUTLINE:
		var slip := maxf(-vertex.x, 0.0) * flex
		var pixel := (point + radius * (vertex.x * axis + (vertex.y + slip) * side)).round()
		vertices.append(pixel)
		sheen.append(point.lerp(pixel, .68).round() - side * radius * .10)
	draw_colored_polygon(vertices, INK_CORE)
	draw_colored_polygon(sheen, Color("#5d3178"))
	draw_polyline(PackedVector2Array([vertices[6], vertices[7], vertices[8], vertices[9]]), Color("#b17ed3"), 1.8)
	var gleam := (point + axis * radius * .31 - side * radius * .36).round()
	draw_rect(Rect2(gleam, Vector2(3, 2)), Color("#e8c6f4"))
	var wake := (point - axis * (radius * 2.02) + side * radius * flex * 1.5).round()
	draw_circle(wake, maxf(1.25, radius * .15), Color("#9145ae82"))


func _draw_spell() -> void:
	if spell_progress < KnightArt.RELEASE:
		var charge := spell_progress / KnightArt.RELEASE
		var tip := _art.tip_at(_origin + knight.position, spell_progress, _spell_aim) - _origin
		_draw_sparks(tip, 1.0 - charge, 14, GOLD, FLASH)
		draw_circle(tip, 8.0 + charge * 10, Color(FLASH, charge * .20), true, -1.0, true)
	elif spell_progress < SHOT_HIT:
		var travel := inverse_lerp(KnightArt.RELEASE, SHOT_HIT, spell_progress)
		var progress := ease(travel, .75)
		var point := _spell_from.lerp(_spell_to, progress)
		AttackShadows.shadow(self, knight.position.lerp(_enemy_feet(), progress) + Vector2(4, 9), 16.0)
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
