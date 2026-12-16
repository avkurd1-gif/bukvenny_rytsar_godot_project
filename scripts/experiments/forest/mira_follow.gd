extends Sprite3D

const SAMPLE_SPACING := .28
const TRAILING_SAMPLES := 6

var _trail: Array[Vector3] = []
var _recorded := Vector3.ZERO
var _speed := 0.0
var _stride := 0.0


func begin(leader: Vector3) -> void:
	_trail.clear()
	_recorded = _floor_point(leader)
	_speed = 0.0
	_stride = 0.0
	flip_h = false
	frame_coords = Vector2i(0, 2)


func follow(leader: Vector3, delta: float, stopover := Vector3.INF) -> void:
	var lead := _floor_point(leader)
	var gathering := stopover != Vector3.INF
	if _recorded.distance_squared_to(lead) > 49.0:
		# A checkpoint jump starts a new trail.
		_trail.clear()
		position = lead + Vector3(.65, 0, 1.65)
		_recorded = lead
		_speed = 0.0
	if not gathering and _recorded.distance_squared_to(lead) >= SAMPLE_SPACING * SAMPLE_SPACING:
		_recorded = lead
		_trail.append(lead)

	var ready := _trail.size() > TRAILING_SAMPLES or (gathering and not _trail.is_empty())
	var target := _floor_point(stopover) if gathering else position
	if ready:
		target = _trail.front()
	var distance := position.distance_to(target)
	var pace := 2.45 + .85 * smoothstep(7.0, 14.0, _trail.size())
	_speed = move_toward(_speed, pace if distance > .025 else 0.0, delta * 6.0)
	var previous := position
	position = position.move_toward(target, _speed * delta)
	if ready and position.distance_squared_to(target) < .000625:
		_trail.pop_front()
	_animate_step(position - previous)


func is_at(point: Vector3) -> bool:
	return position.distance_squared_to(_floor_point(point)) < .07


func _floor_point(point: Vector3) -> Vector3:
	return Vector3(point.x, .71, point.z)


func _animate_step(displacement: Vector3) -> void:
	var frame := frame_coords
	if displacement.length_squared() < .000001:
		frame.x = 0
	else:
		_stride += displacement.length()
		if absf(displacement.z) >= absf(displacement.x):
			frame.y = 0
			flip_h = displacement.z > 0.0
		else:
			frame.y = 1 if displacement.x > 0.0 else 2
			flip_h = false
		frame.x = 1 + int(_stride / .26) % 2
	frame_coords = frame
