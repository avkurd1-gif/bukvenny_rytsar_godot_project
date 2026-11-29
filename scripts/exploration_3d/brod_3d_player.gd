extends CharacterBody3D

@export var walk_speed := 4.30

var input_axis := Vector2.ZERO
var camera_basis := Basis.IDENTITY
var movement_allowed := true
var stride := 0.0
var throw_elapsed := -1.0
var clock := 0.0
var body_y := 0.0

@onready var visual := $Facing as Node3D
@onready var model := $Facing/Knight as Node3D
@onready var left_arm := model.get_node("ArmL") as Node3D
@onready var right_arm := model.get_node("ArmR") as Node3D
@onready var left_leg := model.get_node("LegL") as Node3D
@onready var right_leg := model.get_node("LegR") as Node3D
@onready var cape := model.get_node("Cape") as Node3D


func _physics_process(delta: float) -> void:
	clock += delta
	var right := Vector3(camera_basis.x.x, 0, camera_basis.x.z).normalized()
	var back := Vector3(camera_basis.z.x, 0, camera_basis.z.z).normalized()
	var direction := (right * input_axis.x + back * input_axis.y).limit_length()
	if not movement_allowed:
		direction = Vector3.ZERO
	var weight := 1.0 - exp(-13.0 * delta)
	velocity.x = lerpf(velocity.x, direction.x * walk_speed, weight)
	velocity.z = lerpf(velocity.z, direction.z * walk_speed, weight)
	velocity.y = minf(velocity.y - 18.0 * delta, -0.12)
	move_and_slide()

	if direction.length_squared() > 0.04:
		var facing := atan2(-direction.x, -direction.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, facing, 1.0 - exp(-15.0 * delta))

	var moving := Vector2(get_real_velocity().x, get_real_velocity().z).length() / walk_speed
	stride += delta * (3.0 + moving * 8.4)
	var swing := sin(stride) * clampf(moving, 0.0, 1.0)
	left_leg.rotation.x = swing * 0.48
	right_leg.rotation.x = -swing * 0.48
	left_arm.rotation.x = -swing * 0.21 - 0.08
	right_arm.rotation.x = swing * 0.33
	cape.rotation.x = -0.08 - absf(swing) * 0.17
	cape.rotation.z = swing * 0.097
	body_y = lerpf(body_y, absf(swing) * 0.045 + sin(clock * 2.6) * 0.007, weight)
	model.position.y = body_y

	if throw_elapsed >= 0.0:
		throw_elapsed += delta
		var windup := smoothstep(0.0, 0.15, throw_elapsed) * (1.0 - smoothstep(0.25, 0.51, throw_elapsed))
		right_arm.rotation.x -= 2.18 * windup
		right_arm.rotation.z = 0.19 * windup
		if throw_elapsed > 0.52:
			throw_elapsed = -1.0
			right_arm.rotation.z = 0.0


func animate_throw() -> void:
	throw_elapsed = 0.0


func recover_at(point: Vector3) -> void:
	global_position = point
	velocity = Vector3.ZERO
	reset_physics_interpolation()
