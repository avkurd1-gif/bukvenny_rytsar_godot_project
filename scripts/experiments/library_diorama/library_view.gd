extends RefCounted

const Hall := preload("res://scripts/experiments/library_diorama/library_hall.gd")
const Profile := preload("res://scripts/experiments/diorama/diorama_profile.gd")
const Framing := preload("res://scripts/experiments/arena_framing.gd")
const RenderResolution := preload("res://scripts/experiments/render_resolution.gd")
const Frames := preload("res://scripts/experiments/diorama/knight_frames.gd")
const KnightMaterial := preload("res://scripts/experiments/knight_lighting/knight_material.gd")
const FOCUS := preload("res://scripts/experiments/library_diorama/library_optics.gdshader")
const GRADE := preload("res://scripts/experiments/diorama/diorama_grade.gdshader")
const CONTACT := preload("res://scripts/experiments/brod_exit/foot_contact.gdshader")
const SCREEN := Vector2i(1024, 576)
const GROUND_SCALE := Vector2(.0208, .0436)
const KNIGHT_PIXEL := .019

var bounds: Rect2
var hall: Hall
var camera := Camera3D.new()
var _world := SubViewport.new()
var _render_scale := 1.0
var _ground_view := SubViewport.new()
var _field := MeshInstance3D.new()
var _ground := Node2D.new()
var _air := Node2D.new()
var _hero := Sprite3D.new()
var _hero_frame := AtlasTexture.new()
var _hero_material: ShaderMaterial
var _focus := ShaderMaterial.new()
var _grade := ShaderMaterial.new()
var _hero_contact: MeshInstance3D
var _facing := 2
var _step := 0.0
var _idle := 0.0


func attach(owner: Control, scene_hall: Hall, paint_ground: Callable, paint_air: Callable) -> void:
	hall = scene_hall
	_world.own_world_3d = true
	_world.gui_disable_input = true
	_world.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	owner.add_child(_world)
	_world.add_child(hall)
	camera.current = true
	camera.near = .18
	camera.far = 85.0
	_world.add_child(camera)
	var optics := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	optics.mesh = quad
	optics.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	optics.extra_cull_margin = 90.0
	_focus.shader = FOCUS
	_focus.render_priority = -100
	optics.material_override = _focus
	camera.add_child(optics)

	var grade_layer := CanvasLayer.new()
	grade_layer.layer = 1
	_world.add_child(grade_layer)
	var filter := ColorRect.new()
	filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grade.shader = GRADE
	filter.material = _grade
	grade_layer.add_child(filter)
	var display := TextureRect.new()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	display.texture = _world.get_texture()
	owner.add_child(display)
	_air.draw.connect(paint_air)
	owner.add_child(_air)
	_build_ground(owner, paint_ground)
	_build_knight()
	owner.get_window().size_changed.connect(_fit_render_target)
	_fit_render_target()


func _build_ground(owner: Control, paint_ground: Callable) -> void:
	_ground_view.transparent_bg = true
	_ground_view.gui_disable_input = true
	_ground_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	owner.add_child(_ground_view)
	_ground.draw.connect(paint_ground)
	_ground_view.add_child(_ground)
	var material := StandardMaterial3D.new()
	material.albedo_texture = _ground_view.get_texture()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.render_priority = 2
	_field.mesh = PlaneMesh.new()
	_field.material_override = material
	_field.position.y = .033
	_field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(_field)


func _build_knight() -> void:
	_hero_frame.atlas = Frames.ATLAS
	_hero_frame.region = Frames.region(2, false, 0.0, -1.0)
	_hero_frame.filter_clip = true
	setup_sprite(_hero, _hero_frame, KNIGHT_PIXEL)
	hall.floor_material.set_shader_parameter("knight_art", Frames.ATLAS)
	hall.floor_material.set_shader_parameter("knight_extent", Frames.CELL * KNIGHT_PIXEL)
	hall.floor_material.set_shader_parameter("knight_anchor", Frames.FEET / Frames.CELL)
	_hero_material = KnightMaterial.make(_hero_frame, KnightMaterial.LAKE_RELIEF)
	_hero.material_override = _hero_material
	_hero_contact = make_contact_shadow(Vector2(1.37, .98), .67)


func setup_sprite(sprite: Sprite3D, texture: Texture2D, pixel: float) -> void:
	sprite.texture = texture
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.pixel_size = pixel
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(sprite)


func make_contact_shadow(dimensions: Vector2, opacity: float) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = dimensions
	var material := ShaderMaterial.new()
	material.shader = CONTACT
	material.set_shader_parameter("opacity", opacity)
	var visual := MeshInstance3D.new()
	visual.mesh = plane
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(visual)
	return visual


