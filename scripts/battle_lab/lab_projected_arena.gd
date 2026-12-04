extends "res://scripts/battle_lab/lab_arena.gd"

const Background := preload("res://assets/battle_lab/backdrops/black-lake-topdown.webp")
const Banner := preload("res://scripts/battle_lab/lab_banner.gd")
const KnightArt := preload("res://scripts/battle_lab/inkling_knight_art.gd")
const FloodMap := preload("res://scripts/battle_lab/lab_flood_map.gd")
const Lake := preload("res://scripts/battle_lab/lab_lake_attacks.gd")
const Water := preload("res://scripts/battle_lab/lab_water_fx.gd")
const InkDrop := preload("res://scripts/battle_lab/lab_ink_drop.gd")
const Stage := preload("res://scripts/battle_lab/lab_boss_stage.gd")
const FLASH := Color("#fff1c4")

var projection: Banner
var flood_tiles: Array[Array] = []
var reclaimed_tile: Array = []
var cleanse_progress := 0.0
var _stage: Stage
var _visual_feet := Vector2.ZERO
var _clock := 0.0
var _art := KnightArt.new()


func set_projection(banner: Banner, config: Dictionary) -> void:
	projection = banner
	_stage = get_parent() as Stage if banner != null else null
	flood_tiles.clear()
	reclaimed_tile.clear()
	if projection != null:
		settings = config["arena"]
		bounds = Rect2(0, 0, float(settings["width"]), float(settings["height"]))
		knight.setup(config["hero"], config["shield"], Patterns.point(settings["spawn"], bounds))
		_visual_feet = knight.position
		_art.reset()
	queue_redraw()


func show_flood(tiles: Array[Array], cleared: Array, wave: float) -> void:
	flood_tiles = tiles
	reclaimed_tile = cleared
	cleanse_progress = wave
	queue_redraw()


func _process(delta: float) -> void:
	if projection == null:
		return
	_clock += delta
	var previous := _visual_feet
	_visual_feet = knight.position
	var stride := ((_visual_feet - previous) / maxf(.01, 160.0 * delta)).limit_length()
	_art.tick(delta, stride)
	queue_redraw()


func _draw() -> void:
	if projection == null:
		super._draw()
		return
	_draw_backdrop()
	draw_rect(Rect2(Vector2.ZERO, size), Color("#080d1a26"))
	_draw_mist()
	var pose := projection.enemy_pose()
	if projection.animation == "phase_in":
		pose = &"recovery"
	var target := _stage.boss_feet - Vector2(12, 72)
	if projection.boss_art != null:
		target = projection.boss_art.draw_actor(self, _stage.boss_feet, _stage.boss_height, pose, projection.animation,
			projection.progress, _clock, projection.defense_motion())

	draw_set_transform(_field_offset(), 0.0, Vector2.ONE * _field_scale())
	_draw_bank_edges()
	if active:
		var inundated: Array[Rect2] = []
		for area: Dictionary in hazards.areas:
			if _joins_bank(area):
				inundated.append_array(Hazards.rectangles(area, bounds, elapsed, false))
		FloodMap.draw_banks(self, bounds, inundated, _clock)
		_draw_attacks()
	elif not flood_tiles.is_empty() or not reclaimed_tile.is_empty():
		FloodMap.draw(self, bounds, flood_tiles, reclaimed_tile, cleanse_progress, _clock)
	if hitboxes:
		draw_arc(knight.position, knight.radius, 0.0, TAU, 25, Color.GREEN_YELLOW, 1.2)
	draw_set_transform(Vector2.ZERO)

	var hero_feet := _screen_position(_visual_feet)
	var aim := clampf(Vector2.UP.angle_to(hero_feet.direction_to(target)) * .67, -.94, .94)
	var firing := projection.animation == "strike"
	var launch := projection.impact_fraction() * .54
	var swing := _swing_time(projection.progress, launch) if firing else -1.0
	_draw_knight(hero_feet, swing, aim)
	if firing:
		_draw_sword_wave(hero_feet, target, aim, launch)


func _field_offset() -> Vector2:
	return _stage.play_area.get_center() - bounds.size * _field_scale() * .5


func _field_scale() -> float:
	return minf(_stage.play_area.size.x / bounds.size.x, _stage.play_area.size.y / bounds.size.y)


func _screen_position(world: Vector2) -> Vector2:
	return _field_offset() + world * _field_scale()


func _draw_backdrop() -> void:
	var target := Rect2(0, 0, size.x, size.y)
	var image := Background.get_size()
	var zoom := maxf(target.size.x / image.x, target.size.y / image.y)
	var crop := target.size / zoom
	draw_texture_rect_region(Background, target, Rect2((image - crop) * .5, crop))


func _draw_mist() -> void:
	for strip: int in range(8):
		var y := _field_offset().y + strip * bounds.size.y * _field_scale() / 8.0
		var x := fposmod(_clock * (7.0 + strip % 3) + strip * 127.0, size.x + 115.0) - 70.0
		draw_rect(Rect2(x, y, 65.0 + strip % 4 * 13.0, 3.0), Color("#c4d2ec0a"))


