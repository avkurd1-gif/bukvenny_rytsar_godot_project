extends "res://scripts/battle_lab/inkling_arena.gd"

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const Motion := preload("res://scripts/battle_lab/webweaver_motion.gd")
const Silk := preload("res://scripts/battle_lab/webweaver_silk.gd")
const LIBRARY := preload("res://assets/battle_lab/backdrops/library-topdown.webp")
const SPIDER := preload("res://assets/battle_lab/fighters/spider/front.png")
const DEFEAT := preload("res://assets/battle_lab/fighters/spider/defeat.png")
const InkCollapse := preload("res://scripts/battle_lab/lab_ink_collapse.gd")
const FLOOR_FLIGHT := .24
const WARNING_EDGE := Color("#e0a4ff")
const WARNING_FILL := Color("#8f4ec4")
var _cast_at := -1.0
var _cast_target := Vector2.ZERO
var _cast_flight := 0.0
var _clear_web_warnings := false
var _contour_web_warnings := false
var _show_aim_warning := true
var _target_web_areas := false


func start(config: Dictionary, definition: Dictionary, difficulty: Dictionary, seconds: float, debug_hitboxes: bool,
		letters: Array = [], teach_first_attack := false) -> void:
	_clear_web_warnings = definition.get("clear_web_warnings", false)
	_contour_web_warnings = definition.get("contour_web_warnings", false)
	_show_aim_warning = definition.get("show_aim_warning", true)
	_target_web_areas = definition.get("target_web_areas", false)
	_cast_at = -1.0
	super.start(config, definition, difficulty, seconds, debug_hitboxes, letters, teach_first_attack)


func stop() -> void:
	_cast_at = -1.0
	super.stop()


func _lock_cue(cue: Dictionary) -> void:
	super._lock_cue(cue)
	if cue["kind"] == "aim" and _target_web_areas:
		cue["stop_at_target"] = true
	if cue["kind"] != "area":
		return
	var box: Array = cue["box"]
	var full_depth := is_equal_approx(float(box[3]), 1.0)
	var full_width := is_equal_approx(float(box[2]), 1.0)
	if not full_depth and not full_width and not _target_web_areas:
		return
	# Snapshot once so the warning, airborne silk and damage share the same target.
	var offset := (knight.position - bounds.position) / bounds.size
	var half_size := Vector2(float(box[2]), float(box[3])) * .5
	var top_left := (offset - half_size).max(Vector2.ZERO)
	var bottom_right := (offset + half_size).min(Vector2.ONE)
	if full_width:
		top_left.x = 0.0
		bottom_right.x = 1.0
	if full_depth:
		top_left.y = 0.0
		bottom_right.y = 1.0
	var extent := bottom_right - top_left
	cue["box"] = [top_left.x, top_left.y, extent.x, extent.y]
	cue["web_landing"] = knight.position


func _launch(cue: Dictionary) -> void:
	_cast_flight = FLOOR_FLIGHT if cue["kind"] == "area" else 0.0
	_cast_at = elapsed - _cast_flight
	_cast_target = _web_landing(cue) if _cast_flight > 0.0 else cue.get("target", knight.position)
	super._launch(cue)


func _backdrop() -> Texture2D:
	return LIBRARY


func _enemy_feet() -> Vector2:
	return Vector2(bounds.get_center().x, 57.0)


func _enemy_spell_target() -> Vector2:
	return _enemy_feet() - Vector2(0, 40.0)


func _draw_enemy(cue: Dictionary) -> void:
	var center := _enemy_feet()
	if defeat_progress > 0.0:
		_draw_defeat(center)
		return
	var cast := _visual_cast(cue)
	var age: float = cast[0]
	var frame := _motion_frame(age)
	var pose := Sprites.Pose.RECOVERY if flare > .08 else Motion.pose(frame)
	var crouch: float = float(Motion.CROUCH[frame]) / 23.0
	var ink := Color.WHITE.lerp(Color("#ffe0ae"), flare * .60)
	ink.a = spawn_progress
	_shadow(center + Vector2(0, 3), Vector2(91, 12), Color("#090917ab"))
	Sprites.draw(self, SPIDER, pose, center + Vector2(sin(_clock * 24.0) * flare * 5.0, 0), _body_size(frame), ink)
	if age >= -.14 and age < .38:
		_draw_cast(center + Vector2(0, -30.0 + crouch * 8.0), cast[2], age, cast[1])


