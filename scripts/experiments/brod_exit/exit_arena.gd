extends "res://scripts/battle_lab/inkling_arena.gd"

const Framing := preload("res://scripts/experiments/arena_framing.gd")
const RenderResolution := preload("res://scripts/experiments/render_resolution.gd")
const KnightFrames := preload("res://scripts/experiments/diorama/knight_frames.gd")
const KnightMaterial := preload("res://scripts/experiments/knight_lighting/knight_material.gd")
const KNIGHT_EDGE := preload("res://scripts/experiments/klyaksa_diorama/lake_knight_light.gdshader")
const InkMaterial := preload("res://scripts/experiments/klyaksa_diorama/ink_material.gd")
const INKLING_RELIEF := preload("res://assets/battle_lab/fighters/blot/front_relief.res")
const Profile := preload("res://scripts/experiments/diorama/diorama_profile.gd")
const CORRUPTION := preload("res://scripts/experiments/brod_exit/corruption.gd")
const PUDDLE := preload("res://scripts/experiments/brod_exit/street_puddle.gdshader")
const CONTACT := preload("res://scripts/experiments/brod_exit/foot_contact.gdshader")
const Settlement := preload("res://scripts/experiments/brod_exit/settlement_settings.gd")
const Scenery := preload("res://scripts/experiments/brod_exit/exit_scenery.gd")
const FOCUS := preload("res://scripts/experiments/brod_exit/street_atmosphere.gdshader")
const GRADE := preload("res://scripts/experiments/diorama/diorama_grade.gdshader")
const Walk := preload("res://scripts/exploration_walk/brod_walk.gd")
const VILLAGE := preload("res://scenes/exploration/TikhiyBrodWalk.tscn")
const VIEW_SIZE := Vector2i(1024, 576)
const WORLD_SCALE := 1.30
const GROUND_HEIGHT := .16
const KNIGHT_PIXEL := .016
const PUDDLE_HEIGHT := .138
const GROUND_SCALE := Vector2(.011, .021)
const CREATURE_FEET := Vector2(128, 143)
const GROUND_CENTER := Vector3(.28, 0, Walk.EXIT_Z)
const DEMO_TIME := 1.65
const DEMO_RELEASE := .53

var village: Walk
var _world_view: SubViewport
var _render_scale := 1.0
var _ground_view: SubViewport
var _ground: Node2D
var _field: MeshInstance3D
var _air: Node2D
var _creature: Sprite3D
var _creature_art: Node2D
var _camera: Camera3D
var _scenery: Scenery
var _corruption: CORRUPTION
var _foot_contact: MeshInstance3D
var _shadow_proxy: Node3D
var opening_attack := -1.0
var _recent_step := Vector2.ZERO
var _step_distance := 0.0
var _ink_stains := PackedVector4Array()
var _puddle_views: Array[Dictionary] = []
var _knight_texture := AtlasTexture.new()
var _knight_material: ShaderMaterial
var _walk_time := 0.0
var _idle_time := 0.0


