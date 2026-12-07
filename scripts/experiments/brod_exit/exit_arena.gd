extends "res://scripts/battle_lab/inkling_arena.gd"

const Framing := preload("res://scripts/experiments/arena_framing.gd")
const Walk := preload("res://scripts/exploration_walk/brod_walk.gd")
const VILLAGE := preload("res://scenes/exploration/TikhiyBrodWalk.tscn")
const VIEW_SIZE := Vector2i(1024, 576)
const WORLD_SCALE := 1.82
const GROUND_SCALE := Vector2(.011, .024)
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
	village.atmosphere.set_shader_parameter("horizon_haze", .43)
	village.atmosphere.set_shader_parameter("blur_scale", .80)
	village.hero.visual.shaded = false
	village.hero.visual.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y

	var display := TextureRect.new()
	display.texture = _world_view.get_texture()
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
	_field.position = GROUND_CENTER + Vector3.UP * .105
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
	_creature.pixel_size = .0125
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


func set_intro_backdrop(on: bool) -> void:
	village.hero.visual.visible = not on
	_creature.visible = not on
	_field.visible = not on


func intro_backdrop() -> Texture2D:
	return _world_view.get_texture()


func apply_view_settings(values: Dictionary) -> float:
	village.atmosphere.set_shader_parameter("fog_density", values["fog"] * .01)
	village.grade.set_shader_parameter("brightness", values["brightness"] * .01)
	village.grade.set_shader_parameter("saturation", values["saturation"] * .01)
	var anchor := village.to_global(GROUND_CENTER) + Vector3(0, values["height"], -.8)
	var field := bounds.grow(-knight.radius)
	var corners := PackedVector3Array()
	for x: float in [field.position.x, field.end.x]:
		for z: float in [field.position.y, field.end.y]:
			corners.append(village.to_global(_local_at(Vector2(x, z))))
	var fov := Framing.apply(_camera, values, anchor, corners)
	village.align_water_reflection(anchor)
	return fov


func _process(delta: float) -> void:
	super._process(delta)
	scale = Vector2.ONE
	if not is_visible_in_tree() or settings.is_empty():
		return
	_animate_knight(delta)
	_creature_art.queue_redraw()
	_ground.queue_redraw()
	_air.queue_redraw()


func _draw() -> void:
	pass


func _animate_knight(delta: float) -> void:
	var hero := village.hero
	hero.position = _local_at(knight.position)
	village.atmosphere.set_shader_parameter("focus_position", hero.global_position)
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
	hero._set_frame(moving, floori(_walk_time * 17.0 if moving else _idle_time * 5.88) % hero.COLUMNS)
	var charge := maxf(0.0, sin(spell_progress * PI)) if spell_progress >= 0.0 else 0.0
	hero.visual.rotation.z = -charge * .09
	var pigment := Color.WHITE.lerp(Color("#ffd588"), charge * .67).lerp(Color("#f68abe"), hurt * .76)
	if knight.invulnerability > 0.0 and floori(knight.invulnerability * 16.0) % 2 == 0:
		pigment.a = .56
	hero.visual.modulate = pigment


func _paint_ground() -> void:
	if settings.is_empty():
		return
	_paint_edges(_ground)
	for cue: Dictionary in cues:
		if cue.get("announced", false):
			_paint_ink_cue(_ground, cue)
	_paint_projectile_shadows(_ground)
	_paint_shadow(_ground, knight.position, Vector2(29, 18), Color("#070d19ce"))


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
		var screen := _camera.unproject_position(world)
		var direction := Vector2.DOWN if velocity.is_zero_approx() else velocity.normalized()
		var projected := screen.direction_to(_project(point + direction * 25.0, .32))
		var size_per_pixel := _screen_scale(world)
		var placement := Transform2D(direction.angle_to(projected), Vector2.ONE * size_per_pixel, 0, screen)
		placement.origin -= placement.basis_xform(point)
		_air.draw_set_transform_matrix(placement)
		_paint_ink(_air, bullet)
	if spell_progress >= 0.0:
		var size_per_pixel := _screen_scale(village.hero.global_position)
		var tip := _project(knight.position + Vector2(24, -13), .88)
		var target := _project(_enemy_feet(), .67)
		_air.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * size_per_pixel)
		_paint_spell(_air, tip / size_per_pixel, target / size_per_pixel, tip / size_per_pixel,
			_project(knight.position, 0) / size_per_pixel, _project(_enemy_feet(), 0) / size_per_pixel)


func _local_at(point: Vector2) -> Vector3:
	var offset := (point - bounds.get_center()) * GROUND_SCALE
	return GROUND_CENTER + Vector3(offset.x, 0, offset.y)


func _project(point: Vector2, height: float) -> Vector2:
	return _camera.unproject_position(village.to_global(_local_at(point) + Vector3.UP * height))


func _screen_scale(world: Vector3) -> float:
	var shift := _camera.global_basis.x.normalized() * GROUND_SCALE.x * WORLD_SCALE * 24.0
	return maxf(.2, _camera.unproject_position(world).distance_to(_camera.unproject_position(world + shift)) / 24.0)
