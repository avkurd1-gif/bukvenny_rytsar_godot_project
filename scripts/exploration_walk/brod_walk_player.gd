extends CharacterBody3D

signal stepped(position: Vector3)

const KnightStyle := preload("res://scripts/battle_lab/knight_style.gd")
const KnightMaterial := preload("res://scripts/experiments/knight_lighting/knight_material.gd")
const FRAME := Vector2i(64, 64)
const COLUMNS := 13
const ATLAS := preload("res://assets/battle_lab/fighters/knight/brod_walk.png")
const SIMPLIFIED_ATLAS := preload("res://assets/battle_lab/fighters/knight/simplified/brod_walk.png")
const SPEED := 2.7

@onready var visual: Sprite3D = $Visual

var facing := 3
var uses_simplified_art := false
var painted_material: ShaderMaterial
var _texture := AtlasTexture.new()
var _walk_time := 0.0
var _idle_time := 0.0
var _step_distance := 0.0
var _walking := false


func _ready() -> void:
	uses_simplified_art = KnightStyle.is_simplified()
	_texture.atlas = SIMPLIFIED_ATLAS if uses_simplified_art else ATLAS
	_texture.filter_clip = true
	visual.texture = _texture
	_set_frame(false, 0)


func walk(input: Vector2, camera: Camera3D, delta: float) -> void:
	var axis := Vector2.ZERO
	if input.length_squared() > .005:
		axis = Vector2(signf(input.x), 0) if absf(input.x) >= absf(input.y) else Vector2(0, signf(input.y))
		if axis.x != 0.0:
			facing = 3 if axis.x > 0.0 else 1
		else:
			facing = 0 if axis.y > 0.0 else 2
	var side := camera.global_basis.x
	var backward := camera.global_basis.z
	side.y = 0.0
	backward.y = 0.0
	velocity = (side.normalized() * axis.x + backward.normalized() * axis.y) * SPEED
	var previous := position
	move_and_slide()
	var distance := previous.distance_to(position)
	_walking = distance > .0001
	if _walking:
		_walk_time += delta
		_idle_time = 0.0
		_step_distance += distance
		if _step_distance >= .73:
			_step_distance = fmod(_step_distance, .73)
			stepped.emit(global_position)
	else:
		_idle_time += delta
		_walk_time = 0.0
	var frame := floori(_walk_time * 17.0) if _walking else floori(_idle_time * (1000.0 / 170.0))
	_set_frame(_walking, frame % COLUMNS)


func stop() -> void:
	velocity = Vector3.ZERO
	_walk_time = 0.0
	_idle_time = 0.0
	_step_distance = 0.0
	_walking = false
	_set_frame(false, 0)


func enable_painted_material() -> void:
	painted_material = KnightMaterial.make(_texture, KnightMaterial.WALK_RELIEF)
	painted_material.set_shader_parameter("billboard", true)
	visual.material_override = painted_material


func _set_frame(moving: bool, frame: int) -> void:
	var row := facing if moving else facing + 4
	var region := Rect2(Vector2i(frame, row) * FRAME, FRAME)
	if region == _texture.region:
		return
	_texture.region = region
	if painted_material != null:
		KnightMaterial.set_frame(painted_material, _texture)