func _ready() -> void:
	_world_view = SubViewport.new()
	_fit_render_target()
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
	_corruption = CORRUPTION.new()
	village.add_child(_corruption)
	_corruption.build(village.get_node("Village/Buildings"))
	village._make_puddle([.45, -21.9, 3.2, 1.85, false])
	village._make_puddle([-2.8, -20.3, 2.8, 1.65, false])
	var puddle_nodes := village.get_node("Puddles")
	for index: int in puddle_nodes.get_child_count():
		var puddle := puddle_nodes.get_child(index) as MeshInstance3D
		if absf(puddle.position.z - GROUND_CENTER.z) < 6.0:
			puddle.position.y = PUDDLE_HEIGHT
		var data := village._waters[index]
		var material: ShaderMaterial = data["material"]
		var ink: bool = material.get_shader_parameter("ink")
		material.shader = PUDDLE
		material.set_shader_parameter("reflection_view", village.reflection_view.get_texture())
		material.set_shader_parameter("seed", index * 2.39)
		material.set_shader_parameter("ink", ink)
		_puddle_views.append(data)
	_ink_stains.resize(4)
	_build_knight_shadow()
	_knight_texture.atlas = KnightStyle.texture(KnightFrames.ATLAS)
	_knight_texture.region = KnightFrames.region(2, false, 0.0, -1.0)
	_knight_texture.filter_clip = true
	village.hero.visual.texture = _knight_texture
	village.hero.visual.pixel_size = KNIGHT_PIXEL
	village.hero.visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	village.hero.visual.shaded = false
	village.hero.visual.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	if _knight_texture.atlas == KnightFrames.ATLAS:
		_knight_material = KnightMaterial.make(_knight_texture, KnightMaterial.LAKE_RELIEF)
	else:
		_knight_material = ShaderMaterial.new()
		_knight_material.shader = KNIGHT_EDGE
		_knight_material.set_shader_parameter("frames", _knight_texture.atlas)
		_knight_material.set_shader_parameter("texel", Vector2.ONE / _knight_texture.atlas.get_size())
	village.hero.visual.material_override = _knight_material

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
	get_window().size_changed.connect(_fit_render_target)


func _build_knight_shadow() -> void:
	# A stable volume avoids swinging the whole shadow with animation/sprite facing.
	_shadow_proxy = Node3D.new()
	village.add_child(_shadow_proxy)
	var body := CapsuleMesh.new()
	body.radial_segments = 8
	body.rings = 2
	body.height = 1.27
	body.radius = .29
	_add_shadow_caster(body, .77)
	var helmet := SphereMesh.new()
	helmet.radial_segments = 8
	helmet.rings = 3
	helmet.radius = .205
	helmet.height = .41
	_add_shadow_caster(helmet, 1.54)
	_foot_contact = MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(1.05, .72)
	_foot_contact.mesh = disc
	_foot_contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = CONTACT
	material.set_shader_parameter("opacity", .7)
	_foot_contact.material_override = material
	village.add_child(_foot_contact)


func _add_shadow_caster(volume: Mesh, height: float) -> void:
	var caster := MeshInstance3D.new()
	caster.mesh = volume
	caster.position.y = height
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_shadow_proxy.add_child(caster)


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
	var finish := ShaderMaterial.new()
	finish.shader = InkMaterial.FINISH
	finish.set_shader_parameter("actor_texel", Vector2.ONE / InklingArt.ATLAS.get_size())
	finish.set_shader_parameter("relief_map", INKLING_RELIEF)
	_creature_art.material = finish
	_creature_art.draw.connect(_paint_creature)
	portrait.add_child(_creature_art)
	_creature = Sprite3D.new()
	_creature.texture = portrait.get_texture()
	_creature.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_creature.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_creature.pixel_size = .016
	_creature.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_creature.set_layer_mask_value(2, true)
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
	_step_distance = 0.0
	_recent_step = Vector2(_local_at(knight.position).x, _local_at(knight.position).z)
	village.hero.facing = 2
	_creature.position = _local_at(_enemy_feet()) + Vector3.UP * ((CREATURE_FEET.y - 96.0) * _creature.pixel_size)


