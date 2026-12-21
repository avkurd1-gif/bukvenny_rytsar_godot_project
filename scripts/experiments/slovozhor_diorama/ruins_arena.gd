extends "res://scripts/battle_lab/slovozhor_arena.gd"

const Stage := preload("res://scripts/experiments/library_diorama/library_view.gd")
const Hall := preload("res://scripts/experiments/slovozhor_diorama/ruins_hall.gd")
const OPTICS := preload("res://scripts/experiments/slovozhor_diorama/ruins_optics.gdshader")
const RockArt := preload("res://scripts/experiments/slovozhor_diorama/ruins_rock_art.gd")
const BossAnimation := preload("res://scripts/experiments/slovozhor_diorama/ruins_animation.gd")
const ACTOR_SIZE := Vector2i(424, 298)
const ACTOR_FEET := Vector2(212, 231)
const ACTOR_PIXEL := .024
const DEMO_TIME := 1.78
const DEMO_RELEASE := 1.41
const WARNING := Color("#ffaa7f")

var opening_time := INF
var _stage := Stage.new()
var hall := Hall.new()
var camera := _stage.camera
var _boss_view := SubViewport.new()
var _boss_art := Node2D.new()
var _boss_sprite := Sprite3D.new()
var _boss_contact: MeshInstance3D
var _bases: Array[MeshInstance3D] = []
var _caps: Array[MeshInstance3D] = []


func _ready() -> void:
	_stage.attach(self, hall, _paint_ground, _paint_world_fx)
	_stage._focus.shader = OPTICS
	_stage._hero_contact.mesh.size = Vector2(1.52, 1.49)
	_stage._hero_contact.rotation.y = -.72
	_stage._hero_contact.material_override.set_shader_parameter("opacity", .77)
	_boss_view.size = ACTOR_SIZE
	_boss_view.transparent_bg = true
	_boss_view.gui_disable_input = true
	_boss_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_boss_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_boss_art.draw.connect(_paint_boss)
	_boss_view.add_child(_boss_art)
	add_child(_boss_view)
	_stage.setup_sprite(_boss_sprite, _boss_view.get_texture(), ACTOR_PIXEL)
	_boss_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_boss_sprite.shaded = true
	_boss_contact = _stage.make_contact_shadow(Vector2(2.83, 2.75), .90)
	_boss_contact.rotation.y = -.72
	for index: int in Ruins.RUBBLE_OFFSETS.size():
		var extent: Vector2 = Ruins.RUBBLE_CAPS[index]
		_bases.append(hall.make_block(Vector3.ZERO, _slab_scale(extent + Vector2(11, 6), .25), 3))
		_caps.append(hall.make_block(Vector3.ZERO, _slab_scale(extent, .44), index % 2 + 1))


func reset_view(config: Dictionary) -> void:
	super.reset_view(config)
	_stage.reset(bounds)
	opening_time = INF
	for index: int in _caps.size():
		var cap := _caps[index]
		var floor := _stage.to_world(Ruins.rubble_origin(_enemy_feet(), index))
		cap.position = floor + Vector3.UP * .47
		_bases[index].position = floor + Vector3(.045, .12, .06)
		cap.rotation.y = sin(index * 2.4) * .046
		cap.show()


func apply_view_settings(values: Dictionary) -> float:
	_stage.apply_view(values)
	_stage._focus.set_shader_parameter("lantern_strength", 0.0)
	_stage._focus.set_shader_parameter("fog_density", float(values["fog"])*.01)
	_stage._grade.set_shader_parameter("vignette", .28)
	_stage._focus.set_shader_parameter("lateral_blur", 0.0)
	return apply_camera_pose(values)


func _enemy_feet() -> Vector2:
	return Vector2(bounds.get_center().x, -1.0)


func apply_camera_pose(values: Dictionary) -> float:
	return _stage.apply_camera_pose(values, knight.radius, _enemy_feet())


func render_opening_frame() -> void:
	_sync_scene(0.0)
	_stage.set_opening_render(true)
	_boss_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func finish_opening_render() -> void:
	_stage.set_opening_render(false)
	_boss_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