func _visual_cast(cue: Dictionary) -> Array:
	var age := elapsed - _cast_at if _cast_at >= 0.0 else INF
	var flight := _cast_flight
	var target := _cast_target
	if not cue.is_empty():
		var next_flight := FLOOR_FLIGHT if cue["kind"] == "area" else 0.0
		var next_age := elapsed - float(cue["at"]) + next_flight
		if next_age >= -Motion.WINDUP and (age >= .22 or next_age >= 0.0):
			age = next_age
			flight = next_flight
			target = _web_landing(cue) if flight > 0.0 else cue.get("target", knight.position)
	return [age, flight, target]


func _motion_frame(age: float) -> int:
	return Motion.attack_index(age) if age >= -Motion.WINDUP and age < Motion.RECOVERY else 0


func _body_size(frame: int) -> Vector2:
	var breathe := sin(_clock * 3.7) * .013
	var crouch: float = float(Motion.CROUCH[frame]) / 23.0
	return Vector2(1.44 + breathe + crouch * .09, 1.33 - breathe - crouch * .18)


func _draw_defeat(center: Vector2) -> void:
	var progress := defeat_progress
	var fall := smoothstep(.14, .51, progress)
	var dissolve := smoothstep(.48, .91, progress)
	var ground := center + Vector2(0, fall * 7.0)
	_shadow(ground + Vector2(0, 3), Vector2(91, 12), Color("#090917", .69 * (1.0 - dissolve)))
	InkCollapse.pool(self, ground + Vector2(0, 4), 225.0, smoothstep(.41, .96, progress), Color("#ad8ac8"))
	if dissolve < 1.0:
		var frame := 0
		if progress >= .59:
			frame = 3
		elif progress >= .36:
			frame = 2
		elif progress >= .17:
			frame = 1
		var buckle := sin(progress * 33.0) * (1.0 - fall) * 4.0
		var shade := Color.WHITE.lerp(Color("#80618f"), dissolve)
		Sprites.draw(self, DEFEAT, frame, ground + Vector2(buckle, 0), Vector2(1.44, 1.33 - dissolve * .38),
			Color(shade, 1.0 - dissolve))
	InkCollapse.drops(self, ground, 183.0, inverse_lerp(.30, 1.0, progress))


func _web_landing(cue: Dictionary) -> Vector2:
	if cue.has("web_landing"):
		return cue["web_landing"]
	var strip := Hazards.box(cue["box"], bounds)
	return Vector2(strip.get_center().x, strip.position.y + minf(strip.size.y * .50, 65.0))


func _draw_cast(mouth: Vector2, target: Vector2, age: float, flight: float) -> void:
	if age < 0.0:
		var charge := smoothstep(-.14, 0.0, age)
		Silk.net(self, mouth, Vector2.DOWN, 5.0 + charge * 9.0, _clock, charge)
		return
	if flight <= 0.0:
		var flash := 1.0 - smoothstep(0.0, .12, age)
		Silk.net(self, mouth.lerp(target, .045), mouth.direction_to(target), 8.0 + age * 23.0, _clock, flash * .73)
		return
	var step := clampf(age / flight, 0.0, 1.0)
	var ground := _enemy_feet().lerp(target, step)
	var lift := (1.0 - step) * (_enemy_feet().y - mouth.y) + 22.0 * sin(step * PI)
	var head := Vector2(mouth.x, _enemy_feet().y).lerp(target, step) - Vector2(0, lift)
	var fade := 1.0 - smoothstep(flight, flight + .12, age)
	Silk.strand(self, mouth, head, age, fade, 1.2)
	if step < 1.0:
		AttackShadows.shadow(self, ground + Vector2(4, 3), 9.0 + step * 6.0, fade * .53)
		Silk.net(self, head, mouth.direction_to(target), 8.0 + 13.0 * step, _clock, fade)


