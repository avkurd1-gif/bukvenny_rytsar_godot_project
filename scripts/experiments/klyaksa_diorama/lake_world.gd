extends Node3D

const Arena := preload("res://scripts/battle_lab/klyaksa_arena.gd")
const ATLAS := preload("res://assets/battle_lab/fighters/knight/diorama.png")
const KNIGHT_FRAME := 64
const KNIGHT_GROUND_LINE := 60.0
const GROUND_SCALE := .023
const INK_CONTACT := preload("res://scripts/experiments/klyaksa_diorama/ink_contact.gdshader")

@onready var camera: Camera3D = $Camera
@onready var knight: Sprite3D = $Knight
@onready var klyaksa: Sprite3D = $Klyaksa
@onready var actor = $Klyaksa/SpriteViewport/Actor
@onready var effects = $Effects
@onready var focus: ShaderMaterial = $Camera/DepthAtmosphere.material_override
@onready var grade: ShaderMaterial = $Grade/Color.material
@onready var water: ShaderMaterial = $Water.material_override

var _knight_frame := AtlasTexture.new()
var _facing := 2
var _step_time := 0.0
var _idle_time := 0.0
var _contact: MeshInstance3D
var _contact_material: ShaderMaterial


func _ready() -> void:
	camera.look_at(Vector3(0, 1.2, -1.45))
	_knight_frame.atlas = ATLAS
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


func apply_view_settings(settings: Dictionary, bounds: Rect2, margin: float) -> float:
	focus.set_shader_parameter("fog_density", settings["fog"] * .01)
	grade.set_shader_parameter("brightness", settings["brightness"] * .01)
	grade.set_shader_parameter("saturation", settings["saturation"] * .01)
	var anchor := Vector3(0, settings["height"], -1.45)
	var pitch := deg_to_rad(settings["pitch"])
	var yaw := deg_to_rad(settings["yaw"])
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	camera.look_at_from_position(anchor + offset * float(settings["distance"]), anchor)
	var aperture := tan(deg_to_rad(settings["fov"] * .5))
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var field := bounds.grow(-margin)
	for x: float in [field.position.x, field.end.x]:
		for z: float in [field.position.y, field.end.y]:
			var feet := to_water(Vector2(x, z), bounds)
			var edge := camera.to_local(feet)
			var limit := absf(edge.x) + .54
			aperture = maxf(aperture, limit / (-edge.z * aspect * .985))
			aperture = maxf(aperture, absf(edge.y) / (-edge.z * .88))
	camera.fov = rad_to_deg(2.0 * atan(aperture))
	return camera.fov


func sync(arena: Arena, delta: float) -> void:
	var feet := to_water(arena.knight.position, arena.bounds)
	knight.position = feet + Vector3.UP * ((KNIGHT_GROUND_LINE - KNIGHT_FRAME * .5) * knight.pixel_size)
	focus.set_shader_parameter("focus_position", feet)
	_animate_knight(arena, delta)
	actor.clock = arena._clock
	actor.flare = arena.flare
	actor.defeat = arena.defeat_progress
	_contact.visible = actor.defeat < .86
	var ink_presence := 1.0 - smoothstep(.08, .86, arena.defeat_progress)
	_contact_material.set_shader_parameter("strength", ink_presence)
	water.set_shader_parameter("ink_presence", ink_presence)
	actor.attack_age = INF
	if not arena.hazards.areas.is_empty():
		actor.attack_age = arena.elapsed - float(arena.hazards.areas.back()["start"])
	var warning := arena._next_attack()
	if actor.attack_age >= Arena.Art.RECOVERY_TIME and not warning.is_empty():
		actor.attack_age = arena.elapsed - float(warning["at"])
	actor.queue_redraw()
	effects.animate(self, arena, feet, warning, GROUND_SCALE)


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
	var frame := floori(_step_time * 17.0 if moving else _idle_time * 5.88) % 13
	var row := _facing if moving else _facing + 4
	_knight_frame.region = Rect2(frame * KNIGHT_FRAME, row * KNIGHT_FRAME, KNIGHT_FRAME, KNIGHT_FRAME)
	var charge := maxf(0.0, sin(arena.spell_progress * PI)) if arena.spell_progress >= 0.0 else 0.0
	knight.rotation.z = -charge * .09
	knight.modulate = Color("#dce8ff").lerp(Color("#ffd588"), charge * .67).lerp(Color("#f68abe"), arena.hurt * .76)
