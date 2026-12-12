extends "res://scripts/battle_lab/putanik_arena.gd"

const Stage := preload("res://scripts/experiments/library_diorama/library_view.gd")
const RitualHall := preload("res://scripts/experiments/library_diorama/putanik_hall.gd")
const Frames := preload("res://scripts/experiments/diorama/knight_frames.gd")
const ACTOR_SIZE := Vector2i(384, 256)
const ACTOR_FEET := Vector2(188, 206)
# Hood to hem is 1.20 times the knight at the standard 34-degree battle view.
const ENEMY_PIXEL := .02545
const ENEMY_DISPLAY_OFFSET := Vector3(0, 0, 1.39)
const OPENING_RELEASE := .78
const WARNING_HEIGHT := .038

var opening_time := INF
var _stage := Stage.new()
var camera := _stage.camera
var hall := RitualHall.new()
var _actor_view := SubViewport.new()
var _actor_layer := Node2D.new()
var _actor := Sprite3D.new()
var _actor_shadow: MeshInstance3D
var _actor_tint := Color.WHITE
var _cast_age := INF
var _staff_world := Vector3.ZERO


func _ready() -> void:
	_stage.attach(self, hall, _paint_ground, _paint_air)
	_actor_view.size = ACTOR_SIZE
	_actor_view.transparent_bg = true
	_actor_view.gui_disable_input = true
	_actor_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_actor_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_actor_layer.draw.connect(_paint_actor)
	_actor_view.add_child(_actor_layer)
	add_child(_actor_view)
	_stage.setup_sprite(_actor, _actor_view.get_texture(), ENEMY_PIXEL)
	_actor.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_actor_shadow = _stage.make_contact_shadow(Vector2(2.15, 1.85), .66)


func reset_view(config: Dictionary) -> void:
	super.reset_view(config)
	_stage.reset(bounds)
	opening_time = INF


func render_opening_frame() -> void:
	_sync_visuals(0.0)
	_stage.set_opening_render(true)


func finish_opening_render() -> void:
	_stage.set_opening_render(false)


func face_enemy() -> void:
	walk = Vector2.ZERO
	_stage.face_enemy()


func apply_view_settings(values: Dictionary) -> float:
	_stage.apply_view(values)
	_stage._focus.set_shader_parameter("lantern_strength", 0.0)
	_stage._focus.set_shader_parameter("lateral_blur", .41)
	return apply_camera_pose(values)


func apply_camera_pose(values: Dictionary) -> float:
	return _stage.apply_camera_pose(values, knight.radius, _enemy_feet())


func _process(delta: float) -> void:
	super._process(delta)
	scale = Vector2.ONE
	if is_visible_in_tree() and not settings.is_empty():
		_sync_visuals(delta)


func _draw() -> void:
	pass


func _sync_visuals(delta: float) -> void:
	var feet := _stage.to_world(_enemy_feet()) + ENEMY_DISPLAY_OFFSET
	_actor.position = feet + Vector3.UP * ((ACTOR_FEET.y - ACTOR_SIZE.y * .5) * ENEMY_PIXEL)
	_actor_shadow.position = feet + Vector3(0, .016, .42)
	_cast_age = opening_time - OPENING_RELEASE if is_finite(opening_time) else _animation_age(_next_attack())
	_actor_tint = Color.WHITE.lerp(Color("#ffe4b6"), clampf(flare * .7, 0.0, 1.0))
	_staff_world = _world_muzzle(_cast_age)
	var alive_light := 1.0 - smoothstep(.08, .58, defeat_progress)
	hall.animate_ritual(_clock, _staff_world, alive_light, Fighter.release_glow(_cast_age))
	_stage.animate_knight(delta, _stage.to_world(knight.position), _staff_world,
		walk, spell_progress, hurt, knight.invulnerability)
	_stage._hero_material.set_shader_parameter("lantern_warmth", 0.0)
	_actor_layer.queue_redraw()
	_stage._ground.queue_redraw()
	_stage._air.queue_redraw()


func _world_muzzle(age: float) -> Vector3:
	var foot := _stage.to_world(_enemy_feet()) + ENEMY_DISPLAY_OFFSET
	var offset := Fighter.muzzle(Vector2.ZERO, age)
	var right := camera.global_basis.x
	right.y = 0.0
	return foot + (right.normalized() * offset.x - Vector3.UP * offset.y) * ENEMY_PIXEL


func _paint_actor() -> void:
	if defeat_progress > .0:
		Fighter.draw_defeat(_actor_layer, ACTOR_FEET, defeat_progress)
		return
	Fighter.draw(_actor_layer, ACTOR_FEET, _cast_age, _clock, _actor_tint)