func face_enemy() -> void:
	walk = Vector2.ZERO
	_stage.face_enemy()


func _draw() -> void:
	pass


func _process(delta: float) -> void:
	super._process(delta)
	scale = Vector2.ONE
	if is_visible_in_tree() and not settings.is_empty():
		_sync_scene(delta)


func _sync_scene(delta: float) -> void:
	var enemy := _stage.to_world(_enemy_feet())
	_boss_sprite.position = enemy + Vector3.UP * ((ACTOR_FEET.y - ACTOR_SIZE.y * .5) * ACTOR_PIXEL)
	_boss_contact.position = enemy + Vector3(-.34, .043, .25)
	var hero := _stage.to_world(knight.position)
	_stage.animate_knight(delta, hero, enemy, walk, spell_progress, hurt, knight.invulnerability)
	_stage._hero_contact.position = hero + Vector3(-.11, .043, .12)
	_stage._hero_material.set_shader_parameter("key_direction", Vector3(.43, .80, .42).normalized())
	_stage._hero_material.set_shader_parameter("warm_color", Color("#ba4563"))
	_stage._hero_material.set_shader_parameter("lantern_warmth", .08)
	var fade := 1.0 - smoothstep(.08, .9, gesture_progress) if gesture == Art.Gesture.DOWN else 1.0
	var demo := smoothstep(.0, .54, opening_time) * (1.0 - smoothstep(DEMO_RELEASE, DEMO_TIME, opening_time)) if is_finite(opening_time) else 0.0
	hall.animate(_clock, enemy, fade, maxf(demo, release))
	for index: int in _caps.size():
		_caps[index].visible = not _rubble_taken.has(index)
	_boss_art.queue_redraw()
	_stage._ground.queue_redraw()
	_stage._air.queue_redraw()


func _paint_boss() -> void:
	if is_finite(opening_time):
		var frame := BossAnimation.attack_frame(Ruins.SLAB, opening_time, .30, DEMO_RELEASE)
		BossAnimation.draw(_boss_art, ACTOR_FEET, _clock, _actor, Art.Gesture.IDLE, 0.0, 0.0,
			Ruins.SLAB, frame, true)
		return
	var cue := _next_attack()
	if cue.is_empty() and not hazards.areas.is_empty():
		cue = hazards.areas.back()
	if cue.is_empty():
		BossAnimation.draw(_boss_art, ACTOR_FEET, _clock, _actor, gesture, gesture_progress, flare)
		return
	var kind := String(cue["kind"])
	var impact := float(cue["at"])
	var strike_time := impact - float(cue["flight"]) if kind == Ruins.PALM else impact
	var frame := BossAnimation.attack_frame(kind, elapsed, impact - _warning_time(cue), strike_time)
	BossAnimation.draw(_boss_art, ACTOR_FEET, _clock, _actor, gesture, gesture_progress, flare,
		kind, frame, _mirror_attack(cue))


func _mirror_attack(cue: Dictionary) -> bool:
	return bool(cue["mirrored"]) if cue["kind"] == Ruins.RIFT else not bool(cue["mirrored"])


func _slab_scale(extent: Vector2, height: float) -> Vector3:
	return Vector3(extent.x * Stage.GROUND_SCALE.x, height, extent.y * Stage.GROUND_SCALE.y)


func _paint_flying_stone(air: Node2D, cue: Dictionary, chest: Vector2) -> void:
	var impact := float(cue["at"])
	var lock := impact - float(cue["hold"])
	var slide := smoothstep(impact - float(cue["warning"]) + .09, lock, elapsed)
	var source: Vector2 = cue["source"]
	var center := source.lerp(cue["center"], slide)
	var seed := int(cue["rubble"])
	var extent: Vector2 = Ruins.RUBBLE_CAPS[seed]
	extent = extent.lerp(Ruins._slab_size(cue), slide)
	var lift := smoothstep(.00, .66, slide) * (1.0 - pow(smoothstep(lock, impact, elapsed), 2.5))
	var height := lift * 3.10
	var position := _stage._project(center, height)
	if slide < .98:
		var hand := chest + Vector2(32 if cue["mirrored"] else -32, -22)
		Art.tether(air, hand, position, _clock, .55 * sin(slide * PI))
	var dimensions := _projected_stone_size(center, extent, height)
	RockArt.draw_stone(air, position, dimensions, lift * .13, seed, 1.0)


