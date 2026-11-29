@tool
extends Area2D

signal touched(body: Node2D)

enum State { RESTING, ATTRACTED, RETURNING, SETTLED }

@export var radius := Vector2(64.0, 24.0)
@export var dangerous := true
@export var settle_position := Vector2.ZERO
@export var drift_speed := 145.0

var state := State.RESTING
var home: Vector2
var destination: Vector2
var wait_time := 0.0
var age := 0.0
var ripple := 0.0
var flow := Vector2.ZERO


func _ready() -> void:
	if Engine.is_editor_hint():
		set_physics_process(false)
		queue_redraw()
		return

	home = global_position
	destination = home
	collision_layer = 0
	collision_mask = 1
	if dangerous:
		var hit_shape := CollisionPolygon2D.new()
		hit_shape.polygon = _ellipse(0.95)
		add_child(hit_shape)
		body_entered.connect(_on_body_entered)
	monitoring = dangerous


func hear(source: Vector2, duration: float) -> void:
	if state == State.SETTLED:
		return
	destination = source
	wait_time = duration
	ripple = 1.0
	state = State.ATTRACTED


func hear_step(source: Vector2) -> void:
	if not dangerous and home.distance_to(source) < 116.0:
		hear(home + (source - home).limit_length(9.0), 0.36)


func has_moved_aside() -> bool:
	return absf(global_position.x - home.x) > radius.x + 16.0


func return_home() -> void:
	if state == State.ATTRACTED:
		state = State.RETURNING
		destination = home
		wait_time = 0.0


func settle(immediately := false) -> void:
	state = State.SETTLED
	destination = settle_position
	set_deferred("monitoring", false)
	if immediately:
		global_position = destination


func _physics_process(delta: float) -> void:
	age += delta
	ripple = move_toward(ripple, 0.0, delta * 1.7)
	if state == State.ATTRACTED:
		wait_time -= delta
		if wait_time <= 0.0:
			return_home()

	var movement := destination - global_position
	flow = flow.lerp(movement.limit_length(48.0) / 48.0, 1.0 - exp(-7.0 * delta))
	var speed := drift_speed
	if state == State.RETURNING:
		speed *= 0.52
	if not dangerous:
		speed = 26.0
	global_position = global_position.move_toward(destination, speed * delta)
	if state == State.RETURNING and global_position.is_equal_approx(home):
		state = State.RESTING
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if state != State.SETTLED:
		touched.emit(body)


func _ellipse(factor: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i: int in range(40):
		points.append(Vector2.from_angle(TAU * i / 40.0) * radius * factor)
	return points


func _draw() -> void:
	var shape := PackedVector2Array()
	for i: int in range(52):
		var angle := TAU * i / 52.0
		var direction := Vector2.from_angle(angle)
		var pulse := 1.0 + 0.06 * sin(angle * 5.0 + age * 2.4)
		pulse += 0.035 * cos(angle * 9.0 - age * 3.1)
		shape.append(direction * radius * pulse + flow * 20.0 * pow(
			maxf(0.0, direction.dot(flow.normalized())), 4.0
		))
	draw_colored_polygon(shape, Color("#12101c"))
	var edge := shape.duplicate()
	edge.append(shape[0])
	draw_polyline(edge, Color("#3c2e50"), 1.25, true)
	for i: int in range(4):
		var offset := Vector2(radius.x * (i - 1.5) * 0.23, sin(age * 1.4 + i * 3.9) * radius.y * 0.3)
		var strength := 0.19 + ripple * 0.44 + flow.length() * 0.18
		var arc := PackedVector2Array()
		for j: int in range(14):
			var angle := 2.95 + j * 0.12
			arc.append(offset + Vector2.from_angle(angle) * radius * (0.21 + i * 0.053))
		draw_polyline(arc, Color(0.58, 0.43, 0.68, strength), 1.1, true)
