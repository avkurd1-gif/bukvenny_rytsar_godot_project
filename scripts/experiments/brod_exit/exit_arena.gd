extends "res://scripts/battle_lab/inkling_arena.gd"

const Framing := preload("res://scripts/experiments/arena_framing.gd")
const Drizzle := preload("res://scripts/experiments/brod_exit/drizzle.gd")
const Scenery := preload("res://scripts/experiments/brod_exit/exit_scenery.gd")
const FOCUS := preload("res://scripts/experiments/diorama/tilt_shift.gdshader")
const GRADE := preload("res://scripts/experiments/diorama/diorama_grade.gdshader")
const Walk := preload("res://scripts/exploration_walk/brod_walk.gd")
const VILLAGE := preload("res://scenes/exploration/TikhiyBrodWalk.tscn")
const VIEW_SIZE := Vector2i(1024, 576)
const WORLD_SCALE := 1.30
const GROUND_HEIGHT := .16
const KNIGHT_ATLAS := preload("res://assets/battle_lab/fighters/knight/brod_exit_128.png")
const KNIGHT_CELL := Vector2(128.0, 128.0)
const KNIGHT_FEET := Vector2(64.0, 120.0)
const KNIGHT_PIXEL := .020
const KNIGHT_COLUMNS := 25
const KNIGHT_ATTACK_ROW := 8
const KNIGHT_ATTACK_FRAMES := 16
const KNIGHT_RELEASE_FRAME := 10
const ATTACK_TIPS := [
	Vector2(108, 47), Vector2(108, 47), Vector2(121, 51), Vector2(78, 6), Vector2(49, 23),
	Vector2(48, 25), Vector2(48, 24), Vector2(48, 25), Vector2(52, 12), Vector2(97, 76),
	Vector2(110, 52),
]
const GROUND_SCALE := Vector2(.011, .021)
const CREATURE_FEET := Vector2(128, 143)
const GROUND_CENTER := Vector3(.28, 0, Walk.EXIT_Z)

var village: Walk
var _world_view: SubViewport
var _ground_view: SubViewport
var _ground: Node2D
var _field: MeshInstance3D
var _air: Node2D
var _creature: Sprite3D
var _creature_art: Node2D
var _camera: Camera3D
var _scenery: Scenery
var _drizzle: Drizzle
var _knight_texture := AtlasTexture.new()
var _walk_time := 0.0
var _idle_time := 0.0


func _ready() -> void:
	_world_view = SubViewport.new()
	_world_view.size = VIEW_SIZE
	_world_view.own_world_3d = true
	_world_view.gui_disable_input = true
	_world_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_world_view)
	village = VILLAGE.instantiate()
	village.arena_preview = true
	village.scale = Vector3.ONE * WORLD_SCALE
	_world_view.add_child(village)
	_camera = village.camera
	village.atmosphere.shader = FOCUS
	village.grade.shader = GRADE
	_scenery = Scenery.new()
	village.add_child(_scenery)
	_scenery.build(village)
	var leaves := village.get_node("WindblownLeaves") as MultiMeshInstance3D
	leaves.hide()
	leaves.set_process(false)
	var weather := village.get_node("Weather")
	var previous_rain := weather.get_node("Rain") as Control
	previous_rain.hide()
	previous_rain.set_process(false)
	_drizzle = Drizzle.new()
	weather.add_child(_drizzle)
	_drizzle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	village._make_puddle([.45, -21.9, 3.2, 1.85, false])
	village._make_puddle([-2.8, -20.3, 2.8, 1.65, false])
	for puddle: Node3D in village.get_node("Puddles").get_children():
		if absf(puddle.position.z - GROUND_CENTER.z) < 6.0:
			puddle.position.y = .138
	_knight_texture.atlas = KNIGHT_ATLAS
	_knight_texture.region = Rect2(Vector2(0, 2) * KNIGHT_CELL, KNIGHT_CELL)
	_knight_texture.filter_clip = true
	village.hero.visual.texture = _knight_texture
	village.hero.visual.pixel_size = KNIGHT_PIXEL
	village.hero.visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	village.hero.visual.shaded = true
	village.hero.visual.billboard = BaseMaterial3D.BILLBOARD_DISABLED

	var display := TextureRect.new()
	display.texture = _world_view.get_texture()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(display)
	_air = Node2D.new()
	_air.draw.connect(_paint_air)
	add_child(_air)
	_build_ground()
	_build_creature()