func _projected_stone_size(center: Vector2, extent: Vector2, height: float) -> Vector2:
	var left := _stage._project(center - Vector2(extent.x * .50, 0), height)
	var right := _stage._project(center + Vector2(extent.x * .50, 0), height)
	var back := _stage._project(center - Vector2(0, extent.y * .50), height)
	var front := _stage._project(center + Vector2(0, extent.y * .50), height)
	return Vector2(left.distance_to(right), maxf(back.distance_to(front), left.distance_to(right) * .32))


func _paint_rock_impacts(air: Node2D) -> void:
	for area: Dictionary in hazards.areas:
		var age := elapsed - float(area["start"])
		match String(area["kind"]):
			Ruins.SLAB:
				var at: Vector2 = area["center"]
				var size_on_screen := _projected_stone_size(at, Ruins._slab_size(area), .05)
				RockArt.draw_break(air, _stage._project(at, .045), size_on_screen, age, int(area["rubble"]), 10)
			Ruins.RIFT:
				_paint_rift_rocks(air, area, age)
			Ruins.PALM:
				var at: Vector2 = area["center"]
				var radius := float(area["impact_radius"])
				var size_on_screen := _projected_stone_size(at, Vector2(radius, radius) * 1.55, .05)
				RockArt.draw_break(air, _stage._project(at, .045), size_on_screen, age, 23, 8)


func _paint_rift_rocks(air: Node2D, area: Dictionary, age: float) -> void:
	for lane: int in area["lanes"].size():
		var path: PackedVector2Array = area["lanes"][lane]
		for step: int in Ruins.STONES_PER_LANE:
			var life := age - .035 - step * Ruins.STONE_INTERVAL
			if life < 0.0 or life > Ruins.STONE_LIFE + RockArt.BREAK_TIME:
				continue
			var ground := Ruins._rift_rect(path, step)
			var at := ground.get_center()
			var seed := lane * 11 + step
			var dimensions := _projected_stone_size(at, ground.size, .05)
			if life < Ruins.STONE_LIFE:
				var height := Ruins._lift(age, step) * .040
				RockArt.draw_stone(air, _stage._project(at, height), dimensions, sin(life * 7.0 + seed) * .16, seed, 1.0)
			else:
				RockArt.draw_break(air, _stage._project(at, .045), dimensions, life - Ruins.STONE_LIFE, seed, 4)


func _paint_ground() -> void:
	if settings.is_empty() or is_finite(opening_time):
		return
	for cue: Dictionary in cues:
		if not cue.get("announced", false):
			continue
		if cue["kind"] == Ruins.SLAB:
			var elapsed_to_impact := float(cue["at"]) - elapsed
			var urgency := 1.0 - clampf(elapsed_to_impact / float(cue["warning"]), 0.0, 1.0)
			var footprint := Ruins._slab_rect(cue, cue["center"])
			_stage._ground.draw_rect(footprint, Color(WARNING, .08 + .10 * urgency))
			_stage._ground.draw_rect(footprint, Color("#261326"), false, 5.0)
			_stage._ground.draw_rect(footprint, Color(WARNING, .49 + urgency * .41), false, 2.0)
		elif cue["kind"] == Ruins.RIFT:
			var preview := has_preview(cue)
			var strength := smoothstep(float(cue["at"]) - float(cue["warning"]), float(cue["at"]), elapsed)
			for path: PackedVector2Array in cue["lanes"]:
				Ruins._draw_crack(_stage._ground, path if preview else path.slice(0, 3), strength * (.37 if preview else .19))
		else:
			Ruins.draw_warning(_stage._ground, cue, elapsed, _clock, has_preview(cue))
	for area: Dictionary in hazards.areas:
		if area["kind"] == Ruins.RIFT:
			var age := elapsed - float(area["start"])
			var extent := minf(1.0 + age / Ruins.STONE_INTERVAL, Ruins.STONES_PER_LANE)
			var section := floori(extent)
			for path: PackedVector2Array in area["lanes"]:
				var crack := path.slice(0, section + 1)
				if section < Ruins.STONES_PER_LANE:
					crack.append(path[section].lerp(path[section + 1], extent - section))
				Ruins._draw_crack(_stage._ground, crack, 1.0 - smoothstep(.68, 1.0, age / float(area["duration"])))
		elif area["kind"] == Ruins.PALM:
			Ruins.draw_impact(_stage._ground, area, elapsed)


