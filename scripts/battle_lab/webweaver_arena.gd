extends "res://scripts/battle_lab/inkling_arena.gd"

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const LIBRARY := preload("res://assets/battle_lab/backdrops/library-topdown.webp")
const SPIDER := preload("res://assets/battle_lab/fighters/spider/front.png")
const THREAD := Color("#c88af4")
const SILK := Color("#f0ccff")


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
	var pose := Sprites.Pose.IDLE
	if release >= .48:
		pose = Sprites.Pose.SWING
	elif release > 0.0 or flare > .08 or vanish > 0.0:
		pose = Sprites.Pose.RECOVERY
	elif not cue.is_empty():
		pose = Sprites.Pose.WINDUP
	var sprite_size := Vector2(1.44 + breathe + vanish * .15, 1.33 - breathe - vanish * .72)
	var ink := Color.WHITE.lerp(Color("#ffe0ae"), flare * .60)
	ink.a = (1.0 - vanish) * spawn_progress
	_shadow(center + Vector2(0, 3), Vector2(91, 12), Color("#090917ab"))
	Sprites.draw(self, SPIDER, pose, center + Vector2(sin(_clock * 24.0) * flare * 5.0, vanish * 15.0),
		sprite_size, ink)
	if vanish > 0.0 and vanish < 1.0:
		_draw_sparks(center - Vector2(0, 20), vanish, 24, THREAD, Color("#542374"))


func _draw_floor_hazards() -> void:
	for area: Dictionary in hazards.areas:
		for rect: Rect2 in Hazards.rectangles(area, bounds, elapsed, false):
			_draw_web(rect, 1.0, false)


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
	var fill := Color(THREAD, .12 + .14 * rise) if warning else Color("#512d78aa")
	var edge := Color(THREAD, .55 + .45 * rise) if warning else SILK
	draw_rect(rect, fill)
	draw_rect(rect, edge, false, 2.0)
	var top := center - thread
	var end := center + thread
	if warning:
		draw_dashed_line(top, end, edge, 2.0, 12.0)
		return
	for lane: int in [-1, 0, 1]:
		var offset := across * lane * .69
		draw_line(top + offset, end + offset, edge, 2.0 if lane == 0 else 1.0)
	var count := maxi(2, roundi(thread.length() / 19.0))
	for index: int in range(count):
		var a := (index + .12) / count
		var b := minf(1.0, a + .46 / count)
		var from := top.lerp(end, a) - across * .69
		var to := top.lerp(end, b) + across * .69
		draw_line(from, to, Color(THREAD, .83))
		draw_line(from + across * 1.38, to - across * 1.38, Color(THREAD, .64))


func _draw_ink(bullet: Dictionary) -> void:
	var at: Vector2 = bullet["position"]
	var velocity: Vector2 = bullet["velocity"]
	var axis := velocity.normalized()
	var normal := axis.orthogonal()
	var radius := float(bullet["radius"])
	var tail := at - axis * (radius * 2.8 + 4)
	for offset: float in [-.65, 0.0, .65]:
		draw_line(tail + normal * offset * radius * .45, at + normal * offset * radius,
			Color(THREAD, .66), 2.0)
	draw_circle(at, radius, Color("#532e7f"))
	draw_arc(at, radius - 1.0, 0, TAU, 16, SILK, 1.8)
	draw_line(at - normal * radius * .72, at + normal * radius * .72, SILK, 2.0)
