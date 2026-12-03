extends "res://scripts/battle_lab/inkling_arena.gd"

const Magic := preload("res://scripts/battle_lab/putanik_magic.gd")
const CELLAR := preload("res://assets/battle_lab/backdrops/putanik-cellar-topdown.webp")
const PUTANIK := preload("res://assets/battle_lab/fighters/putanik/front.png")
const STAFF_UV := Vector2(.15, .15)
const ROBE_ROWS := [0.0, .26, .58, .78, 1.0]


func _backdrop() -> Texture2D:
	return CELLAR


func _draw_air() -> void:
	var bowl := size * Vector2(.502, .458)
	var spiral := PackedVector2Array()
	for step: int in range(91):
		var fraction := step / 90.0
		var angle := fraction * TAU * 2.8
		spiral.append(bowl + Vector2.from_angle(angle) * Vector2(159, 76) * fraction)
	draw_polyline(spiral, Color("#9f37ef32"), 7.0, true)
	draw_polyline(spiral, Color("#cb7cfe67"), 1.5, true)
	for spark: int in range(8):
		var part := 1.0 - fposmod(_clock * .27 + spark / 8.0, 1.0)
		var point := bowl + Vector2.from_angle(part * TAU * 2.8) * Vector2(159, 76) * part
		draw_rect(Rect2(point.round(), Vector2(3.0, 2.0)), Color(Magic.LILAC, .2 + sin(part * PI) * .42))
	draw_circle(bowl, 18.0 + sin(_clock * 2.4) * 4.0, Color("#b264f12c"), true, -1.0, true)
	super._draw_air()


func _enemy_feet() -> Vector2:
	return Vector2(bounds.get_center().x + 43.0, -32.0)


func _enemy_spell_target() -> Vector2:
	return _enemy_feet() - Vector2(0, 83.0)


func _show_attack_cue(cue: Dictionary) -> bool:
	return Hazards.accepts(cue["kind"]) or super._show_attack_cue(cue)


func _draw_enemy(cue: Dictionary) -> void:
	var feet := _enemy_feet()
	var vanish := smoothstep(.1, .92, defeat_progress)
	var charge := 0.0
	if not cue.is_empty():
		charge = smoothstep(float(cue["at"]) - .38, float(cue["at"]), elapsed)
	var casting := maxf(charge, smoothstep(.16, .94, release))
	var recoil := Vector2(sin(_clock * 37.0) * flare * 5.0, flare * 5.0 + vanish * 14.0)
	var height := 174.0 * (1.0 + .054 * casting - .38 * vanish)
	var extent := Vector2(height * PUTANIK.get_size().aspect(), height)
	var tint := Color.WHITE.lerp(Color("#ffe4b6"), clampf(flare * .7, 0.0, 1.0))
	tint.a = spawn_progress * (1.0 - vanish)
	_shadow(feet + Vector2(2, 2), Vector2(57, 11), Color("#090919b0"))
	for row: int in range(ROBE_ROWS.size() - 1):
		var top: float = ROBE_ROWS[row]
		var bottom: float = ROBE_ROWS[row + 1]
		var uv := PackedVector2Array([Vector2(0, top), Vector2(1, top), Vector2(1, bottom), Vector2(0, bottom)])
		var points := PackedVector2Array()
		for point: Vector2 in uv:
			points.append(_robe_point(point, feet + recoil, extent, casting))
		draw_primitive(points, PackedColorArray([tint]), uv, PUTANIK)
	var staff := _robe_point(STAFF_UV, feet + recoil, extent, casting)
	if tint.a > 0.0:
		draw_circle(staff, 15.0 + casting * 15.0, Color(Magic.LILAC, tint.a * (.07 + casting * .18)), true, -1.0, true)
		if casting > .05:
			Magic.seal(self, staff, 11.0 + casting * 9.0, _clock, tint.a * casting, release > .6)
	if vanish > 0.0 and vanish < 1.0:
		_draw_sparks(_enemy_spell_target(), vanish, 24, Magic.BRIGHT, Magic.LILAC)


func _robe_point(uv: Vector2, feet: Vector2, extent: Vector2, casting: float) -> Vector2:
	var lean := (1.0 - uv.y) * (-8.0 * casting + sin(_clock * 3.9) * 2.2)
	var cloak := smoothstep(.40, 1.0, uv.y) * sin(_clock * 6.0 - uv.y * 4) * (2.0 + casting * 4.0)
	return feet + (uv - Vector2(.51, 1.0)) * extent + Vector2(lean + cloak, 0)


func _draw_floor_hazards() -> void:
	for hazard: Dictionary in hazards.areas:
		var pulse := sin(clampf(inverse_lerp(float(hazard["start"]), float(hazard["end"]), elapsed), 0.0, 1.0) * PI)
		_draw_magic_area(hazard, .7 + pulse * .3, false)


func _draw_attack_cue(cue: Dictionary) -> void:
	if not Hazards.accepts(cue["kind"]):
		super._draw_attack_cue(cue)
		return
	var strength := clampf(1.0 - (float(cue["at"]) - elapsed) / _warning_time(cue), 0.0, 1.0)
	_draw_magic_area(cue, .48 + .52 * strength, true)


func _draw_magic_area(cue: Dictionary, strength: float, warning: bool) -> void:
	if cue.has("area_radius"):
		Magic.seal(self, cue["center"], float(cue["area_radius"]), _clock, strength, not warning)
		return
	for rect: Rect2 in Hazards.rectangles(cue, bounds, elapsed, warning):
		_draw_script_line(rect, strength, warning)
	var gap: Array = cue["gap"]
	for edge: float in gap:
		var x := bounds.position.x + bounds.size.x * edge
		draw_dashed_line(Vector2(x, bounds.position.y), Vector2(x, bounds.end.y),
			Color("#e2c9ff84" if warning else "#e8ceffbf"), 1.5, 9)


func _draw_script_line(rect: Rect2, strength: float, warning: bool) -> void:
	var fill := Color(Magic.INK if warning else Magic.LILAC, strength * (.45 if warning else .52))
	var edge := Color(Magic.LILAC if warning else Magic.BRIGHT, strength)
	draw_rect(rect, fill)
	draw_rect(rect, edge, false, 1.4 if warning else 2.3)
	var slots := floori(rect.size.x / 24.0)
	for index: int in slots:
		var point := Vector2(rect.position.x + (index + .5) * rect.size.x / slots, rect.get_center().y)
		var width := 4.0 + 2.0 * sin(_clock * 12.0 - index * .8)
		var height := minf(8.0, rect.size.y * .32)
		draw_polyline(PackedVector2Array([point + Vector2(-width, 0), point + Vector2(0, -height),
			point + Vector2(width, 0), point + Vector2(0, height), point + Vector2(-width, 0)]), edge, 1.5)


func _draw_ink(bullet: Dictionary) -> void:
	var velocity: Vector2 = bullet["velocity"]
	Magic.bolt(self, bullet["position"], velocity.normalized(), float(bullet["radius"]), _clock)