func apply_view_settings(values: Dictionary) -> float:
	values = Settlement.DEFAULTS.merged(values, true)
	var quality := int(values["quality"])
	_render_scale = float(values["render_scale"]) * .01
	_fit_render_target()
	_world_view.positional_shadow_atlas_size = [512, 1024, 2048][int(values["shadows"])]
	village.reflection_view.size = [Vector2i(224, 126), Vector2i(320, 180),
		Vector2i(448, 252), Vector2i(512, 288)][quality]
	village.reflection_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if float(values["reflections"]) > 0 else SubViewport.UPDATE_DISABLED
	var focus := village.atmosphere
	Profile.apply_optics(focus, village.grade, values)
	focus.set_shader_parameter("lake_air", true)
	focus.set_shader_parameter("lateral_blur", .63)
	var cold := float(values["cold"]) * .01
	_knight_material.set_shader_parameter("moon_light", cold)
	if _knight_material.shader == KnightMaterial.SHADER:
		_knight_material.set_shader_parameter("rim_light", .72 + cold * .38)
		_knight_material.set_shader_parameter("metal_highlights", 1.0 + cold * .22)
	_scenery.configure(values)
	_corruption.configure(values)
	_scenery.stone_material.set_shader_parameter("corruption_count", _corruption.patch_count)
	_scenery.stone_material.set_shader_parameter("corruption_centers", _corruption.world_centers)
	village.grade.set_shader_parameter("vignette", values["vignette"] * .01)
	var atmospheric := {
		"moon_direction": _scenery.moon.global_basis.z,
		"moon_color": (_scenery.moon.light_color * minf(cold, 1.5)),
		"lantern_position": _scenery.lantern.global_position,
		"lamp_color": values["lantern_color"],
		"ground_fog": values["ground_fog"], "fog_color": values["fog_color"],
		"fog_height": values["fog_height"], "fog_reach": values["fog_reach"],
		"fog_speed": values["fog_speed"] * .01,
		"rays": values["rays"] and cold > 0.0, "ray_count": 2 if quality == 0 else 3,
		"ray_intensity": values["ray_light"] * .01, "ray_width": values["ray_width"] * .01,
		"ray_density": values["ray_density"] * .01, "ray_scatter": values["ray_scatter"] * .01,
		"corruption_strength": values["corruption_light"] * .01 if values["corruption"] else 0.0,
		"corruption_range": values["corruption_range"], "corruption_count": _corruption.patch_count,
		"corruption_centers": _corruption.world_centers,
	}
	for uniform: String in atmospheric:
		focus.set_shader_parameter(uniform, atmospheric[uniform])
	for puddle: Dictionary in _puddle_views:
		var material: ShaderMaterial = puddle["material"]
		material.set_shader_parameter("lantern_position", _scenery.lantern.global_position)
		material.set_shader_parameter("reflection_strength", values["reflections"] * .01)
		material.set_shader_parameter("lantern_color", values["lantern_color"])
		material.set_shader_parameter("lantern_range", values["lantern_range"] * WORLD_SCALE)
		material.set_shader_parameter("moon_direction", _scenery.moon.global_basis.z)
		material.set_shader_parameter("moon_color", _scenery.moon.light_color * cold)
		material.set_shader_parameter("ink_range", values["ink_range"] * WORLD_SCALE)
		material.set_shader_parameter("glints", values["glints"] * .01)
		material.set_shader_parameter("distortion", values["distortion"] * .01)
	return apply_camera_pose(values)


func _fit_render_target() -> void:
	if not is_inside_tree():
		return
	_world_view.size = RenderResolution.fit(get_window().size, _render_scale)


func apply_camera_pose(values: Dictionary) -> float:
	var center := village.to_global(GROUND_CENTER)
	var anchor := center + Vector3(0, values["height"], -.20)
	var corners := PackedVector3Array()
	var full_field := bounds.grow(-knight.radius)
	for x: float in [full_field.position.x, full_field.end.x]:
		for z: float in [full_field.position.y, full_field.end.y]:
			corners.append(village.to_global(_local_at(Vector2(x, z))))
	var fov := Framing.apply(_camera, values, anchor, corners)
	Framing.focus_on_field(village.atmosphere, _camera, corners, center + Vector3.UP * .84,
		deg_to_rad(values["focus_tilt"]), 3.17)
	var side_limits := Vector2.ZERO
	for corner: Vector3 in corners:
		var side := _camera.global_basis.x.dot(corner - center)
		side_limits = Vector2(minf(side_limits.x, side), maxf(side_limits.y, side))
	village.atmosphere.set_shader_parameter("field_sides", side_limits + Vector2(-1.30, 1.30))
	village.align_water_reflection(anchor)
	village.reflection_camera.position.y += PUDDLE_HEIGHT * WORLD_SCALE * 2.0
	return fov