func _draw_floor_hazards() -> void:
	_paint_floor_hazards(self)


func _paint_floor_hazards(canvas: CanvasItem) -> void:
	for area: Dictionary in hazards.areas:
		var age := elapsed - float(area["start"])
		var time_left := float(area["end"]) - elapsed
		for rect: Rect2 in Hazards.rectangles(area, bounds, elapsed, false):
			Silk.floor_web(canvas, rect, smoothstep(0.0, .23, age), _clock, .78 + .22 * smoothstep(0.0, .17, time_left))


func _draw_attack_cue(cue: Dictionary) -> void:
	_paint_web_cue(self, cue)


func _paint_web_cue(canvas: CanvasItem, cue: Dictionary) -> void:
	var preview := has_preview(cue)
	var rise := clampf(inverse_lerp(float(cue["at"]) - _warning_time(cue), float(cue["at"]), elapsed), 0.0, 1.0)
	if cue["kind"] != "area":
		if _show_aim_warning and (preview or _clear_web_warnings):
			_paint_aim_warning(canvas, cue, rise, preview)
		return
	for rect: Rect2 in Hazards.rectangles(cue, bounds, elapsed, true):
		if _contour_web_warnings:
			Silk.warning_contour(canvas, rect, rise)
			continue
		if _clear_web_warnings:
			canvas.draw_rect(rect, Color(WARNING_FILL, .11 + rise * .06))
			canvas.draw_rect(rect, Color(WARNING_EDGE, .65 + rise * .20), false, 2.0)
		var vertical := rect.size.y > rect.size.x
		var half := Vector2(0, rect.size.y * .45) if vertical else Vector2(rect.size.x * .45, 0)
		_paint_thread_hint(canvas, rect.get_center() - half, rect.get_center() + half, rise, 7 if preview else 3)


func _paint_aim_warning(canvas: CanvasItem, cue: Dictionary, rise: float, preview: bool) -> void:
	var radius := _radius(cue)
	var origin := Patterns.sources(cue, bounds, radius)[0]
	var axis := origin.direction_to(cue["target"])
	if axis.is_zero_approx():
		return
	var end := _ray_end(origin, axis)
	if _clear_web_warnings:
		var edge := axis.orthogonal() * radius
		canvas.draw_colored_polygon(PackedVector2Array([origin - edge, end - edge, end + edge, origin + edge]),
			Color(WARNING_FILL, .06 + rise * .05))
		canvas.draw_line(origin - edge, end - edge, Color(WARNING_EDGE, .54 + rise * .19), 1.7, true)
		canvas.draw_line(origin + edge, end + edge, Color(WARNING_EDGE, .54 + rise * .19), 1.7, true)
	_paint_thread_hint(canvas, origin, end, rise, 6 if preview else 4)


func _paint_thread_hint(canvas: CanvasItem, start: Vector2, end: Vector2, rise: float, knots: int) -> void:
	var axis := start.direction_to(end)
	var side := axis.orthogonal()
	for index: int in range(knots):
		var point := start.lerp(end, (index + .5) / knots)
		var pull := sin(_clock * 8.5 + index * 1.51)
		var reach := 9.0 + rise * 14.0
		var ends := Vector2(.66 + .3 * pull, .82 - .14 * pull)
		var fiber := PackedVector2Array([point - axis * reach * ends.x - side * 5, point + side * pull * 3,
			point + axis * reach * ends.y + side * 5])
		canvas.draw_polyline(fiber, Color(Silk.EDGE, .48 + rise * .26), 1.5)
		canvas.draw_line(point - side * 6.0, point + side * 4.0, Color(Silk.CORE, .38 + rise * .31), 1.4)


func _draw_ink(bullet: Dictionary) -> void:
	var at: Vector2 = bullet["position"]
	var velocity: Vector2 = bullet["velocity"]
	var axis := velocity.normalized()
	var radius := float(bullet["radius"])
	var tail := at - axis * (radius * 3.8 + 10.0)
	Silk.strand(self, tail, at, _clock, .86, 1.25)
	Silk.net(self, at, axis, radius, _clock, 1.0)
