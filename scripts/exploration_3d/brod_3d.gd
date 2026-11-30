extends Node3D

const Player := preload("res://scripts/exploration_3d/brod_3d_player.gd")
const Interface := preload("res://scripts/exploration_3d/brod_3d_hud.gd")

const ENTRY := Vector3(-0.29, 0.04, 8.25)
const STONE := Vector3(-1.94, 0.04, 2.53)
const THROW_POINT := Vector3(-0.42, 0.03, 0.23)
const BARREL := Vector3(3.17, 0.37, -0.47)
const INK_HOME := Vector3(-1.22, 0.031, -2.71)
const INK_LURE := Vector3(2.87, 0.031, 0.18)
const DOOR := Vector3(1.56, 0.65, -14.28)
const CAMERA_ARM := Vector3(5.25, 16.7, 16.3)
const BOUNDS := [
	Vector2(-3.55, 10.8), Vector2(-3.55, 6.55), Vector2(-4.48, 4.58), Vector2(-4.48, 2.60),
	Vector2(-3.37, 1.08), Vector2(-3.37, -5.45), Vector2(-2.40, -8.76), Vector2(-0.81, -14.40),
	Vector2(3.95, -14.40), Vector2(4.55, -11.05), Vector2(3.70, -8.20), Vector2(2.79, -6.61),
	Vector2(0.94, -4.96), Vector2(0.94, -1.55), Vector2(2.24, -1.55), Vector2(4.14, -0.34),
	Vector2(4.35, 2.77), Vector2(2.40, 3.18), Vector2(2.27, 5.27), Vector2(3.18, 7.74), Vector2(3.18, 10.8),
]

enum Action { NONE, PICK_UP, THROW, TAVERN }

var clock := 0.0
var sound_ends := 0.0
var recovery := 0.0
var draw_ink := 0.0
var carrying := false
var in_flight := false
var crossed := false
var finished := false
var action := Action.NONE
var camera_target := Vector3.ZERO
var marker: MeshInstance3D
var stones: Node3D
var projectile: MeshInstance3D
var strike_sample: AudioStreamWAV

@onready var player: Player = $Player
@onready var camera: Camera3D = $Camera
@onready var hud: Interface = $HUD
@onready var ink: MeshInstance3D = $Ink
@onready var audio: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	_build_collision()
	_build_interaction_props()
	strike_sample = _make_strike()
	hud.action_pressed.connect(_interact)
	hud.pause_pressed.connect(_toggle_pause)
	hud.restart_pressed.connect(_restart)
	player.recover_at(ENTRY)
	_update_camera(0.0, true)
	hud.show_notice("Найди камни у колодца.", 5.4)


func _physics_process(delta: float) -> void:
	var was_distraction := clock < sound_ends
	clock += delta
	if was_distraction and clock >= sound_ends and not crossed:
		hud.set_goal("Можно бросить новый камень")
		_update_marker()
	recovery = maxf(0.0, recovery - delta)
	player.input_axis = hud.axis()
	player.movement_allowed = not finished and recovery <= 0.0
	_update_ink(delta)
	_check_crossing()
	_check_ink_touch()
	_update_action()


func _process(delta: float) -> void:
	_update_camera(delta)
	if marker.visible:
		marker.rotation.y += delta * 0.9
		marker.position.y = marker.get_meta("height") + 0.012 * sin(clock * 3.2)


func _update_camera(delta: float, reset := false) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var portrait := viewport_size.x < viewport_size.y
	var target := player.position + Vector3(-0.12, 0.57, -2.07 if portrait else -1.48)
	var follow := 1.0 if reset else 1.0 - exp(-5.8 * delta)
	camera_target = camera_target.lerp(target, follow)
	camera.position = camera_target + CAMERA_ARM
	camera.look_at(camera_target, Vector3.UP)
	camera.size = 13.55 if portrait else 11.25
	player.camera_basis = camera.global_basis