func _process(delta: float) -> void:
	super._process(delta)
	scale = Vector2.ONE
	if not is_visible_in_tree() or settings.is_empty():
		return
	var count := mini(puddles.size(), _ink_stains.size())
	_ink_stains.fill(Vector4.ZERO)
	for i: int in count:
		var puddle := puddles[puddles.size() - 1 - i]
		var at := village.to_global(_local_at(puddle["position"]))
		_ink_stains[i] = Vector4(at.x, 0, at.z, clampf(float(puddle["time"]) / settings["puddle_duration"], 0, 1))
	var attack_strength := maxf(release, _demo_release())
	_scenery.animate(_local_at(_enemy_feet()), 1.0 - smoothstep(.10, .72, defeat_progress),
		attack_strength, _clock, _ink_stains)
	village.atmosphere.set_shader_parameter("monster_position", _scenery.ink.global_position)
	village.atmosphere.set_shader_parameter("monster_light", _scenery.ink.light_energy)
	village.atmosphere.set_shader_parameter("lantern_strength", _scenery.lantern.light_energy * .16)
	_animate_puddles(delta)
	_animate_knight(delta)
	_creature_art.queue_redraw()
	_ground.queue_redraw()
	_air.queue_redraw()


func _draw() -> void:
	pass


func face_enemy() -> void:
	walk = Vector2.ZERO
	_walk_time = 0.0
	_idle_time = 0.0
	village.hero.facing = 2
	_animate_knight(0.0)


func _animate_puddles(delta: float) -> void:
	var local := _local_at(knight.position)
	var step := Vector2(local.x, local.z)
	_step_distance += step.distance_to(_recent_step)
	_recent_step = step
	var footfall := _step_distance > .34
	if footfall:
		_step_distance = 0.0
	for puddle: Dictionary in _puddle_views:
		var material: ShaderMaterial = puddle["material"]
		var age := minf(1.0, float(puddle["age"]) + delta * .98)
		var uv: Vector2 = (step - puddle["center"]) / puddle["size"]
		if footfall and uv.length() < .46:
			age = 0.0
			material.set_shader_parameter("step_uv", uv + Vector2.ONE * .5)
		puddle["age"] = age
		material.set_shader_parameter("step_age", age)
		material.set_shader_parameter("ink_position", _scenery.ink.global_position)
		material.set_shader_parameter("magic", _scenery.ink.light_energy * .62)
		material.set_shader_parameter("lantern_energy", _scenery.lantern.light_energy * .34)
		material.set_shader_parameter("stains", _ink_stains)


