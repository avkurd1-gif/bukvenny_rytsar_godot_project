extends Node3D

const KnightStyle := preload("res://scripts/battle_lab/knight_style.gd")
const SwordPose := preload("res://scripts/experiments/diorama/sword_pose.gd")
const KnightFrames := preload("res://scripts/experiments/diorama/knight_frames.gd")
const Framing := preload("res://scripts/experiments/arena_framing.gd")
const Arena := preload("res://scripts/battle_lab/klyaksa_arena.gd")
const ATLAS := preload("res://assets/battle_lab/fighters/knight/diorama.png")
const KNIGHT_FRAME := 64
const KNIGHT_GROUND_LINE := 60.0
const CLASSIC_PIXEL := .046
const MINIATURE_PIXEL := .0183
const GROUND_SCALE := .023
const INK_CONTACT := preload("res://scripts/experiments/klyaksa_diorama/ink_contact.gdshader")
const Miniature := preload("res://scripts/experiments/klyaksa_diorama/lake_miniature.gd")
const InkMaterial := preload("res://scripts/experiments/klyaksa_diorama/ink_material.gd")

@onready var camera: Camera3D = $Camera
@onready var knight: Sprite3D = $Knight
@onready var klyaksa: Sprite3D = $Klyaksa
@onready var actor = $Klyaksa/SpriteViewport/Actor
@onready var effects = $Effects
@onready var focus: ShaderMaterial = $Camera/DepthAtmosphere.material_override
@onready var grade: ShaderMaterial = $Grade/Color.material
@onready var water: ShaderMaterial = $Water.material_override

var _knight_frame := AtlasTexture.new()
var _sword := SwordPose.new()
var _facing := 2
var _step_time := 0.0
var _idle_time := 0.0
var _contact: MeshInstance3D
var _contact_material: ShaderMaterial
var _miniature: Miniature


func _ready() -> void:
	camera.look_at(Vector3(0, 1.2, -1.45))
	_knight_frame.atlas = KnightStyle.texture(ATLAS)
	_knight_frame.filter_clip = true
	knight.texture = _knight_frame
	klyaksa.texture = $Klyaksa/SpriteViewport.get_texture()
	_make_contact_shadow()


func _make_contact_shadow() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(klyaksa.texture.get_width() * klyaksa.pixel_size, 1.47)
	_contact_material = ShaderMaterial.new()
	_contact_material.shader = INK_CONTACT
	_contact_material.render_priority = -35
	_contact_material.set_shader_parameter("actor", klyaksa.texture)
	_contact = MeshInstance3D.new()
	_contact.mesh = plane
	_contact.material_override = _contact_material
	_contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_contact.position = Vector3(klyaksa.position.x, .018, klyaksa.position.z)
	add_child(_contact)


func to_water(point: Vector2, bounds: Rect2) -> Vector3:
	var centered := (point - bounds.get_center()) * GROUND_SCALE
	return Vector3(centered.x, 0, centered.y)


func enable_miniature(standing_atlas: Texture2D = null, use_painted_material := true) -> void:
	actor.idle_pulse = false
	if use_painted_material:
		actor.animated_idle = true
		actor.animated_attack = true
		actor.material = InkMaterial.make()
	_knight_frame.atlas = standing_atlas if standing_atlas != null else KnightStyle.texture(KnightFrames.ATLAS)
	_knight_frame.region = KnightFrames.region(_facing, false, 0.0, -1.0)
	knight.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	knight.pixel_size = MINIATURE_PIXEL
	_miniature = Miniature.new()
	add_child(_miniature)
	_miniature.build(self, focus, grade, water, use_painted_material and _knight_frame.atlas == KnightFrames.ATLAS)


func apply_view_settings(settings: Dictionary, bounds: Rect2, margin: float) -> float:
	if _miniature == null:
		focus.set_shader_parameter("fog_density", settings["fog"] * .01)
		grade.set_shader_parameter("brightness", settings["brightness"] * .01)
		grade.set_shader_parameter("saturation", settings["saturation"] * .01)
	else:
		_miniature.apply(settings)
	return apply_camera_pose(settings, bounds, margin)


