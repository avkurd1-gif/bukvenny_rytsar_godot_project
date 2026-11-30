extends Node2D

const CONTACT := 0.660
const GOLD := Color("#ffe193")
const VIOLET := Color("#c18aee")

var profile: Dictionary = {}
var result: Dictionary = {}
var time := 0.0
var elapsed := 0.0
var entrance := 1.0
var victory := false


func _draw() -> void:
	if profile.is_empty():
		return
	var enemy_x := float(profile["enemyX"])
	var floor_y := float(profile["floor"])
	if profile.get("water", false):
		_draw_water(enemy_x, floor_y)
		if victory:
			_draw_circle(enemy_x - 15.0, floor_y + 7.0)
	if profile.get("entry") == "ceiling" and entrance < 1.0:
		var tip := maxf(0.0, floor_y - 76.0 - (1.0 - entrance) * 196.0)
		draw_line(Vector2(enemy_x + 7.0, 0), Vector2(enemy_x + 7.0, tip), VIOLET, 1)
	if result.is_empty():
		return
	if result["correct"] and elapsed >= .325 and elapsed < .735:
		_draw_word(result["word"])
	elif not result["correct"] and elapsed >= .39 and elapsed < .70:
		_draw_counter(enemy_x, float(profile["heroX"]) + 9.0, result["heavy"])
	if elapsed >= CONTACT and elapsed < CONTACT + .52:
		_draw_impact(enemy_x)


