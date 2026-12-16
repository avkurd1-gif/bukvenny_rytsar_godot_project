extends "res://scripts/battle_lab/inkling_arena.gd"

const Magic := preload("res://scripts/battle_lab/putanik_magic.gd")
const Fighter := preload("res://scripts/battle_lab/putanik_fighter_art.gd")
const CELLAR := preload("res://assets/battle_lab/backdrops/putanik-cellar-topdown.webp")
const CAST_FLASH := .22

var _release_at := -INF
var _release_axis := Vector2.DOWN


func stop() -> void:
	_release_at = -INF
	super.stop()


func _launch(cue: Dictionary) -> void:
	_release_at = elapsed
	var kind: String = cue["kind"]
	_release_axis = Vector2.DOWN
	if kind == "aim" or kind == "ring":
		var origin := _shot_origin()
		if kind == "aim":
			_release_axis = origin.direction_to(cue["target"])
		var fraction := (origin - bounds.position) / bounds.size
		cue["origin"] = [fraction.x, fraction.y]
	super._launch(cue)


func _backdrop() -> Texture2D:
	return CELLAR


func _enemy_feet() -> Vector2:
	return Vector2(bounds.get_center().x, bounds.position.y - 8.0)


func _enemy_spell_target() -> Vector2:
	return _enemy_feet() - Vector2(0, 83.0)


func _shot_origin() -> Vector2:
	return Fighter.muzzle(_enemy_feet(), Fighter.STRIKE)


func _projectile_bounds(radius: float) -> Rect2:
	return super._projectile_bounds(radius).expand(Vector2(bounds.position.x, _shot_origin().y - radius - 4.0))


func _process(delta: float) -> void:
	super._process(delta)
	if defeat_progress > 0.0:
		pivot_offset = _origin + _enemy_feet() - Vector2(0, 53.0)
		scale = Vector2.ONE * (1.0 + .23 * smoothstep(.40, .79, defeat_progress))


func _draw_enemy(cue: Dictionary) -> void:
	var feet := _enemy_feet()
	if defeat_progress > 0.0:
		Fighter.draw_defeat(self, feet, _clock, defeat_progress)
		return
	var cast_age := elapsed - _release_at
	if cast_age >= Fighter.RECOVERY and not cue.is_empty():
		cast_age = elapsed - float(cue["at"])
	var motion := Fighter.pose(cast_age)
	var stagger := flare * (1.0 - motion.y)
	var recoil := Vector2(sin(_clock * 37.0) * stagger * 5.0, stagger * 5.0)
	var tint := Color.WHITE.lerp(Color("#ffe4b6"), clampf(flare * .7, 0.0, 1.0))
	tint.a = spawn_progress
	_shadow(feet + Vector2(2, 2), Vector2(57, 11), Color("#090919b0"))
	var staff := Fighter.draw(self, feet + recoil, motion, _clock, tint)
	if tint.a > 0.0:
		draw_circle(staff, 13.0 + motion.x * 17.0, Color(Magic.LILAC, tint.a * (.06 + motion.x * .21)), true, -1.0, true)
		if motion.x > .05:
			Magic.charge(self, staff, _clock, tint.a * motion.x)
		if cast_age >= 0.0 and cast_age < CAST_FLASH:
			Magic.release(self, staff, _release_axis, 16.0, cast_age / CAST_FLASH)


func _draw_floor_hazards() -> void:
	_paint_magic_hazards(self)


func _paint_magic_hazards(canvas: CanvasItem) -> void:
	for hazard: Dictionary in hazards.areas:
		if hazard.has("area_radius"):
			Magic.seal_shadow(canvas, hazard["center"], float(hazard["area_radius"]), _age(hazard))
		_paint_magic_area(canvas, hazard, 1.0, false)


func _draw_knight() -> void:
	super._draw_knight()
	for hazard: Dictionary in hazards.areas:
		if hazard.has("area_radius"):
			Magic.seal_burst(self, hazard["center"], float(hazard["area_radius"]), _age(hazard))


func _age(hazard: Dictionary) -> float:
	return clampf(inverse_lerp(float(hazard["start"]), float(hazard["end"]), elapsed), 0.0, 1.0)


func _draw_attack_cue(cue: Dictionary) -> void:
	_paint_magic_warning(self, cue)


func _paint_magic_warning(canvas: CanvasItem, cue: Dictionary) -> void:
	var strength := clampf(1.0 - (float(cue["at"]) - elapsed) / _warning_time(cue), 0.0, 1.0)
	var preview := has_preview(cue)
	if Hazards.accepts(cue["kind"]):
		_paint_magic_area(canvas, cue, strength, true, preview)
	elif preview:
		_paint_projectile_traces(canvas, cue, strength)