func _paint_world_fx() -> void:
	if settings.is_empty():
		return
	var air := _stage._air
	var enemy := _enemy_feet()
	var chest := _stage._project(enemy, 2.16)
	if is_finite(opening_time):
		var charge := smoothstep(.13, .93, opening_time) * (1.0 - smoothstep(DEMO_RELEASE, DEMO_TIME, opening_time))
		if charge > .0:
			Art.sparks(air, chest + Vector2(-23, -25), Vector2.UP, _clock, charge * .54, 22.0)
		return
	if spell_progress >= 0.0:
		var muzzle := _stage._project(knight.position + Vector2(19, 0), 1.53)
		_paint_spell(air, muzzle, chest, muzzle, _stage._project(knight.position, .02), _stage._project(enemy, .02))
	_paint_rock_impacts(air)
	for cue: Dictionary in cues:
		if not cue.get("announced", false):
			continue
		if cue["kind"] == Ruins.SLAB:
			_paint_flying_stone(air, cue, chest)
		elif cue["kind"] == Ruins.PALM:
			var cast := cue.duplicate()
			cast["hand"] = chest + Vector2(-24 if _mirror_attack(cue) else 24, 14)
			cast["center"] = _stage._project(cue["center"], .15)
			cast["angle"] = Vector2.DOWN.angle_to(cast["hand"].direction_to(cast["center"]))
			Ruins.draw_palm_cast(air, cast, elapsed, _clock)
	if gesture in [Art.Gesture.EXTRACT_MISSING, Art.Gesture.EXTRACT_ALL]:
		for index: int in _extraction_sources.size():
			var life := smoothstep(.08 + index * .014, .77, gesture_progress)
			var origin := _extraction_sources[index]
			var alpha := smoothstep(.0, .30, gesture_progress) * (1.0 - smoothstep(.82, 1.0, gesture_progress))
			VFX.letter_thread(air, origin, chest, _clock + index * .31, alpha * .86)
			_draw_glyph(_visible_glyphs[index], origin.lerp(chest, life), Color("#f0a392", alpha), 21, air)
	if letter_round != null and scatter_progress >= 0.0:
		for item: Dictionary in letter_round.pickups:
			var ground := _stage._project(item["position"], .12)
			var position := chest.lerp(ground, scatter_progress) - Vector2.UP * sin(scatter_progress * PI) * 32.0
			_draw_token(item["letter"], position, lerpf(.54, .87, scatter_progress), air)
	for effect: Dictionary in _feedback:
		var progress := clampf(float(effect["time"]) / .30, 0.0, 1.0)
		var origin := _stage._project(effect["from"], .11)
		var target: Vector2 = effect["to"] + _origin
		_draw_glyph(effect["letter"], origin.lerp(target, progress), Color(GOLD, 1.0 - progress * .84), 22, air)
	if decoy_progress < .62:
		var point := _stage._project(_decoy_origin, .06)
		Art.sparks(air, point, Vector2.UP, _clock, 1.0 - decoy_progress / .62, 16.0)
		_draw_glyph(_decoy_letter, point - Vector2.UP * (8.0 + decoy_progress * 32.0), Color(Art.ENERGY, 1.0 - decoy_progress / .62), 20, air)
