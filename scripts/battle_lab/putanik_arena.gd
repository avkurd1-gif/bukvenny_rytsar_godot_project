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
		if hazard.has("area_radius"):
			Magic.seal_shadow(self, hazard["center"], float(hazard["area_radius"]), _age(hazard))
		_draw_magic_area(hazard, 1.0, false)


func _draw_knight() -> void:
	super._draw_knight()
	for hazard: Dictionary in hazards.areas:
		if hazard.has("area_radius"):
			Magic.seal_burst(self, hazard["center"], float(hazard["area_radius"]), _age(hazard))


func _age(hazard: Dictionary) -> float:
	return clampf(inverse_lerp(float(hazard["start"]), float(hazard["end"]), elapsed), 0.0, 1.0)


func _draw_attack_cue(cue: Dictionary) -> void:
	var strength := clampf(1.0 - (float(cue["at"]) - elapsed) / _warning_time(cue), 0.0, 1.0)
	if Hazards.accepts(cue["kind"]):
		_draw_magic_area(cue, strength, true)
	else:
		_draw_projectile_traces(cue, strength)


func _draw_projectile_traces(cue: Dictionary, strength: float) -> void:
	var origin: Vector2 = Patterns.sources(cue, bounds, _radius(cue))[0]
	if cue["kind"] == "aim":
		_draw_sparks_along_ray(origin, origin.direction_to(cue["target"]), strength)
	elif cue["kind"] == "ring":
		var rays := int(cue["rays"])
		for ray: int in range(rays):
			if not cue["skip"].has(ray):
				var axis := Vector2.from_angle(TAU * ray / rays + float(cue["angle"]))
				_draw_sparks_along_ray(origin, axis, strength)


func _draw_sparks_along_ray(origin: Vector2, axis: Vector2, strength: float) -> void:
	if axis.is_zero_approx():
		return
	var length := origin.distance_to(_ray_end(origin, axis))
	for index: int in range(floori(length / 24.0)):
		var distance := 24.0 * (index + fposmod(_clock * 3.1, 1.0))
		var point := origin + axis * distance
		var fade := 1.0 - .68 * (distance / length)
		draw_line(point.round(), (point + axis * 5).round(), Color(Magic.BRIGHT, strength * fade * .79), 2)


func _draw_magic_area(cue: Dictionary, strength: float, warning: bool) -> void:
	if cue.has("area_radius"):
		if warning:
			Magic.seal_warning(self, cue["center"], float(cue["area_radius"]), _clock, strength)
		else:
			Magic.seal_splatter(self, cue["center"], float(cue["area_radius"]), _clock)
		return
	var reverse: bool = cue.get("reverse", false)
	for rect: Rect2 in Hazards.rectangles(cue, bounds, elapsed, warning):
		var forward := Vector2.UP if reverse else Vector2.DOWN
		if warning:
			_draw_wave_warning(rect, forward, strength)
		else:
			_draw_ink_wave(rect, forward)


func _draw_wave_warning(rect: Rect2, forward: Vector2, strength: float) -> void:
	var front := rect.end.y if forward.y > 0.0 else rect.position.y
	var slots := maxi(2, floori(rect.size.x / 27.0))
	var spacing := rect.size.x / slots
	for index: int in range(slots):
		var phase := fposmod(_clock * 2.3 + index * .39, 1.0)
		var tip := Vector2(rect.position.x + (index + .5) * spacing, front)
		var point := tip - forward * lerpf(18.0, 3.0, phase)
		var opacity := sin(phase * PI) * (.45 + strength * .55)
		draw_line((point - forward * 6.0 - Vector2(4, 0)).round(), point.round(),
			Color(Magic.LILAC, opacity), 2.2)
		draw_rect(Rect2((point + Vector2(3, 0)).round(), Vector2(2, 2)), Color(Magic.BRIGHT, opacity))


func _draw_ink_wave(rect: Rect2, forward: Vector2) -> void:
	var front := rect.end.y if forward.y > 0.0 else rect.position.y
	var slots := maxi(3, ceili(rect.size.x / 9.0))
	var spacing := rect.size.x / slots
	var crest := PackedVector2Array()
	var wake := PackedVector2Array()
	var undercurl := PackedVector2Array()
	for index: int in range(slots + 1):
		var x := rect.position.x + index * spacing
		var swell := .5 + .34 * sin(x * .086 - _clock * 11.0) + .16 * sin(x * .21 + _clock * 15.0)
		var lip := Vector2(x, front) - forward * (1.0 + 5.0 * (1.0 - swell))
		crest.append(lip)
		undercurl.append(lip - forward * (6.0 + swell * 9.0))
		wake.append(Vector2(x, front) - forward * rect.size.y * (.64 + swell * .33))
	wake.reverse()
	var body := crest.duplicate()
	body.append_array(wake)
	AttackShadows.trail(self, crest.slice(1, crest.size() - 1), Vector2(1, 4), 10.0, .62)
	draw_colored_polygon(body, Color("#21112e"))
	undercurl.reverse()
	var rolling_edge := crest.duplicate()
	rolling_edge.append_array(undercurl)
	draw_colored_polygon(rolling_edge, Color("#7437a8"))
	draw_polyline(crest, Color(Magic.LILAC, .83), 2.0)
	for index: int in range(0, slots - 1, 2):
		var pulse := sin(.76 * index - _clock * 13.0)
		var tip := crest[index].lerp(crest[index + 1], .6)
		var ripple := crest[index + 1] - forward * (9.5 + pulse * 3.5)
		draw_line(crest[index], tip, Color(Magic.BRIGHT, .52 + .37 * pulse), 2.0)
		draw_line(ripple - Vector2(6, 0), ripple + Vector2(2, -forward.y * 2), Color(Magic.LILAC, .38), 1.8)
		var spray := (ripple - forward * (7.0 + pulse * 5.0)).round()
		draw_rect(Rect2(spray, Vector2(2 + absf(pulse) * 1.6, 2)), Color(Magic.BRIGHT, .39 + pulse * .22))


func _draw_ink(bullet: Dictionary) -> void:
	var velocity: Vector2 = bullet["velocity"]
	Magic.bolt(self, bullet["position"], velocity.normalized(), float(bullet["radius"]), _clock)
