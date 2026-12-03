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
	Silk.net(self, mouth, mouth.direction_to(_cast_target), 8.0 + 25.0 * step, _clock, fade)


func _draw_floor_hazards() -> void:
	for area: Dictionary in hazards.areas:
		var age := elapsed - float(area["start"])
		for rect: Rect2 in Hazards.rectangles(area, bounds, elapsed, false):
			Silk.floor_web(self, rect, smoothstep(0.0, .22, age), _clock, false)


func _draw_attack_cue(cue: Dictionary) -> void:
	if cue["kind"] != "area":
		_draw_aim_cue(cue)
		return
	var rise := inverse_lerp(float(cue["at"]) - _warning_time(cue), float(cue["at"]), elapsed)
	for rect: Rect2 in Hazards.rectangles(cue, bounds, elapsed, true):
		Silk.floor_web(self, rect, clampf(rise, 0.0, 1.0), _clock, true)


func _draw_aim_cue(cue: Dictionary) -> void:
	var radius := _radius(cue)
	var origin := Patterns.sources(cue, bounds, radius)[0]
	var target: Vector2 = cue["target"]
	var axis := origin.direction_to(target)
	if not axis.is_zero_approx():
		var end := _ray_end(origin, axis)
		var side := axis.orthogonal() * radius
		var tint := Color(CUE_COLOR, .18 + .09 * sin(_clock * 18))
		draw_colored_polygon(PackedVector2Array([origin + side, end + side, end - side, origin - side]), tint)
		draw_line(origin + side, end + side, Color(CUE_COLOR, .46), 1.2, true)
		draw_line(origin - side, end - side, Color(CUE_COLOR, .46), 1.2, true)
		draw_dashed_line(origin, end, Color(CUE_COLOR, .53), 1.1, 7.0)
	draw_arc(target, radius + 9.0, 0.0, TAU, 22, CUE_COLOR, 2, true)


func _draw_ink(bullet: Dictionary) -> void:
	var at: Vector2 = bullet["position"]
	var velocity: Vector2 = bullet["velocity"]
	var axis := velocity.normalized()
	var radius := float(bullet["radius"])
	var tail := at - axis * (radius * 3.8 + 10.0)
	Silk.strand(self, tail, at, _clock, .86, 1.25)
	Silk.net(self, at, axis, radius, _clock, 1.0)