func _animate_knight(delta: float) -> void:
	var hero := village.hero
	hero.position = _local_at(knight.position)
	_shadow_proxy.position = hero.position
	_foot_contact.position = hero.position + Vector3.UP * .157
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
	_knight_texture.region = KnightFrames.region(hero.facing, moving,
		_walk_time if moving else _idle_time, spell_progress)
	var charge := maxf(0.0, sin(spell_progress * PI)) if spell_progress >= 0.0 else 0.0
	KnightFrames.place(hero.visual, _camera, hero.global_position, WORLD_SCALE)
	var to_lamp := _scenery.lantern.global_position - hero.global_position
	var lamp_falloff := 1.0 - smoothstep(.4, _scenery.lantern.omni_range * WORLD_SCALE, to_lamp.length())
	var warm := lamp_falloff * _scenery.lantern.light_energy * .10
	var pigment := Color("#eff3ff").lerp(Color("#ffd588"), charge * .67).lerp(Color("#f68abe"), hurt * .76)
	if knight.invulnerability > 0.0 and floori(knight.invulnerability * 16.0) % 2 == 0:
		pigment.a = .56
	var toward_ink := _scenery.ink.global_position - hero.global_position
	var camera_basis := _camera.global_basis
	var local_moon := camera_basis.inverse() * _scenery.moon.global_basis.z
	var moon_key := Vector3(local_moon.x, maxf(.21, local_moon.y), .49).normalized()
	var warm_side := Vector2(to_lamp.dot(camera_basis.x), -to_lamp.dot(camera_basis.y)).normalized()
	var ink_side := Vector2(toward_ink.dot(camera_basis.x), -toward_ink.dot(camera_basis.y)).normalized()
	KnightMaterial.set_frame(_knight_material, _knight_texture)
	_knight_material.set_shader_parameter("tint", pigment)
	_knight_material.set_shader_parameter("ink_side", ink_side)
	_knight_material.set_shader_parameter("ink_light", (1.0 - smoothstep(.4,
		_scenery.ink.omni_range * WORLD_SCALE, toward_ink.length())) * _scenery.ink.light_energy * .27)
	_knight_material.set_shader_parameter("key_direction", moon_key)
	_knight_material.set_shader_parameter("warm_side", warm_side)
	_knight_material.set_shader_parameter("warm_color", _scenery.lantern.light_color)
	_knight_material.set_shader_parameter("lantern_warmth", warm)


func _paint_ground() -> void:
	if settings.is_empty():
		return
	_paint_edges(_ground)
	for cue: Dictionary in cues:
		if cue.get("announced", false):
			_paint_ink_cue(_ground, cue)
	_paint_projectile_shadows(_ground)
	for i: int in 6:
		_paint_shadow(_ground, _enemy_feet() + Vector2(0, 2), Vector2(48, 20) * (1.0 - i * .12),
			Color(.036, .015, .057, .12 * (1.0 - defeat_progress)))


func _paint_creature() -> void:
	if settings.is_empty():
		return
	_creature_art.draw_set_transform(CREATURE_FEET - _enemy_feet())
	if opening_attack < 0.0:
		_paint_inkling(_creature_art, _next_attack())
	else:
		var windup := smoothstep(.05, DEMO_RELEASE, opening_attack) if opening_attack < DEMO_RELEASE else 0.0
		var attack_age := (opening_attack - DEMO_RELEASE) * DEMO_TIME if opening_attack >= DEMO_RELEASE else INF
		InklingArt.draw(_creature_art, _enemy_feet() + Vector2(0, 8), _clock,
			windup, _demo_release(), 0.0, 1.0, attack_age)


func _demo_release() -> float:
	return smoothstep(.48, .54, opening_attack) * (1.0 - smoothstep(.56, .93, opening_attack))


func _paint_air() -> void:
	for bullet: Dictionary in bullets:
		_paint_projected_ink(bullet)
	if opening_attack > DEMO_RELEASE and opening_attack < .87:
		var start := _enemy_feet() + Vector2(-4, 20)
		var end := _enemy_feet() + Vector2(-88, 186)
		_paint_projected_ink({"position": start.lerp(end, inverse_lerp(DEMO_RELEASE, .87, opening_attack)),
			"velocity": end - start, "radius": 9.0})
	if spell_progress >= 0.0:
		var size_per_pixel := _screen_scale(village.hero.global_position)
		var feet := village.hero.global_position
		var tip := _project_world(KnightFrames.blade_tip(_camera, feet, KNIGHT_PIXEL * WORLD_SCALE, spell_progress))
		var source := _project_world(KnightFrames.blade_tip(_camera, feet, KNIGHT_PIXEL * WORLD_SCALE, KnightFrames.RELEASE))
		var target := _project(_enemy_feet(), .67)
		_air.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * size_per_pixel)
		_paint_spell(_air, source / size_per_pixel, target / size_per_pixel, tip / size_per_pixel,
			_project(knight.position, 0) / size_per_pixel, _project(_enemy_feet(), 0) / size_per_pixel)


func _paint_projected_ink(bullet: Dictionary) -> void:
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
