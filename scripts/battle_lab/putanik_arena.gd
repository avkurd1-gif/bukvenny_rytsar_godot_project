extends "res://scripts/battle_lab/inkling_arena.gd"

const Magic := preload("res://scripts/battle_lab/putanik_magic.gd")
const CELLAR := preload("res://assets/battle_lab/backdrops/putanik-cellar-topdown.webp")
const PUTANIK := preload("res://assets/battle_lab/fighters/putanik/front.png")
const STAFF_UV := Vector2(.15, .15)
const ROBE_ROWS := [0.0, .26, .58, .78, 1.0]
const CAST_FLASH := .22

var _release_at := -INF
var _release_origin := Vector2.ZERO
var _release_axis := Vector2.DOWN


func stop() -> void:
	_release_at = -INF
	super.stop()


func _launch(cue: Dictionary) -> void:
	var kind: String = cue["kind"]
	if kind == "aim" or kind == "ring":
		_release_at = elapsed
		_release_origin = Patterns.sources(cue, bounds, _radius(cue))[0]
		_release_axis = _release_origin.direction_to(cue["target"]) if kind == "aim" else Vector2.DOWN
	super._launch(cue)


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
		if charge > .05:
			Magic.charge(self, staff, _clock, tint.a * charge)
		var cast_age := elapsed - _release_at
		if cast_age < CAST_FLASH:
			var progress := cast_age / CAST_FLASH
			Magic.release(self, staff, Vector2.DOWN, 9.0, progress)
			Magic.release(self, _release_origin, _release_axis, 13.0, progress)
	if vanish > 0.0 and vanish < 1.0:
		_draw_sparks(_enemy_spell_target(), vanish, 24, Magic.BRIGHT, Magic.LILAC)


func _robe_point(uv: Vector2, feet: Vector2, extent: Vector2, casting: float) -> Vector2:
	var lean := (1.0 - uv.y) * (-8.0 * casting + sin(_clock * 3.9) * 2.2)
	var cloak := smoothstep(.40, 1.0, uv.y) * sin(_clock * 6.0 - uv.y * 4) * (2.0 + casting * 4.0)
	return feet + (uv - Vector2(.51, 1.0)) * extent + Vector2(lean + cloak, 0)


func _draw_floor_hazards() -> void:
	for hazard: Dictionary in hazards.areas:
		_draw_magic_area(hazard, 1.0, false)


func _draw_knight() -> void:
	super._draw_knight()
	for hazard: Dictionary in hazards.areas:
		if hazard.has("area_radius"):
			var progress := clampf(inverse_lerp(float(hazard["start"]), float(hazard["end"]), elapsed), 0.0, 1.0)
			Magic.seal_burst(self, hazard["center"], float(hazard["area_radius"]), progress)


func _draw_attack_cue(cue: Dictionary) -> void:
	if not Hazards.accepts(cue["kind"]):
		super._draw_attack_cue(cue)
		return
	var strength := clampf(1.0 - (float(cue["at"]) - elapsed) / _warning_time(cue), 0.0, 1.0)
	_draw_magic_area(cue, strength, true)


func _draw_magic_area(cue: Dictionary, strength: float, warning: bool) -> void:
	if cue.has("area_radius"):
		if warning:
			Magic.seal_warning(self, cue["center"], float(cue["area_radius"]), _clock, strength)
		else:
			draw_circle(cue["center"], float(cue["area_radius"]), Color(Magic.INK, .62))
			draw_arc(cue["center"], float(cue["area_radius"]), 0, TAU, 36, Color(Magic.LILAC, .91), 2.2)
		return
	var reverse: bool = cue.get("reverse", false)
	for rect: Rect2 in Hazards.rectangles(cue, bounds, elapsed, warning):
		_draw_script_line(rect, strength, warning, reverse)
	var gap: Array = cue["gap"]
	for edge: float in gap:
		var x := bounds.position.x + bounds.size.x * edge
		draw_dashed_line(Vector2(x, bounds.position.y), Vector2(x, bounds.end.y),
			Color("#e2c9ff8c" if warning else "#e8ceff70"), 1.5, 9)


func _draw_script_line(rect: Rect2, strength: float, warning: bool, reverse: bool) -> void:
	var direction := -1.0 if reverse else 1.0
	var front := rect.position.y if reverse else rect.end.y
	var slots := maxi(1, floori(rect.size.x / 22.0))
	if warning:
		draw_rect(rect, Color(Magic.LILAC, .40 + strength * .41), false, 1.6)
	else:
		draw_rect(rect, Color(Magic.INK, .72))
		draw_rect(rect, Color(Magic.LILAC, .72), false, 1.7)
		draw_line(Vector2(rect.position.x, front), Vector2(rect.end.x, front), Magic.BRIGHT, 2.3)
	var spacing := rect.size.x / slots
	for index: int in slots:
		var x := rect.position.x + (index + .5) * spacing
		var tip := Vector2(x, front)
		if warning:
			var ruler := tip - Vector2.DOWN * direction * 8.0
			draw_polyline(PackedVector2Array([ruler + Vector2(-4, -5 * direction), ruler,
				ruler + Vector2(4, -5 * direction)]), Color(Magic.LILAC, .52 + strength * .41), 1.6)
			continue
		var depth := rect.size.y * (.44 + .27 * sin(_clock * 19.0 - index * 1.7))
		var end := tip - Vector2.DOWN * direction * depth
		var half_width := spacing * .38
		var slope := Vector2(half_width * .43, -direction * depth * .58)
		draw_colored_polygon(PackedVector2Array([tip - Vector2(half_width, direction * 3),
			tip, tip + Vector2(half_width, -direction * 3), tip + slope, end]),
			Magic.VIOLET if index % 2 == 0 else Color(Magic.LILAC, .86))


func _draw_ink(bullet: Dictionary) -> void:
	var velocity: Vector2 = bullet["velocity"]
	Magic.bolt(self, bullet["position"], velocity.normalized(), float(bullet["radius"]), _clock)