func _draw_bank_edges() -> void:
	var tint := Color("#c5d5e59c")
	for corner: Vector2 in [bounds.position, Vector2(bounds.end.x, 0), Vector2(0, bounds.end.y), bounds.end]:
		var inward := corner.direction_to(bounds.get_center()).sign()
		draw_line(corner, corner + Vector2(inward.x * 11.0, 0), tint, 1)
		draw_line(corner, corner + Vector2(0, inward.y * 11.0), tint, 1)


func _draw_bullet(bullet: Dictionary) -> void:
	if projection == null:
		super._draw_bullet(bullet)
		return
	var at: Vector2 = bullet["position"]
	var velocity: Vector2 = bullet["velocity"]
	var radius := float(bullet["radius"])
	InkDrop.draw(self, at, velocity, radius, .12 * sin(_clock * 13.0 + at.x * .13))
	if hitboxes:
		draw_arc(at, radius, 0.0, TAU, 18, Color.CORAL if bullet["blockable"] else Color.RED, 1.0)


func _draw_hazard(area: Dictionary) -> void:
	if projection == null:
		super._draw_hazard(area)
		return
	if not _joins_bank(area):
		Lake.hazard(self, area, bounds, elapsed, _clock)
	if hitboxes:
		Hazards.draw_hitbox(self, area, bounds, elapsed, false)


func _joins_bank(area: Dictionary) -> bool:
	return area["kind"] == "flood" or area.get("grow_from", "") in ["left", "right"]


func _draw_puddle(pool: Dictionary) -> void:
	if projection == null:
		super._draw_puddle(pool)
		return
	var radius := float(settings["puddle_radius"])
	Lake.blot(self, pool["position"], radius, _clock, minf(1.0, float(pool["time"]) * 5.0))
	if hitboxes:
		draw_arc(pool["position"], radius, 0.0, TAU, 22, Color.RED, 1.0)


func _draw_warning(cue: Dictionary) -> void:
	if projection == null:
		super._draw_warning(cue)
		return
	var preview := has_preview(cue)
	var seconds := _warning_time(cue)
	if Hazards.accepts(cue["kind"]):
		Lake.warning(self, cue, bounds, elapsed, seconds, preview)
		if hitboxes:
			Hazards.draw_hitbox(self, cue, bounds, elapsed, true)
		return
	var radius := _radius(cue)
	var pulse := clampf(1.0 - (float(cue["at"]) - elapsed) / seconds, 0.0, 1.0)
	for source: Vector2 in Patterns.sources(cue, bounds, radius):
		var entry := source.clamp(bounds.position + Vector2.ONE * 3, bounds.end - Vector2.ONE * 3)
		Water.bubbles(self, entry, radius * (2.1 if preview else 1.24), elapsed,
			(.43 + pulse * .32) * (1.0 if preview else .68))


func _draw_knight(feet: Vector2, swing: float, aim: float) -> void:
	var shadow := PackedVector2Array()
	for step: int in range(24):
		shadow.append(feet + Vector2.from_angle(TAU * step / 24.0) * Vector2(31, 8))
	draw_colored_polygon(shadow, Color("#080e1ac7"))
	var tint := Color.WHITE
	if active and knight.invulnerability > 0.0 and floori(knight.invulnerability * 15.0) % 2 == 0:
		tint.a = .56
	_art.render(self, feet, tint, swing, aim)
	draw_set_transform(Vector2.ZERO)


func _swing_time(progress: float, launch: float) -> float:
	if progress <= launch:
		return KnightArt.RELEASE * progress / launch
	return lerpf(KnightArt.RELEASE, 1.0, inverse_lerp(launch, 1.0, progress))


func _draw_sword_wave(hero_feet: Vector2, target: Vector2, aim: float, launch: float) -> void:
	var p := projection.progress
	var impact := projection.impact_fraction()
	var tip := _art.tip_at(hero_feet, KnightArt.RELEASE, aim)
	if p < launch:
		var blade := _art.tip_at(hero_feet, _swing_time(p, launch), aim)
		draw_circle(blade, 9.0, Color(FLASH, .10 + p * .44), true, -1.0, true)
	elif p < impact:
		var flow := inverse_lerp(launch, impact, p)
		var progress := ease(flow, .83)
		var point := tip.lerp(target, progress)
		var direction := tip.direction_to(target)
		var tail := point - direction * lerpf(23.0, 60.0, flow)
		var weight := 9.0 if projection.powered else 6.0
		AttackShadows.shadow(self, hero_feet.lerp(_stage.boss_feet, progress) + Vector2(4, 9), weight * 2.3)
		draw_line(tail, point, Color(GOLD, .38), weight * 1.7, true)
		draw_line(tail.lerp(point, .32), point, FLASH, 2.2, true)
		draw_arc(point, 19.0, direction.angle() - 1.28, direction.angle() + 1.28, 29, FLASH, weight * .52, true)
	else:
		var scatter := inverse_lerp(impact, 1.0, p)
		for index: int in range(20):
			var ray := Vector2.from_angle(index * 2.4)
			var point := target + ray * (9 + index * 2.7) * scatter
			draw_rect(Rect2(point.round(), Vector2.ONE * (3 + index % 4)), Color(GOLD, (1.0 - scatter) * .83))
		draw_arc(target, 15 + scatter * 41, 0.0, TAU, 22, Color(FLASH, (1.0 - scatter) * .63), 2.2, true)
