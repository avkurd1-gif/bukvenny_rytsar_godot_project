extends "res://scripts/battle_lab/inkling_arena.gd"

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const Motion := preload("res://scripts/battle_lab/webweaver_motion.gd")
const Silk := preload("res://scripts/battle_lab/webweaver_silk.gd")
const LIBRARY := preload("res://assets/battle_lab/backdrops/library-topdown.webp")
const SPIDER := preload("res://assets/battle_lab/fighters/spider/front.png")
const DEFEAT := preload("res://assets/battle_lab/fighters/spider/defeat.png")
const InkCollapse := preload("res://scripts/battle_lab/lab_ink_collapse.gd")
const FLOOR_FLIGHT := .24
var _cast_at := -1.0
var _cast_target := Vector2.ZERO
var _cast_flight := 0.0


func stop() -> void:
	_cast_at = -1.0
	super.stop()


func _launch(cue: Dictionary) -> void:
	_cast_flight = FLOOR_FLIGHT if cue["kind"] == "area" else 0.0
	_cast_at = elapsed - _cast_flight
	_cast_target = _web_landing(cue) if _cast_flight > 0.0 else cue.get("target", knight.position)
	super._launch(cue)


func _backdrop() -> Texture2D:
	return LIBRARY


func _enemy_feet() -> Vector2:
	return Vector2(bounds.get_center().x, 12.0)


func _enemy_spell_target() -> Vector2:
	return _enemy_feet() - Vector2(0, 40.0)


func _draw_enemy(cue: Dictionary) -> void:
	var center := _enemy_feet()
	if defeat_progress > 0.0:
		_draw_defeat(center)
		return
	var breathe := sin(_clock * 3.7) * .013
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
	var frame := Motion.attack_index(age) if age >= -Motion.WINDUP and age < Motion.RECOVERY else 0
	var pose := Sprites.Pose.RECOVERY if flare > .08 else Motion.pose(frame)
	var crouch: float = float(Motion.CROUCH[frame]) / 23.0
	var sprite_size := Vector2(1.44 + breathe + crouch * .09, 1.33 - breathe - crouch * .18)
	var ink := Color.WHITE.lerp(Color("#ffe0ae"), flare * .60)
	ink.a = spawn_progress
	_shadow(center + Vector2(0, 3), Vector2(91, 12), Color("#090917ab"))
	Sprites.draw(self, SPIDER, pose, center + Vector2(sin(_clock * 24.0) * flare * 5.0, 0), sprite_size, ink)
	if age >= -.14 and age < .38:
		_draw_cast(center + Vector2(0, -30.0 + crouch * 8.0), target, age, flight)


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
	for area: Dictionary in hazards.areas:
		var age := elapsed - float(area["start"])
		var time_left := float(area["end"]) - elapsed
		for rect: Rect2 in Hazards.rectangles(area, bounds, elapsed, false):
			Silk.floor_web(self, rect, smoothstep(0.0, .23, age), _clock, .78 + .22 * smoothstep(0.0, .17, time_left))


func _draw_attack_cue(cue: Dictionary) -> void:
	var preview := has_preview(cue)
	var rise := clampf(inverse_lerp(float(cue["at"]) - _warning_time(cue), float(cue["at"]), elapsed), 0.0, 1.0)
	if cue["kind"] != "area":
		if preview:
			var origin := Patterns.sources(cue, bounds, _radius(cue))[0]
			var target: Vector2 = cue["target"]
			var axis := origin.direction_to(target)
			if not axis.is_zero_approx():
				_draw_thread_hint(origin, _ray_end(origin, axis), rise, 6)
		return
	for rect: Rect2 in Hazards.rectangles(cue, bounds, elapsed, true):
		var vertical := rect.size.y > rect.size.x
		var half := Vector2(0, rect.size.y * .45) if vertical else Vector2(rect.size.x * .45, 0)
		_draw_thread_hint(rect.get_center() - half, rect.get_center() + half, rise, 7 if preview else 3)


func _draw_thread_hint(start: Vector2, end: Vector2, rise: float, knots: int) -> void:
	var axis := start.direction_to(end)
	var side := axis.orthogonal()
	for index: int in range(knots):
		var point := start.lerp(end, (index + .5) / knots)
		var pull := sin(_clock * 8.5 + index * 1.51)
		var reach := 9.0 + rise * 14.0
		var ends := Vector2(.66 + .3 * pull, .82 - .14 * pull)
		var fiber := PackedVector2Array([point - axis * reach * ends.x - side * 5, point + side * pull * 3,
			point + axis * reach * ends.y + side * 5])
		draw_polyline(fiber, Color(Silk.EDGE, .48 + rise * .26), 1.5)
		draw_line(point - side * 6.0, point + side * 4.0, Color(Silk.CORE, .38 + rise * .31), 1.4)


func _draw_ink(bullet: Dictionary) -> void:
	var at: Vector2 = bullet["position"]
	var velocity: Vector2 = bullet["velocity"]
	var axis := velocity.normalized()
	var radius := float(bullet["radius"])
	var tail := at - axis * (radius * 3.8 + 10.0)
	Silk.strand(self, tail, at, _clock, .86, 1.25)
	Silk.net(self, at, axis, radius, _clock, 1.0)