func _draw_word(word: String) -> void:
	var progress := clampf((elapsed - .325) / .303, 0.0, 1.0)
	var leading := 180.0 + progress * float(profile["spellRange"])
	var font := ThemeDB.fallback_font
	for index: int in word.length():
		var x := roundf(leading - (word.length() - 1 - index) * 10.0)
		if x <= 168.0:
			continue
		var y := 176.0 - 31.0 * sin(clampf((x - 168.0) / 165.0, 0.0, 1.0) * PI) + index % 2 * 2.0
		var point := Vector2(x, roundf(y))
		draw_string_outline(font, point, word[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 2, Color("#44263b"))
		draw_string(font, point, word[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, GOLD)
		draw_rect(Rect2(point + Vector2(-5, -2), Vector2(3, 1)), Color("#b97a4e"))


func _draw_counter(enemy_x: float, hero_x: float, heavy: bool) -> void:
	var from := enemy_x - 56.0
	var reach := smoothstep(0.0, 1.0, clampf((elapsed - .39) / (CONTACT - .39), 0.0, 1.0))
	var front := lerpf(from, hero_x, reach)
	match String(profile.get("attack", "ink")):
		"web":
			var count := 6 if heavy else 3
			for index: int in count:
				var level := 166.0 + (index - (count - 1) * .5) * 11.0
				_stroke_curve(Vector2(from, 166), Vector2(front + 27, level - 19), Vector2(front, level), VIOLET, 1.0)
			if reach > .45:
				for index: int in (4 if heavy else 2):
					_ellipse(Vector2(front + (index + 1) * 12.0, 166), Vector2(5, 6 + index * 3), VIOLET, TAU)
		"spell":
			var count := 3 if heavy else 1
			for index: int in count:
				var progress := maxf(0.0, reach - index * .07)
				var at := Vector2(
					lerpf(from, hero_x, progress),
					158.0 + (index - (count - 1) * .5) * 22.0 - sin(progress * PI) * 13.0
				).round()
				draw_rect(Rect2(at - Vector2(9, 9), Vector2(18, 18)), Color("#230f43"))
				draw_rect(Rect2(at - Vector2(8, 8), Vector2(16, 16)), VIOLET, false, 1.0)
				draw_string(ThemeDB.fallback_font, at + Vector2(-5, 4), "ЖЪЯ"[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ead2ff"))
		"ember":
			var points := PackedVector2Array([Vector2(from, 227)])
			var drift := floorf(elapsed / .023)
			for x: int in range(roundi(from), roundi(front) - 1, -8):
				var height := absf(sin((from - x) * .31 + drift * .82)) * (44.0 if heavy else 26.0)
				points.append(Vector2(x, 210 - roundf(height)))
			points.append(Vector2(front, 224))
			if points.size() > 3:
				draw_colored_polygon(points, Color("#6e1736"))
				draw_polyline(points, Color("#ef665e"), 2)
		_:
			_draw_lash(from, front, 0.0, reach)
			if heavy and elapsed >= .438:
				_draw_lash(from, front + 8.0, -21.0, reach)


func _draw_lash(from: float, front: float, offset: float, reach: float) -> void:
	var a := Vector2(from, 182.0 + offset)
	var b := Vector2(215.0, 130.0 + reach * 14.0 + offset)
	var c := Vector2(front, 185.0 - 15.0 * reach + offset * .3)
	_stroke_curve(a, b, c, Color("#180f2d"), maxf(2.0, 11.0 * reach))
	_stroke_curve(a, b, c, Color("#a35dd6"), 3.0)


func _stroke_curve(a: Vector2, b: Vector2, c: Vector2, color: Color, width: float) -> void:
	var points := PackedVector2Array()
	for index: int in range(13):
		var t := index / 12.0
		points.append(a.lerp(b, t).lerp(b.lerp(c, t), t).round())
	draw_polyline(points, color, width)


func _draw_impact(enemy_x: float) -> void:
	var gold: bool = result["correct"]
	var ember: bool = not gold and profile.get("attack") == "ember"
	var since := elapsed - CONTACT
	var t := since / .52
	var origin := Vector2(enemy_x - 25 if gold else float(profile["heroX"]) + 19, 205 if ember else 178)
	for index: int in range(19):
		var distance := (12.0 + index * 2.2) * (1.0 + t * 1.1) * t
		var point := origin + Vector2.from_angle(index * 2.4) * distance + Vector2(0, t * t * 21)
		var pigment := GOLD if gold else (Color("#ff8e69") if ember else VIOLET)
		if index % 2 == 0:
			pigment = pigment.darkened(.29)
		pigment.a = pow(1.0 - t, 1.3)
		draw_rect(Rect2(point.round(), Vector2(index % 3 + 1, index % 2 + 1)), pigment)
	if since < .176:
		var ray := maxf(1, roundf(15.0 * (1.0 - since / .176)))
		var pigment := GOLD if gold else (Color("#ffd0a1") if ember else Color("#dcc6ff"))
		draw_line(origin - Vector2(ray, 0), origin + Vector2(ray, 0), pigment, 2)
		draw_line(origin - Vector2(0, ray), origin + Vector2(0, ray), pigment, 2)


func _draw_water(x: float, y: float) -> void:
	var phases := [fposmod(time, 2.4) / 2.4, fposmod(time + 1.2, 2.4) / 2.4]
	if not result.is_empty() and elapsed >= CONTACT and elapsed < CONTACT + .82:
		phases.append((elapsed - CONTACT) / .82)
	for phase: float in phases:
		var color := Color(0.48, 0.45, 0.69, (1.0 - phase) * .32)
		_ellipse(Vector2(x, y + 3), Vector2(35 + phase * 69, 3 + phase * 16), color, PI)


func _draw_circle(x: float, y: float) -> void:
	var color := Color("#b997e5")
	color.a = .58 + sin(time * 3.1) * .12
	_ellipse(Vector2(x, y), Vector2(81, 20), color, TAU)
	var letters := "АБВГДЕЖЗИЙКЛ"
	for index: int in letters.length():
		var angle := index * TAU / letters.length()
		var point := Vector2(x + cos(angle) * 70, y + sin(angle) * 15).round()
		draw_string(ThemeDB.fallback_font, point, letters[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 7, color)


func _ellipse(center: Vector2, size: Vector2, color: Color, angle: float) -> void:
	var points := PackedVector2Array()
	for index: int in range(25):
		points.append(center + Vector2.from_angle(index * angle / 24.0) * size)
	draw_polyline(points, color, 1)