func _paint_projectile_traces(canvas: CanvasItem, cue: Dictionary, strength: float) -> void:
	var origin := _shot_origin()
	if cue["kind"] == "aim":
		_paint_sparks_along_ray(canvas, origin, origin.direction_to(cue["target"]), strength)
	elif cue["kind"] == "ring":
		var rays := int(cue["rays"])
		var skipped := _skipped_rays(cue)
		for ray: int in range(rays):
			if not skipped.has(ray):
				var axis := Vector2.from_angle(TAU * ray / rays + float(cue["angle"]))
				_paint_sparks_along_ray(canvas, origin, axis, strength)


func _paint_sparks_along_ray(canvas: CanvasItem, origin: Vector2, axis: Vector2, strength: float) -> void:
	if axis.y <= 0.0:
		return
	origin += axis * ((bounds.position.y - origin.y) / axis.y)
	if not bounds.has_point(origin + axis):
		return
	var length := origin.distance_to(_ray_end(origin, axis))
	for index: int in range(floori(length / 46.0)):
		var distance := 46.0 * (index + fposmod(_clock * 2.1, 1.0))
		var point := origin + axis * distance
		var fade := 1.0 - .68 * (distance / length)
		Magic.energy_hint(canvas, point.round(), axis, _clock + index * .3, (.38 + strength * .62) * fade)


func _paint_magic_area(canvas: CanvasItem, cue: Dictionary, strength: float, warning: bool, preview := false) -> void:
	if cue.has("area_radius"):
		if warning:
			var radius := float(cue["area_radius"]) * (1.0 if preview else .74)
			Magic.seal_warning(canvas, cue["center"], radius, _clock, strength)
		else:
			Magic.seal_splatter(canvas, cue["center"], float(cue["area_radius"]), _clock)
		return
	var reverse: bool = cue.get("reverse", false)
	for rect: Rect2 in Hazards.rectangles(cue, bounds, elapsed, warning):
		var forward := Vector2.UP if reverse else Vector2.DOWN
		if warning:
			_paint_wave_warning(canvas, rect, forward, strength, preview)
		else:
			_paint_ink_wave(canvas, rect, forward)


func _paint_wave_warning(canvas: CanvasItem, rect: Rect2, forward: Vector2, strength: float, preview: bool) -> void:
	var front := rect.end.y if forward.y > 0.0 else rect.position.y
	var slots := maxi(2, floori(rect.size.x / (40.0 if preview else 65.0)))
	var spacing := rect.size.x / slots
	for index: int in range(slots):
		var phase := fposmod(_clock * 2.3 + index * .39, 1.0)
		var tip := Vector2(rect.position.x + (index + .5) * spacing, front)
		var point := tip - forward * lerpf(18.0, 3.0, phase)
		var opacity := sin(phase * PI) * (.45 + strength * .55)
		Magic.energy_hint(canvas, point.round(), forward, _clock + index * .3, opacity)


func _paint_ink_wave(canvas: CanvasItem, rect: Rect2, forward: Vector2) -> void:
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
	AttackShadows.trail(canvas, crest.slice(1, crest.size() - 1), Vector2(1, 4), 10.0, .62)
	canvas.draw_colored_polygon(body, Color("#21112e"))
	undercurl.reverse()
	var rolling_edge := crest.duplicate()
	rolling_edge.append_array(undercurl)
	canvas.draw_colored_polygon(rolling_edge, Color("#7437a8"))
	canvas.draw_polyline(crest, Color(Magic.LILAC, .83), 2.0)
	for index: int in range(0, slots - 1, 2):
		var pulse := sin(.76 * index - _clock * 13.0)
		var tip := crest[index].lerp(crest[index + 1], .6)
		var ripple := crest[index + 1] - forward * (9.5 + pulse * 3.5)
		canvas.draw_line(crest[index], tip, Color(Magic.BRIGHT, .52 + .37 * pulse), 2.0)
		canvas.draw_line(ripple - Vector2(6, 0), ripple + Vector2(2, -forward.y * 2), Color(Magic.LILAC, .38), 1.8)
		var spray := (ripple - forward * (7.0 + pulse * 5.0)).round()
		canvas.draw_rect(Rect2(spray, Vector2(2 + absf(pulse) * 1.6, 2)), Color(Magic.BRIGHT, .39 + pulse * .22))


func _draw_ink(bullet: Dictionary) -> void:
	var velocity: Vector2 = bullet["velocity"]
	Magic.bolt(self, bullet["position"], velocity.normalized(), float(bullet["radius"]), _clock)
