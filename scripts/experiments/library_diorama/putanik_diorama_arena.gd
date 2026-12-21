extends "res://scripts/battle_lab/putanik_arena.gd"

const Stage := preload("res://scripts/experiments/library_diorama/library_view.gd")
const RitualHall := preload("res://scripts/experiments/library_diorama/putanik_hall.gd")
const Frames := preload("res://scripts/experiments/diorama/knight_frames.gd")
const ACTOR_SIZE := Vector2i(384, 256)
const ACTOR_FEET := Vector2(188, 206)
const ART_FOOT_PAD := 9.0
const ENEMY_PIXEL := .034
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
var _actor_motion := Vector2.ZERO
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
	_actor_shadow = _stage.make_contact_shadow(Vector2(2.85, 2.45), .66)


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
	_stage._focus.set_shader_parameter("alchemy", true)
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
	_actor.position = feet + Vector3.UP * ((ACTOR_FEET.y - ART_FOOT_PAD - ACTOR_SIZE.y * .5) * ENEMY_PIXEL)
	_actor_shadow.position = feet + Vector3(0, .016, .42)
	_cast_age = elapsed - _release_at
	if is_finite(opening_time):
		_cast_age = opening_time - OPENING_RELEASE
	else:
		var cue := _next_attack()
		if _cast_age >= Fighter.RECOVERY and not cue.is_empty():
			_cast_age = elapsed - float(cue["at"])
	_actor_motion = Fighter.pose(_cast_age)
	var stagger := flare * (1.0 - _actor_motion.y)
	_actor_tint = Color.WHITE.lerp(Color("#ffe4b6"), clampf(flare * .7, 0.0, 1.0))
	var recoil := Vector2(sin(_clock * 37.0) * stagger * 4.0, stagger * 3.0)
	var muzzle := Fighter.muzzle(ACTOR_FEET + recoil, _actor_motion)
	var right := camera.global_basis.x
	right.y = 0.0
	right = right.normalized()
	_staff_world = feet + (right * (muzzle.x - ACTOR_FEET.x) +
		Vector3.UP * (ACTOR_FEET.y - ART_FOOT_PAD - muzzle.y)) * ENEMY_PIXEL
	var alive_light := 1.0 - smoothstep(.08, .58, defeat_progress)
	hall.animate_ritual(_clock, _staff_world, alive_light, _actor_motion.y)
	_stage.animate_knight(delta, _stage.to_world(knight.position), _staff_world,
		walk, spell_progress, hurt, knight.invulnerability)
	_stage._hero_material.set_shader_parameter("lantern_warmth", 0.0)
	_actor_layer.queue_redraw()
	_stage._ground.queue_redraw()
	_stage._air.queue_redraw()


func _paint_actor() -> void:
	if defeat_progress > .01:
		Fighter.draw_defeat(_actor_layer, ACTOR_FEET, _clock, defeat_progress)
		return
	var stagger := flare * (1.0 - _actor_motion.y)
	var recoil := Vector2(sin(_clock * 37.0) * stagger * 4.0, stagger * 3.0)
	var staff := Fighter.draw(_actor_layer, ACTOR_FEET + recoil, _actor_motion, _clock, _actor_tint)
	if _actor_motion.x > .05:
		Magic.charge(_actor_layer, staff, _clock, _actor_motion.x)
	if _cast_age >= 0.0 and _cast_age < CAST_FLASH:
		Magic.release(_actor_layer, staff, _release_axis, 12.0, _cast_age / CAST_FLASH)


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
			var contour := _seal_footprint(cue["center"], float(cue["area_radius"]))
			if contour.size() >= 3:
				var projected := _project_warning(contour)
				air.draw_colored_polygon(projected, Color(Color("#a557db"), .09 + .08 * urgency))
				projected.append(projected[0])
				air.draw_polyline(projected, Color("#19102eb8"), 3.8, true)
				air.draw_polyline(projected, Color(Magic.LILAC, .62 + .28 * urgency), 1.55, true)
		elif cue["kind"] == "surge":
			for danger: Rect2 in Hazards.rectangles(cue, bounds, elapsed, true):
				var clipped := danger.intersection(bounds)
				if not clipped.has_area():
					continue
				var edge := clipped.position.y if cue.get("reverse", false) else clipped.end.y
				var left := _stage._project(Vector2(clipped.position.x, edge), WARNING_HEIGHT)
				var right := _stage._project(Vector2(clipped.end.x, edge), WARNING_HEIGHT)
				air.draw_colored_polygon(_project_warning(_rectangle(clipped)), Color(Magic.LILAC, .09 + .07 * urgency))
				air.draw_line(left, right, Color("#19102eb8"), 3.8, true)
				air.draw_line(left, right, Color(Magic.LILAC, .60 + .28 * urgency), 1.55, true)


func _seal_footprint(center: Vector2, radius: float) -> PackedVector2Array:
	var circle := PackedVector2Array()
	for index: int in range(72):
		circle.append(center + Vector2.from_angle(TAU * index / 72.0) * radius)
	# Clip in the same coordinates used for collision, then project only the final outline.
	var clipped := Geometry2D.intersect_polygons(circle, _rectangle(bounds))
	return PackedVector2Array() if clipped.is_empty() else clipped[0]


func _rectangle(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)])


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
		var screen := _bolt_position(point)
		var direction := screen.direction_to(_bolt_position(point + velocity.normalized() * 14.0))
		Magic.bolt(air, screen, direction, float(bullet["radius"]), _clock)
	for hazard: Dictionary in hazards.areas:
		if hazard.has("area_radius"):
			var center: Vector2 = hazard["center"]
			var radius := float(hazard["area_radius"])
			var middle := _stage._project(center, .11)
			var edge := _stage._project(center + Vector2(radius, 0), .11)
			Magic.seal_burst(air, middle, minf(middle.distance_to(edge), 60.0), _age(hazard) * .87)
	if is_finite(opening_time) and _cast_age >= 0.0 and _cast_age < .42:
		var flight := clampf(_cast_age / .42, 0.0, 1.0)
		var start := _stage._project_world(_staff_world)
		var end := _stage._project(knight.position + Vector2(84, -20), .10)
		Magic.bolt(air, start.lerp(end, flight) + Vector2.UP * (18.0 * sin(flight * PI)),
			start.direction_to(end), 9.0, _clock)
	if spell_progress >= 0.0:
		var foot := _stage.to_world(knight.position)
		var tip := _stage._project_world(Frames.blade_tip(camera, foot, Stage.KNIGHT_PIXEL, spell_progress))
		var from := _stage._project_world(Frames.blade_tip(camera, foot, Stage.KNIGHT_PIXEL, Frames.RELEASE))
		var enemy := _stage.to_world(_enemy_feet()) + ENEMY_DISPLAY_OFFSET
		_paint_spell(air, from, _stage._project_world(enemy + Vector3.UP * 2.25), tip,
			_stage._project(knight.position, 0.0), _stage._project_world(enemy))


func _bolt_position(point: Vector2) -> Vector2:
	if point.y >= bounds.position.y:
		return _stage._project(point, .34)
	var origin := _shot_origin()
	var approach := clampf(inverse_lerp(origin.y, bounds.position.y, point.y), 0.0, 1.0)
	var entry := _stage.to_world(Vector2(point.x, bounds.position.y)) + Vector3.UP * .34
	return _stage._project_world(_staff_world.lerp(entry, approach))