func apply_camera_pose(settings: Dictionary, bounds: Rect2, margin: float) -> float:
	var anchor := Vector3(0, settings["height"], -1.45)
	var corners := PackedVector3Array()
	var field := bounds.grow(-margin)
	for x: float in [field.position.x, field.end.x]:
		for z: float in [field.position.y, field.end.y]:
			corners.append(to_water(Vector2(x, z), bounds))
	var fov := Framing.apply(camera, settings, anchor, corners)
	if _miniature != null:
		corners.append(Vector3(klyaksa.position.x, 0, klyaksa.position.z))
		_miniature.focus_camera(camera, corners, deg_to_rad(settings["focus_tilt"]))
	return fov


func sync(arena: Arena, delta: float) -> void:
	var feet := to_water(arena.knight.position, arena.bounds)
	if _miniature == null:
		knight.position = feet + Vector3.UP * ((KNIGHT_GROUND_LINE - KNIGHT_FRAME * .5) * CLASSIC_PIXEL)
		focus.set_shader_parameter("focus_position", feet)
	else:
		KnightFrames.place(knight, camera, feet)
	_animate_knight(arena, delta)
	actor.clock = arena._clock
	actor.flare = arena.flare
	actor.defeat = arena.defeat_progress
	_contact.visible = actor.defeat < .86
	var contact_strength := 1.0 - smoothstep(.08, .86, arena.defeat_progress)
	_contact_material.set_shader_parameter("strength", contact_strength)
	if _miniature == null:
		water.set_shader_parameter("ink_presence", contact_strength)
	else:
		_miniature.sync_actors(knight, camera, feet, delta)
	actor.attack_age = INF
	actor.attack_lead = Arena.Art.WINDUP_TIME
	actor.attack_duration = Arena.Art.RECOVERY_TIME
	if not arena.hazards.areas.is_empty():
		var impact: Dictionary = arena.hazards.areas.back()
		actor.attack_age = arena.elapsed - float(impact["start"])
		if actor.animated_attack:
			actor.attack_duration = maxf(.001, float(impact["end"]) - float(impact["start"]))
	var warning := arena._next_attack()
	if actor.attack_age >= actor.attack_duration and not warning.is_empty():
		actor.attack_age = arena.elapsed - float(warning["at"])
		if actor.animated_attack:
			actor.attack_lead = maxf(.001, arena._warning_time(warning))
	actor.advance_idle(delta)
	actor.queue_redraw()
	effects.animate(self, arena, feet, warning, GROUND_SCALE, _miniature != null)


func sword_release_progress() -> float:
	return .33 if _miniature == null else KnightFrames.RELEASE


func sword_tip_at(feet: Vector3, progress: float) -> Vector3:
	if _miniature == null:
		return _sword.tip_at(feet, camera, CLASSIC_PIXEL, SwordPose.RELEASE)
	return KnightFrames.blade_tip(camera, feet, MINIATURE_PIXEL, progress)


func face_enemy() -> void:
	_facing = 2
	_idle_time = 0.0


func _animate_knight(arena: Arena, delta: float) -> void:
	var moving := arena.walk.length_squared() > .01
	if arena.spell_progress >= 0.0:
		_facing = 2
	elif moving:
		var direction := arena.walk
		if absf(direction.x) >= absf(direction.y):
			_facing = 3 if direction.x > 0 else 1
		else:
			_facing = 0 if direction.y > 0 else 2
	if moving:
		_step_time += delta
		_idle_time = 0.0
	else:
		_step_time = 0.0
		_idle_time += delta
	if _miniature == null:
		var frame := floori(_step_time * 17.0 if moving else _idle_time * 5.88) % 13
		var row := _facing if moving else _facing + 4
		_knight_frame.region = Rect2(frame * KNIGHT_FRAME, row * KNIGHT_FRAME, KNIGHT_FRAME, KNIGHT_FRAME)
		_sword.apply(knight, _knight_frame, CLASSIC_PIXEL, (KNIGHT_GROUND_LINE - KNIGHT_FRAME * .5) * CLASSIC_PIXEL,
			arena.spell_progress)
	else:
		_knight_frame.region = KnightFrames.region(_facing, moving, _step_time if moving else _idle_time,
			arena.spell_progress)
	var charge := maxf(0.0, sin(arena.spell_progress * PI)) if arena.spell_progress >= 0.0 else 0.0
	knight.modulate = Color("#dce8ff").lerp(Color("#ffd588"), charge * .67).lerp(Color("#f68abe"), arena.hurt * .76)
