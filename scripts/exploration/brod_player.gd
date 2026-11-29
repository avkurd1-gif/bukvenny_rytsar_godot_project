extends CharacterBody2D

signal stepped(at: Vector2)
signal interaction_requested

@export var walk_speed := 128.0

var can_move := true
var footstep_distance := 0.0
var stride := 0.0

@onready var visual: Sprite2D = $Visual
@onready var camera: Camera2D = $Camera2D
@onready var interaction_area: Area2D = $InteractionArea


func _physics_process(delta: float) -> void:
	var direction := Vector2.ZERO
	if can_move:
		direction = Vector2(
			float(_is_down(KEY_D, KEY_RIGHT)) - float(_is_down(KEY_A, KEY_LEFT)),
			float(_is_down(KEY_S, KEY_DOWN)) - float(_is_down(KEY_W, KEY_UP))
		)
	velocity = direction.normalized() * walk_speed
	move_and_slide()

	var moved := get_position_delta().length()
	if moved > 0.1:
		stride += moved * 0.21
		visual.position.y = -1.4 - absf(sin(stride)) * 2.1
		footstep_distance += moved
		if footstep_distance >= 36.0:
			footstep_distance -= 36.0
			stepped.emit(global_position)
	else:
		visual.position.y = move_toward(visual.position.y, 0.0, delta * 14.0)
		stride = 0.0


func _unhandled_key_input(event: InputEvent) -> void:
	if can_move and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E:
			get_viewport().set_input_as_handled()
			interaction_requested.emit()


func place_at(point: Vector2) -> void:
	global_position = point
	velocity = Vector2.ZERO
	footstep_distance = 0.0
	reset_physics_interpolation()
	camera.reset_smoothing()


func _is_down(letter: Key, arrow: Key) -> bool:
	return Input.is_physical_key_pressed(letter) or Input.is_physical_key_pressed(arrow)


func _draw() -> void:
	draw_set_transform(Vector2(-2.0, -1.0), 0.0, Vector2(1.0, 0.39))
	draw_circle(Vector2.ZERO, 25.0, Color(0.025, 0.031, 0.037, 0.52), true, -1.0, true)