func _update_ink(delta: float) -> void:
	var rising := crossed or clock < sound_ends
	var target := 1.0 if rising else 0.0
	draw_ink = move_toward(draw_ink, target, delta / (1.55 if rising else 2.4))
	var eased := smoothstep(0.0, 1.0, draw_ink)
	ink.position = INK_HOME.lerp(INK_LURE, eased)
	ink.scale = Vector3(lerpf(2.22, 1.04, eased), 1.0, lerpf(0.78, 0.85, eased))
	var shader := ink.material_override as ShaderMaterial
	shader.set_shader_parameter("pulse", 0.88 if rising and draw_ink < 0.99 else 0.19)


func _check_crossing() -> void:
	if crossed or player.position.z >= -4.50:
		return
	if draw_ink < 0.76:
		_retreat()
		return
	crossed = true
	_update_marker()
	hud.set_goal("Поднимись к вывеске")
	hud.show_notice("Проход открыт. Фонарь над лестницей укажет дорогу.")


func _check_ink_touch() -> void:
	if crossed or recovery > 0.0 or finished:
		return
	var offset := player.position - ink.position
	var dx := offset.x / (ink.scale.x + 0.08)
	var dz := offset.z / (ink.scale.z + 0.03)
	if dx * dx + dz * dz < 1.0:
		_retreat()


func _retreat() -> void:
	recovery = 0.43
	sound_ends = clock
	player.recover_at(Vector3(-0.99, 0.05, 0.80))
	hud.set_goal("Брось камень к бочке" if carrying else "Возьми камень у колодца")
	_update_marker()
	hud.show_notice("Чернила оттеснили тебя. Можно бросить новый камень.", 4.6)


func _update_action() -> void:
	var current := Action.NONE
	var position := player.position
	if not finished and recovery <= 0.0:
		if crossed and position.y > 0.48 and _range(position, DOOR, 1.16):
			current = Action.TAVERN
		elif not crossed and not in_flight:
			if carrying and _range(position, THROW_POINT, 1.20):
				current = Action.THROW
			elif not carrying and clock >= sound_ends and _range(position, STONE, 1.15):
				current = Action.PICK_UP

	stones.visible = not carrying
	if action == current:
		return
	action = current
	match action:
		Action.PICK_UP:
			hud.set_action("Подобрать камень")
		Action.THROW:
			hud.set_action("Бросить камень")
		Action.TAVERN:
			hud.set_action("Осмотреть вывеску")
		_:
			hud.set_action("")
	_update_marker()


func _update_marker() -> void:
	marker.visible = not finished and not in_flight and (crossed or clock >= sound_ends)
	var target := DOOR if crossed else (THROW_POINT if carrying else STONE)
	marker.position = target + Vector3(0, 0.018, 0)
	marker.set_meta("height", marker.position.y)
	marker.scale = Vector3.ONE * (1.18 if action != Action.NONE else 1.0)


func _interact() -> void:
	if finished or recovery > 0.0 or get_tree().paused:
		return
	match action:
		Action.PICK_UP:
			carrying = true
			hud.set_goal("Подойди к метке у дороги")
			hud.show_notice("Камень у тебя. Брось его к бочке с отмеченного места.")
		Action.THROW:
			_throw()
		Action.TAVERN:
			finished = true
			hud.set_goal("Ты у таверны")
			hud.show_menu(true, true)
			get_tree().paused = true
	_update_action()
	_update_marker()


func _throw() -> void:
	carrying = false
	in_flight = true
	player.animate_throw()
	projectile.show()
	var launch := player.position + Vector3(0.24, 1.0, 0.0)
	var flight := create_tween()
	flight.tween_method(func(progress: float) -> void:
		projectile.position = launch.lerp(BARREL, progress) + Vector3(0, sin(progress * PI) * 1.63, 0)
		projectile.rotate_y(0.31)
	, 0.0, 1.0, 0.64)
	flight.finished.connect(_impact)


func _impact() -> void:
	projectile.hide()
	in_flight = false
	sound_ends = clock + 14.0
	audio.stream = strike_sample
	audio.play()
	hud.set_goal("Пройди, когда чернила отступят")
	hud.show_notice("Лужа тянется к звуку. Дождись, пока дорога освободится.", 5.2)
	_update_marker()


func _range(a: Vector3, b: Vector3, radius: float) -> bool:
	return Vector2(a.x - b.x, a.z - b.z).length_squared() < radius * radius


