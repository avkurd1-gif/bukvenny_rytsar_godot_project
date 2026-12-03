extends "res://scripts/battle_lab/inkling_arena.gd"

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const Motion := preload("res://scripts/battle_lab/webweaver_motion.gd")
const Silk := preload("res://scripts/battle_lab/webweaver_silk.gd")
const LIBRARY := preload("res://assets/battle_lab/backdrops/library-topdown.webp")
const SPIDER := preload("res://assets/battle_lab/fighters/spider/front.png")
const THREAD := Silk.EDGE
var _cast_at := -1.0
var _cast_target := Vector2.ZERO


func stop() -> void:
	_cast_at = -1.0
	super.stop()


func _launch(cue: Dictionary) -> void:
	_cast_at = elapsed
	if cue["kind"] == "area":
		var strip := Hazards.box(cue["box"], bounds)
		_cast_target = Vector2(strip.get_center().x, strip.position.y + minf(strip.size.y * .5, 65.0))
	else:
		_cast_target = cue.get("target", knight.position)
	super._launch(cue)


func _backdrop() -> Texture2D:
	return LIBRARY


func _enemy_feet() -> Vector2:
	return Vector2(bounds.get_center().x, 12.0)


func _enemy_spell_target() -> Vector2:
	return _enemy_feet() - Vector2(0, 40.0)


func _draw_enemy(cue: Dictionary) -> void:
	var center := _enemy_feet()
	var vanish := smoothstep(.12, .85, defeat_progress)
	var breathe := sin(_clock * 3.7) * .013
	var age := elapsed - _cast_at if _cast_at >= 0.0 else INF
	if age >= Motion.RECOVERY and not cue.is_empty():
		age = elapsed - float(cue["at"])
	var frame := Motion.attack_index(age) if age >= -Motion.WINDUP and age < Motion.RECOVERY else 0
	var pose := Sprites.Pose.RECOVERY if flare > .08 or vanish > 0.0 else Motion.pose(frame)
	var crouch: float = float(Motion.CROUCH[frame]) / 23.0
	var sprite_size := Vector2(1.44 + breathe + crouch * .09 + vanish * .15,
		1.33 - breathe - crouch * .18 - vanish * .72)
	var ink := Color.WHITE.lerp(Color("#ffe0ae"), flare * .60)
	ink.a = (1.0 - vanish) * spawn_progress
	_shadow(center + Vector2(0, 3), Vector2(91, 12), Color("#090917ab"))
	Sprites.draw(self, SPIDER, pose, center + Vector2(sin(_clock * 24.0) * flare * 5.0, vanish * 15.0),
		sprite_size, ink)
	if age >= -.14 and age < .38:
		_draw_cast(center + Vector2(0, -30.0 + crouch * 8.0), age)
	if vanish > 0.0 and vanish < 1.0:
		_draw_sparks(center - Vector2(0, 20), vanish, 24, THREAD, Color("#542374"))


func _draw_cast(mouth: Vector2, age: float) -> void:
	if age < 0.0:
		var charge := smoothstep(-.14, 0.0, age)
		Silk.net(self, mouth, Vector2.DOWN, 5.0 + charge * 9.0, _clock, charge)
		return
	var fade := 1.0 - smoothstep(.08, .38, age)
	var step := smoothstep(0.0, .22, age)
	var head := mouth.lerp(_cast_target, step)
	if step > .02:
		var from := Vector2(mouth.x, _enemy_feet().y + 3.0)
		var to := head + Vector2(0, lerpf(from.y - mouth.y, 3.0, step))
		AttackShadows.trail(self, PackedVector2Array([from, to]), Vector2(3, 0), 5.0, fade * .53)
	Silk.strand(self, mouth, head, age, fade, 1.5)
	Silk.net(self, head, mouth.direction_to(_cast_target), 8.0 + 16.0 * step, _clock, fade)


func _draw_floor_hazards() -> void:
	for area: Dictionary in hazards.areas:
		var age := elapsed - float(area["start"])
		for rect: Rect2 in Hazards.rectangles(area, bounds, elapsed, false):
			Silk.floor_web(self, rect, smoothstep(0.0, .22, age), _clock, false)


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
		var pull := .76 + .24 * sin(_clock * 9.0 + index * 1.6)
		var length := (6.0 + rise * 7.0) * pull
		var fiber := PackedVector2Array([point - axis * length - side * 4, point, point + axis * length + side * 4])
		draw_polyline(fiber, Color(Silk.EDGE, .39 + rise * .28), 1.4)
		draw_line(point - side * 5, point + side * 5, Color(Silk.CORE, .29 + rise * .30), 1.2)


func _draw_ink(bullet: Dictionary) -> void:
	var at: Vector2 = bullet["position"]
	var velocity: Vector2 = bullet["velocity"]
	var axis := velocity.normalized()
	var radius := float(bullet["radius"])
	var tail := at - axis * (radius * 3.8 + 10.0)
	Silk.strand(self, tail, at, _clock, .86, 1.25)
	Silk.net(self, at, axis, radius, _clock, 1.0)