func reset(field: Rect2) -> void:
	bounds = field
	_ground_view.size = Vector2i(bounds.size)
	var plane := _field.mesh as PlaneMesh
	plane.size = bounds.size * GROUND_SCALE
	_facing = 2
	_step = 0.0
	_idle = 0.0


func set_opening_render(enabled: bool) -> void:
	_world.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_WHEN_VISIBLE


func face_enemy() -> void:
	_facing = 2
	_idle = 0.0


func to_world(point: Vector2) -> Vector3:
	var at := (point - bounds.get_center()) * GROUND_SCALE
	return Vector3(at.x, 0.0, at.y)


func apply_view(values: Dictionary) -> void:
	_render_scale = float(values["render_scale"]) * .01
	_fit_render_target()
	Profile.apply_optics(_focus, _grade, values)
	_focus.set_shader_parameter("lateral_blur", .26)
	_focus.set_shader_parameter("lantern_position", Hall.CANDLE_LEFT)
	_focus.set_shader_parameter("lantern_strength", values["warm"] * .0024)
	_grade.set_shader_parameter("vignette", .13)
	hall.configure(values)
	_hero_material.set_shader_parameter("moon_light", values["cold"] * .01)


func _fit_render_target() -> void:
	if not is_instance_valid(_air) or not _air.is_inside_tree():
		return
	_world.size = RenderResolution.fit(_air.get_window().size, _render_scale)


func apply_camera_pose(values: Dictionary, radius: float, enemy_feet: Vector2, center_x := 0.0) -> float:
	var field := bounds.grow(-radius)
	var corners := PackedVector3Array()
	for x: float in [field.position.x, field.end.x]:
		for z: float in [field.position.y, field.end.y]:
			corners.append(to_world(Vector2(x, z)))
	var fov := Framing.apply(camera, values, Vector3(center_x, values["height"], -.82), corners)
	corners.append(to_world(enemy_feet))
	Framing.focus_on_field(_focus, camera, corners, Vector3(center_x, .92, -.52),
		deg_to_rad(values["focus_tilt"]), 4.12)
	_focus.set_shader_parameter("field_sides", Vector2(-7.12, 7.12))
	return fov


func animate_knight(delta: float, feet: Vector3, enemy: Vector3, walk: Vector2,
		spell_progress: float, hurt: float, invulnerability: float) -> void:
	var moving := walk.length_squared() > .01
	if spell_progress >= 0.0:
		_facing = 2
	elif moving:
		if absf(walk.x) > absf(walk.y):
			_facing = 3 if walk.x > 0.0 else 1
		else:
			_facing = 0 if walk.y > 0.0 else 2
	_step = _step + delta if moving else 0.0
	_idle = 0.0 if moving else _idle + delta
	_hero_frame.region = Frames.region(_facing, moving, _step if moving else _idle, spell_progress)
	Frames.place(_hero, camera, feet)
	_hero_contact.position = feet + Vector3.UP * .014
	var floor := hall.floor_material
	var right := camera.global_basis.x
	floor.set_shader_parameter("knight_feet", feet)
	floor.set_shader_parameter("knight_cell", KnightMaterial.frame_rect(_hero_frame))
	floor.set_shader_parameter("actor_right", Vector3(right.x, 0.0, right.z).normalized())
	var charge := maxf(0.0, sin(spell_progress * PI)) if spell_progress >= 0.0 else 0.0
	var tint := Color("#edf0ff").lerp(Color("#ffd37b"), charge * .66).lerp(Color("#f590c5"), hurt * .73)
	if invulnerability > 0.0 and floori(invulnerability * 16.0) % 2 == 0:
		tint.a = .56
	var lamp := Hall.CANDLE_LEFT if feet.x <= 0.0 else Hall.CANDLE_RIGHT
	var lamp_side := camera.global_basis.inverse() * (lamp - feet)
	var ink_side := camera.global_basis.inverse() * (enemy - feet)
	KnightMaterial.set_frame(_hero_material, _hero_frame)
	_hero_material.set_shader_parameter("tint", tint)
	_hero_material.set_shader_parameter("warm_side", Vector2(lamp_side.x, -lamp_side.y).normalized())
	_hero_material.set_shader_parameter("warm_color", Color("#ff9d43"))
	_hero_material.set_shader_parameter("lantern_warmth", (1.0 - smoothstep(1.12, 7.0, lamp_side.length())) * .37)
	_hero_material.set_shader_parameter("ink_side", Vector2(ink_side.x, -ink_side.y).normalized())
	_hero_material.set_shader_parameter("ink_light", (1.0 - smoothstep(1.0, 7.0, ink_side.length())) * .38)


func _project(point: Vector2, height: float) -> Vector2:
	return _project_world(to_world(point) + Vector3.UP * height)


func _project_world(point: Vector3) -> Vector2:
	return camera.unproject_position(point) * Vector2(SCREEN) / Vector2(_world.size)