func _toggle_pause() -> void:
	if finished:
		return
	var paused := not get_tree().paused
	get_tree().paused = paused
	hud.show_menu(false, paused)


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _build_collision() -> void:
	_box(Vector3(0, -0.19, -2.0), Vector3(27, 0.38, 32))
	for i: int in range(BOUNDS.size()):
		var start := BOUNDS[i] as Vector2
		var finish := BOUNDS[(i + 1) % BOUNDS.size()] as Vector2
		var direction := finish - start
		var middle := (start + finish) * 0.5
		_box(Vector3(middle.x, 0.97, middle.y), Vector3(direction.length() + 0.13, 2.0, 0.18), -direction.angle())
	for x: float in [-3.09, 2.87]:
		_box(Vector3(x, 0.41, 7.20), Vector3(0.62, 0.82, 0.63))
		_box(Vector3(x, 1.66, 7.20), Vector3(0.29, 1.76, 0.29))
	_box(Vector3(-3.50, 0.34, 3.70), Vector3(1.20, 0.69, 1.18))
	_box(Vector3(-3.86, 0.22, 5.38), Vector3(0.47, 0.44, 0.47))
	_box(Vector3(-4.10, 0.17, 4.95), Vector3(0.36, 0.34, 0.36))
	_box(Vector3(3.19, 0.37, -0.47), Vector3(0.62, 0.75, 0.63))
	_box(Vector3(3.28, 0.36, 0.25), Vector3(0.53, 0.74, 0.54))
	_box(Vector3(3.70, 0.36, -0.55), Vector3(0.53, 0.74, 0.54))
	_box(Vector3(1.58, 0.30, -13.59), Vector3(4.37, 0.70, 1.74))

	var incline := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for x: float in [-0.55, 3.71]:
		for y: float in [-0.23, 0.006]:
			points.append(Vector3(x, y, -10.54))
		for y: float in [-0.23, 0.653]:
			points.append(Vector3(x, y, -12.81))
	incline.points = points
	_add_shape(Vector3.ZERO, incline, 0.0)
	for x: float in [-0.67, 3.86]:
		_box(Vector3(x, 0.32, -12.60), Vector3(0.28, 0.87, 3.30))


func _box(at: Vector3, size: Vector3, yaw := 0.0) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_add_shape(at, box, yaw)


func _add_shape(at: Vector3, shape: Shape3D, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = yaw
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)


func _build_interaction_props() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#b8a8bb")
	material.emission_enabled = true
	material.emission = Color("#b1a1bd")
	material.emission_energy_multiplier = 0.45

	var torus := TorusMesh.new()
	torus.inner_radius = 0.25
	torus.outer_radius = 0.29
	torus.rings = 28
	torus.ring_segments = 8
	marker = MeshInstance3D.new()
	marker.mesh = torus
	marker.material_override = material
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)

	var slate := StandardMaterial3D.new()
	slate.albedo_color = Color("#7c7a86")
	var rock := PrismMesh.new()
	rock.size = Vector3(0.16, 0.09, 0.19)
	projectile = MeshInstance3D.new()
	projectile.mesh = rock
	projectile.material_override = slate
	projectile.hide()
	add_child(projectile)

	stones = Node3D.new()
	stones.position = STONE
	add_child(stones)
	for offset: Vector3 in [Vector3(-0.13, 0.02, -0.11), Vector3(0.09, 0, 0.13), Vector3(0.12, 0.01, -0.11)]:
		var stone := MeshInstance3D.new()
		stone.mesh = rock
		stone.material_override = slate
		stone.position = offset
		stone.rotation.y = offset.x * 5.0
		stones.add_child(stone)
	_update_marker()


func _make_strike() -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	var data := PackedByteArray()
	var frames := 10400
	var random := RandomNumberGenerator.new()
	random.seed = 391
	data.resize(frames * 2)
	for i: int in range(frames):
		var t := i / 22050.0
		var tone := sin(TAU * 347.0 * t) + 0.45 * sin(TAU * 515.0 * t)
		var strike := 0.43 * tone + random.randf_range(-0.22, 0.22)
		data.encode_s16(i * 2, int(strike * exp(-12.0 * t) * 26200.0))
	sample.data = data
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 22050
	return sample
