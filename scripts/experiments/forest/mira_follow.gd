extends Sprite3D

# Высота центра спрайта над землёй = половина высоты кадра (см. story_walk_art.gd).
const CENTER_Y := 1.664 * .5
const SAMPLE_SPACING := .28
const TRAILING_SAMPLES := 6

# Колонки атласа mira-walk.webp: 0 стоит, 1 и 2 шаги, 3 вдох, 4 проходная поза (на 1 px выше).
const COL_IDLE := 0
const COL_BREATH := 3
const COL_PASSING := 4
# Цикл ходьбы: шаг, проходная поза, другой шаг, проходная поза. Длина цикла прежняя (.52 м).
const WALK_CYCLE: Array[int] = [1, COL_PASSING, 2, COL_PASSING]
const STRIDE_PER_PHASE := .13
const BREATH_PERIOD := 2.6
const BREATH_HOLD := .9

const MiraMaterial := preload("res://scripts/experiments/forest/mira_material.gd")

var _trail: Array[Vector3] = []
var _recorded := Vector3.ZERO
var _speed := 0.0
var _stride := 0.0
var _idle_clock := 0.0
var _synced_frame := Vector2i(-1, -1)
var _synced_flip := false


func begin(leader: Vector3) -> void:
	_trail.clear()
	_recorded = _floor_point(leader)
	_speed = 0.0
	_stride = 0.0
	_idle_clock = 0.0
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
	_animate_step(position - previous, delta)


func is_at(point: Vector3) -> bool:
	return position.distance_squared_to(_floor_point(point)) < .07


func _floor_point(point: Vector3) -> Vector3:
	return Vector3(point.x, CENTER_Y, point.z)


func _animate_step(displacement: Vector3, delta: float) -> void:
	var frame := frame_coords
	if displacement.length_squared() < .000001:
		# Стоит: короткий «вдох» раз в несколько секунд.
		_idle_clock = fmod(_idle_clock + delta, BREATH_PERIOD)
		frame.x = COL_BREATH if _idle_clock > BREATH_PERIOD - BREATH_HOLD else COL_IDLE
	else:
		_idle_clock = 0.0
		_stride += displacement.length()
		if absf(displacement.z) >= absf(displacement.x):
			frame.y = 0
			flip_h = displacement.z > 0.0
		else:
			frame.y = 1 if displacement.x > 0.0 else 2
			flip_h = false
		frame.x = WALK_CYCLE[int(_stride / STRIDE_PER_PHASE) % WALK_CYCLE.size()]
	frame_coords = frame
	sync_material()


## Сообщает шейдеру текущий кадр и отражение. Нужен только при материале с рельефом.
func sync_material() -> void:
	var material := material_override as ShaderMaterial
	if material == null:
		return
	if frame_coords == _synced_frame and flip_h == _synced_flip:
		return
	_synced_frame = frame_coords
	_synced_flip = flip_h
	MiraMaterial.set_frame(material, self)