func _build_ground() -> void:
	_ground_view = _actor_view(Vector2i(842, 326))
	_ground = Node2D.new()
	_ground.draw.connect(_paint_ground)
	_ground_view.add_child(_ground)
	var material := StandardMaterial3D.new()
	material.albedo_texture = _ground_view.get_texture()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_field = MeshInstance3D.new()
	_field.mesh = PlaneMesh.new()
	_field.position = GROUND_CENTER + Vector3.UP * GROUND_HEIGHT
	_field.material_override = material
	_field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	village.add_child(_field)


func _build_creature() -> void:
	var portrait := _actor_view(Vector2i(256, 192))
	_creature_art = Node2D.new()
	_creature_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_creature_art.draw.connect(_paint_creature)
	portrait.add_child(_creature_art)
	_creature = Sprite3D.new()
	_creature.texture = portrait.get_texture()
	_creature.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_creature.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_creature.pixel_size = .016
	_creature.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	village.add_child(_creature)


func _actor_view(dimensions: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = dimensions
	viewport.transparent_bg = true
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	return viewport


func reset_view(config: Dictionary) -> void:
	super.reset_view(config)
	_ground_view.size = Vector2i(bounds.size)
	var plane := _field.mesh as PlaneMesh
	plane.size = bounds.size * GROUND_SCALE
	_walk_time = 0.0
	_idle_time = 0.0
	village.hero.facing = 2
	_creature.position = _local_at(_enemy_feet()) + Vector3.UP * ((CREATURE_FEET.y - 96.0) * _creature.pixel_size)


func apply_view_settings(values: Dictionary) -> float:
	var quality := int(values["quality"])
	var density: float = [.69, .86, 1.0, 1.12][quality] * (float(values["render_scale"]) * .01)
	_world_view.size = Vector2i(VIEW_SIZE * density)
	_world_view.positional_shadow_atlas_size = [512, 1024, 2048][int(values["shadows"])]
	village.reflection_view.size = Vector2i(448, 252) if quality > 1 else Vector2i(320, 180)
	var focus := village.atmosphere
	focus.set_shader_parameter("dof", values["dof"])
	focus.set_shader_parameter("auto_focus", values["auto_focus"])
	focus.set_shader_parameter("strength", values["dof_strength"] * .01)
	focus.set_shader_parameter("focus_width", values["focus_width"])
	focus.set_shader_parameter("near_blur", values["near_blur"] * .01)
	focus.set_shader_parameter("far_blur", values["far_blur"] * .01)
	focus.set_shader_parameter("falloff", values["focus_falloff"])
	focus.set_shader_parameter("focus_tilt", deg_to_rad(values["focus_tilt"]))
	focus.set_shader_parameter("fog_density", values["fog"] * .01)
	focus.set_shader_parameter("ao", values["ao"] * .01)
	focus.set_shader_parameter("taps", [4, 6, 8, 12][quality])
	focus.set_shader_parameter("lantern_position", _scenery.lantern.global_position)
	focus.set_shader_parameter("lantern_strength", values["warm"] * .01)
	village.grade.set_shader_parameter("exposure", values["brightness"] * .01)
	village.grade.set_shader_parameter("saturation", values["saturation"] * .01)
	village.grade.set_shader_parameter("image_contrast", values["contrast"] * .01)
	village.grade.set_shader_parameter("bloom", values["bloom"] * .01)
	_scenery.configure(values)
	_drizzle.warmth = values["warm"] * .01
	for puddle: Dictionary in village._waters:
		var material: ShaderMaterial = puddle["material"]
		material.set_shader_parameter("lantern_position", _scenery.lantern.global_position)
		material.set_shader_parameter("reflection_strength", values["reflections"] * .01)
		material.set_shader_parameter("lantern_energy", values["warm"] * .01)
	return apply_camera_pose(values)


func apply_camera_pose(values: Dictionary) -> float:
	var center := village.to_global(GROUND_CENTER)
	var anchor := center + Vector3(0, values["height"], -.20)
	var corners := PackedVector3Array()
	var full_field := bounds.grow(-knight.radius)
	for x: float in [full_field.position.x, full_field.end.x]:
		for z: float in [full_field.position.y, full_field.end.y]:
			corners.append(village.to_global(_local_at(Vector2(x, z))))
	var fov := Framing.apply(_camera, values, anchor, corners)
	_configure_focus(center + Vector3.UP * .84, corners, deg_to_rad(values["focus_tilt"]))
	village.align_water_reflection(anchor)
	_drizzle.lantern_uv = _camera.unproject_position(_scenery.lantern.global_position) / Vector2(_world_view.size)
	return fov


func _configure_focus(center: Vector3, corners: PackedVector3Array, tilt: float) -> void:
	var far := 0.0
	var near := 0.0
	var toward_eye := _camera.global_position - center
	toward_eye.y = 0.0
	toward_eye = toward_eye.normalized()
	var slope := tan(tilt)
	for corner: Vector3 in corners:
		var offset := corner - center
		for height: float in [0.0, 3.17]:
			var plane := offset.dot(toward_eye) + (offset.y + height) * slope
			far = minf(far, plane)
			near = maxf(near, plane)
	village.atmosphere.set_shader_parameter("focus_center", center)
	village.atmosphere.set_shader_parameter("field_planes", Vector2(far, near))


func _process(delta: float) -> void:
	super._process(delta)
	scale = Vector2.ONE
	if not is_visible_in_tree() or settings.is_empty():
		return
	_animate_knight(delta)
	_scenery.animate(_local_at(_enemy_feet()), _clock, 1.0 - smoothstep(.10, .72, defeat_progress))
	_creature_art.queue_redraw()
	_ground.queue_redraw()
	_air.queue_redraw()


func _draw() -> void:
	pass


func _animate_knight(delta: float) -> void:
	var hero := village.hero
	hero.position = _local_at(knight.position)
	var moving := walk.length_squared() > .01
	if spell_progress >= 0.0:
		hero.facing = 2
	elif moving:
		if absf(walk.x) >= absf(walk.y):
			hero.facing = 3 if walk.x > 0.0 else 1
		else:
			hero.facing = 0 if walk.y > 0.0 else 2
	_walk_time = _walk_time + delta if moving else 0.0
	_idle_time = 0.0 if moving else _idle_time + delta
	var row := hero.facing + (4 if moving else 0)
	var frame := floori(_walk_time * 17.0 if moving else _idle_time * 5.88) % KNIGHT_COLUMNS
	if spell_progress >= 0.0:
		row = KNIGHT_ATTACK_ROW
		frame = _attack_frame(spell_progress)
	_knight_texture.region = Rect2(Vector2(frame, row) * KNIGHT_CELL, KNIGHT_CELL)
	var charge := maxf(0.0, sin(spell_progress * PI)) if spell_progress >= 0.0 else 0.0
	_align_knight(hero.visual, hero.global_position)
	var to_lamp := _scenery.lantern.global_position - hero.global_position
	var warm := exp(-to_lamp.length_squared() * .028) * .27 * _drizzle.warmth
	var resting_tint := Color("#e8f0ff").lerp(Color("#ffdb9c"), clampf(warm, 0.0, .6))
	var pigment := resting_tint.lerp(Color("#ffd588"), charge * .67).lerp(Color("#f68abe"), hurt * .76)
	if knight.invulnerability > 0.0 and floori(knight.invulnerability * 16.0) % 2 == 0:
		pigment.a = .56
	hero.visual.modulate = pigment


func _align_knight(visual: Sprite3D, feet: Vector3) -> void:
	# A screen-parallel plane gives the whole sprite one perspective scale.
	var basis := _camera.global_basis.orthonormalized()
	var foot_offset := (KNIGHT_FEET.y - KNIGHT_CELL.y * .5) * KNIGHT_PIXEL * WORLD_SCALE
	visual.global_transform = Transform3D(basis.scaled_local(Vector3.ONE * WORLD_SCALE),
		feet + basis.y * foot_offset)


static func _attack_frame(progress: float) -> int:
	# The first follow-through pose meets the existing projectile release cue.
	if progress < KnightArt.RELEASE:
		return clampi(floori(progress / KnightArt.RELEASE * KNIGHT_RELEASE_FRAME), 0, KNIGHT_RELEASE_FRAME - 1)
	var follow_through := inverse_lerp(KnightArt.RELEASE, 1.0, progress)
	return mini(KNIGHT_RELEASE_FRAME + floori(follow_through * (KNIGHT_ATTACK_FRAMES - KNIGHT_RELEASE_FRAME)),
		KNIGHT_ATTACK_FRAMES - 1)


func _project_blade_tip(feet: Vector3, frame: int) -> Vector2:
	var tip: Vector2 = ATTACK_TIPS[frame] - KNIGHT_FEET
	var basis := _camera.global_basis.orthonormalized()
	return _project_world(feet + (basis.x * tip.x - basis.y * tip.y) * KNIGHT_PIXEL * WORLD_SCALE)


func _paint_ground() -> void:
	if settings.is_empty():
		return
	_paint_edges(_ground)
	for cue: Dictionary in cues:
		if cue.get("announced", false):
			_paint_ink_cue(_ground, cue)
	_paint_projectile_shadows(_ground)
	_paint_shadow(_ground, knight.position, Vector2(29, 18), Color("#070d19ce"))
	var enemy_opacity := 1.0 - smoothstep(.1, .7, defeat_progress)
	_paint_shadow(_ground, _enemy_feet(), Vector2(51, 24), Color(.068, .025, .09, .69 * enemy_opacity))


func _paint_creature() -> void:
	if settings.is_empty():
		return
	_creature_art.draw_set_transform(CREATURE_FEET - _enemy_feet())
	_paint_inkling(_creature_art, _next_attack())


func _paint_air() -> void:
	if settings.is_empty():
		return
	for bullet: Dictionary in bullets:
		var point: Vector2 = bullet["position"]
		var velocity: Vector2 = bullet["velocity"]
		var world := village.to_global(_local_at(point) + Vector3.UP * .32)
		var screen := _project_world(world)
		var direction := Vector2.DOWN if velocity.is_zero_approx() else velocity.normalized()
		var projected := screen.direction_to(_project(point + direction * 25.0, .32))
		var size_per_pixel := _screen_scale(world)
		var placement := Transform2D(direction.angle_to(projected), Vector2.ONE * size_per_pixel, 0, screen)
		placement.origin -= placement.basis_xform(point)
		_air.draw_set_transform_matrix(placement)
		_paint_ink(_air, bullet)
	if spell_progress >= 0.0:
		var size_per_pixel := _screen_scale(village.hero.global_position)
		var feet := village.hero.global_position
		var tip := _project_blade_tip(feet, mini(_attack_frame(spell_progress), KNIGHT_RELEASE_FRAME))
		var source := _project_blade_tip(feet, KNIGHT_RELEASE_FRAME)
		var target := _project(_enemy_feet(), .67)
		_air.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * size_per_pixel)
		_paint_spell(_air, source / size_per_pixel, target / size_per_pixel, tip / size_per_pixel,
			_project(knight.position, 0) / size_per_pixel, _project(_enemy_feet(), 0) / size_per_pixel)


func _local_at(point: Vector2) -> Vector3:
	var offset := (point - bounds.get_center()) * GROUND_SCALE
	return GROUND_CENTER + Vector3(offset.x, 0, offset.y)


func _project(point: Vector2, height: float) -> Vector2:
	return _project_world(village.to_global(_local_at(point) + Vector3.UP * height))


func _project_world(point: Vector3) -> Vector2:
	return _camera.unproject_position(point) * Vector2(VIEW_SIZE) / Vector2(_world_view.size)


func _screen_scale(world: Vector3) -> float:
	var shift := _camera.global_basis.x.normalized() * GROUND_SCALE.x * WORLD_SCALE * 24.0
	return maxf(.2, _project_world(world).distance_to(_project_world(world + shift)) / 24.0)