func _paint_ground() -> void:
	if settings.is_empty():
		return
	var ground := _stage._ground
	_paint_magic_hazards(ground)
	for cue: Dictionary in cues:
		if cue.get("announced", false) and not Hazards.accepts(cue["kind"]):
			_paint_magic_warning(ground, cue)


func _paint_ground_warnings(air: CanvasItem) -> void:
	for cue: Dictionary in cues:
		if not cue.get("announced", false) or not Hazards.accepts(cue["kind"]):
			continue
		var urgency := clampf(1.0 - (float(cue["at"]) - elapsed) / _warning_time(cue), 0.0, 1.0)
		if cue.has("area_radius"):
			var center: Vector2 = cue["center"]
			var radius := float(cue["area_radius"])
			var at := _stage._project(center, WARNING_HEIGHT)
			var outline := _project_warning(_seal_footprint(center, radius))
			Magic.seal_limits(air, outline, at)
			Magic.seal_marker(air, at, _seal_screen_radius(center, radius), _clock, urgency)
		elif cue["kind"] == "surge":
			var direction := Vector2.UP if cue.get("reverse", false) else Vector2.DOWN
			for danger: Rect2 in Hazards.rectangles(cue, bounds, elapsed, true):
				var clipped := danger.intersection(bounds)
				if not clipped.has_area():
					continue
				var front := _wave_front(clipped, direction)
				var projected := _project_warning(front)
				var middle := (front[0] + front[1]) * .5
				var step := _stage._project(middle + direction * 8.0, WARNING_HEIGHT)
				var forward := _stage._project(middle, WARNING_HEIGHT).direction_to(step)
				Magic.wave_warning(air, projected[0], projected[1], forward, _clock, urgency)


func _seal_screen_radius(center: Vector2, radius: float) -> float:
	var across := _stage._project(center - Vector2.RIGHT * radius, WARNING_HEIGHT).distance_to(
		_stage._project(center + Vector2.RIGHT * radius, WARNING_HEIGHT))
	var along := _stage._project(center - Vector2.DOWN * radius, WARNING_HEIGHT).distance_to(
		_stage._project(center + Vector2.DOWN * radius, WARNING_HEIGHT))
	return sqrt(across * along) * .46


func _project_warning(points: PackedVector2Array) -> PackedVector2Array:
	var projected := PackedVector2Array()
	for point: Vector2 in points:
		projected.append(_stage._project(point, WARNING_HEIGHT))
	return projected


func _paint_air() -> void:
	if settings.is_empty():
		return
	var air := _stage._air
	_paint_ground_warnings(air)
	for bullet: Dictionary in bullets:
		var point: Vector2 = bullet["position"]
		var velocity: Vector2 = bullet["velocity"]
		var screen := _bolt_position(point, velocity)
		var direction := screen.direction_to(_bolt_position(point + velocity.normalized() * 8.0, velocity))
		Magic.bolt(air, screen, direction, float(bullet["radius"]), _clock)
	for hazard: Dictionary in hazards.areas:
		if hazard.has("area_radius"):
			var center: Vector2 = hazard["center"]
			var radius := float(hazard["area_radius"])
			var middle := _stage._project(center, .11)
			var edge := _stage._project(center + Vector2(radius, 0), .11)
			Magic.seal_burst(air, middle, minf(middle.distance_to(edge), 60.0), _age(hazard) * .87)
	if spell_progress >= 0.0:
		var foot := _stage.to_world(knight.position)
		var tip := _stage._project_world(Frames.blade_tip(camera, foot, Stage.KNIGHT_PIXEL, spell_progress))
		var from := _stage._project_world(Frames.blade_tip(camera, foot, Stage.KNIGHT_PIXEL, Frames.RELEASE))
		var enemy := _stage.to_world(_enemy_feet()) + ENEMY_DISPLAY_OFFSET
		_paint_spell(air, from, _stage._project_world(enemy + Vector3.UP * 2.25), tip,
			_stage._project(knight.position, 0.0), _stage._project_world(enemy))


func _bolt_position(point: Vector2, velocity: Vector2) -> Vector2:
	if point.y >= bounds.position.y or velocity.y <= .001:
		return _stage._project(point, .34)
	var approach := clampf(inverse_lerp(_shot_origin().y, bounds.position.y, point.y), 0.0, 1.0)
	var entry := _stage.to_world(_shot_entry(point, velocity)) + Vector3.UP * .34
	return _stage._project_world(_world_muzzle(0.0).lerp(entry, approach))
