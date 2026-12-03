extends "res://scripts/battle_lab/inkling_arena.gd"

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const Motion := preload("res://scripts/battle_lab/webweaver_motion.gd")
const Silk := preload("res://scripts/battle_lab/webweaver_silk.gd")
const LIBRARY := preload("res://assets/battle_lab/backdrops/library-topdown.webp")
const SPIDER := preload("res://assets/battle_lab/fighters/spider/front.png")
const THREAD := Silk.EDGE
const CORE := Silk.CORE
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
	var pose := _front_pose(frame, flare > .08 or vanish > 0.0)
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


func _front_pose(frame: int, flinch: bool) -> int:
	if flinch:
		return Sprites.Pose.RECOVERY
	if frame == 0 or frame >= 12:
		return Sprites.Pose.IDLE
	if frame < Motion.CAST_FRAME:
		return Sprites.Pose.WINDUP
	return Sprites.Pose.SWING if frame < 9 else Sprites.Pose.RECOVERY


func _draw_cast(mouth: Vector2, age: float) -> void:
	if age < 0.0:
		var charge := smoothstep(-.14, 0.0, age)
		Silk.net(self, mouth, Vector2.DOWN, 5.0 + charge * 9.0, _clock, charge)
		return
	var fade := 1.0 - smoothstep(.08, .38, age)
	var step := smoothstep(0.0, .22, age)
	var head := mouth.lerp(_cast_target, step)
	Silk.strand(self, mouth, head, age, fade, 1.5)
	Silk.net(self, mouth, mouth.direction_to(_cast_target), 8.0 + 25.0 * step, _clock, fade)


func _draw_floor_hazards() -> void:
	for area: Dictionary in hazards.areas:
		var age := elapsed - float(area["start"])
		for rect: Rect2 in Hazards.rectangles(area, bounds, elapsed, false):
			_draw_web(rect, smoothstep(0.0, .22, age), false)


func _draw_attack_cue(cue: Dictionary) -> void:
	if cue["kind"] != "area":
		super._draw_attack_cue(cue)
		return
	var rise := inverse_lerp(float(cue["at"]) - _warning_time(cue), float(cue["at"]), elapsed)
	for rect: Rect2 in Hazards.rectangles(cue, bounds, elapsed, true):
		_draw_web(rect, clampf(rise, 0.0, 1.0), true)


func _draw_web(rect: Rect2, rise: float, warning: bool) -> void:
	var vertical := rect.size.y > rect.size.x
	var center := rect.get_center()
	var across := Vector2.RIGHT * rect.size.x * .5 if vertical else Vector2.DOWN * rect.size.y * .5
	var thread := Vector2.DOWN * rect.size.y * .5 if vertical else Vector2.RIGHT * rect.size.x * .5
	var fill := Color(THREAD, .11 + .14 * rise) if warning else Color("#4a217ab5")
	var edge := Color(THREAD, .54 + .40 * rise) if warning else CORE
	draw_rect(rect, fill)
	draw_rect(rect, edge, false, 2.0)
	var top := center - thread
	var end := center + thread
	if warning:
		draw_dashed_line(top, end, edge, 2.0, 12.0)
		return
	for lane: int in [-1, 0, 1]:
		var offset := across * lane * .69
		draw_line(top + offset, end + offset, Color(THREAD, .79), 2.0 if lane == 0 else 1.0)
		draw_line(top + offset, top.lerp(end, rise) + offset, edge, 2.0 if lane == 0 else 1.0)
	var count := maxi(2, roundi(thread.length() / 19.0))
	for index: int in range(count):
		var a := (index + .12) / count
		var b := minf(1.0, a + .46 / count)
		var from := top.lerp(end, a) - across * .69
		var to := top.lerp(end, b) + across * .69
		draw_line(from, to, Color(THREAD, .83))
		draw_line(from + across * 1.38, to - across * 1.38, Color(THREAD, .64))
		var glint := .82 - .48 * ease(fposmod(_clock * 2.5 - b, 1.0), .7)
		draw_line(from.lerp(to, .43), from.lerp(to, .66), Color(CORE, glint), 2.0)


func _draw_ink(bullet: Dictionary) -> void:
	var at: Vector2 = bullet["position"]
	var velocity: Vector2 = bullet["velocity"]
	var axis := velocity.normalized()
	var radius := float(bullet["radius"])
	var tail := at - axis * (radius * 3.8 + 10.0)
	Silk.strand(self, tail, at, _clock, .86, 1.25)
	Silk.net(self, at, axis, radius, _clock, 1.0)
