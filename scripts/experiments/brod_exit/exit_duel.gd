extends "res://scripts/battle_lab/inkling_duel.gd"

signal opening_frame_ready
signal story_victory

const ExitArena := preload("res://scripts/experiments/brod_exit/exit_arena.gd")
const DioramaHUD := preload("res://scripts/experiments/klyaksa_diorama/diorama_hud.gd")
const Profile := preload("res://scripts/experiments/diorama/diorama_profile.gd")
const CameraLab := preload("res://scripts/experiments/klyaksa_diorama/camera_lab.gd")

const Settlement := preload("res://scripts/experiments/brod_exit/settlement_settings.gd")

var story_continue: Callable
var open_camera_first := false
var _camera_lab: CameraLab
var _arrival: Tween


func _ready() -> void:
	super._ready()
	(hud as DioramaHUD).camera_requested.connect(_open_camera)
	_camera_lab = CameraLab.new()
	_camera_lab.battle_save_path = "user://brod_exit_diorama.cfg"
	_camera_lab.extended_diorama = true
	_camera_lab.living_diorama = true
	_camera_lab.battle_overrides = Profile.LAKE_CAMERA.merged(Profile.LIVING_IMAGE).merged(Settlement.DEFAULTS, true).merged({
		"moon_color": Color("#b7d7ff"), "moon_elevation": 42.0, "ambient": 51.0,
		"ray_width": 125.0, "wetness": 114.0, "glints": 108.0, "ink_light": 133.0,
		"fog_color": Color("#416887"), "bloom": 24.0, "contrast": 109.0,
	}, true)
	_camera_lab.previous_defaults = Settlement.PREVIOUS_MOON
	_camera_lab.image_groups = Settlement.GROUPS
	_camera_lab.battle_title = "Выход из Тихого Брода"
	_camera_lab.changed.connect(_apply_view_settings)
	_camera_lab.accepted.connect(_close_camera)
	_camera_lab.cancelled.connect(_cancel_camera)
	_camera_lab.left_lab.connect(_leave_camera)
	add_child(_camera_lab)
	_camera_lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if open_camera_first:
		_open_camera()
	else:
		_animate_arrival(true)


func restart() -> void:
	if state == State.WON and story_continue.is_valid():
		story_continue.call_deferred()
		return
	super.restart()
	if not is_node_ready():
		return
	intro.cancel()
	_reveal_arena()
	if is_instance_valid(_camera_lab):
		_animate_arrival()


func _won() -> void:
	super._won()
	if story_continue.is_valid():
		hud._restart.text = "Отправиться в лес"
		story_victory.emit()


func answer(letter: String) -> void:
	var waiting := state == State.WORD
	super.answer(letter)
	if waiting and (state == State.SHOT or state == State.REVEAL):
		(arena as ExitArena).face_enemy()


func _animate_arrival(first_entry := false) -> void:
	if _arrival and _arrival.is_valid():
		_arrival.kill()
	hud.hide()
	var field := arena as ExitArena
	field.opening_attack = -1.0
	_camera_lab._apply(_camera_lab.values.merged(Profile.BATTLE_ANGLES, true))
	_apply_arrival_pitch(Profile.OPENING_PITCH)
	field._process(0.0)
	var arrival := create_tween().set_ignore_time_scale(true)
	_arrival = arrival
	arrival.pause()
	arrival.tween_interval(Profile.OPENING_HOLD_TIME)
	arrival.tween_property(field, "opening_attack", 1.0, ExitArena.DEMO_TIME).from(0.0)
	arrival.tween_callback(field.set.bind("opening_attack", -1.0))
	arrival.tween_method(_apply_arrival_pitch, Profile.OPENING_PITCH, Profile.BATTLE_PITCH,
		Profile.ARRIVAL_TILT_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	arrival.tween_callback(_start_words)
	if DisplayServer.get_name() != "headless":
		if first_entry:
			hide()
			await RenderingServer.frame_post_draw
			if not is_inside_tree() or not arrival.is_valid():
				return
			show()
			opening_frame_ready.emit()
		# Count the hold from the first rendered street frame.
		await RenderingServer.frame_post_draw
		if not is_inside_tree() or not arrival.is_valid():
			return
	elif first_entry:
		opening_frame_ready.emit()
	arrival.play()


func _apply_arrival_pitch(pitch: float) -> void:
	(arena as ExitArena).apply_camera_pose(_camera_lab.values.merged({"pitch": pitch, "yaw": Profile.BATTLE_YAW}, true))


func _start_words() -> void:
	hud.show()
	_show_next_word()


func _apply_view_settings(values: Dictionary) -> void:
	_camera_lab.show_fitted_fov((arena as ExitArena).apply_view_settings(values))


func _open_camera() -> void:
	set_physics_process(false)
	arena.walk = Vector2.ZERO
	hud._touches.clear()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	_camera_lab.open("Начать бой" if open_camera_first else "Продолжить бой", open_camera_first)


func _close_camera() -> void:
	_camera_lab.persist()
	_camera_lab.hide()
	hud.process_mode = Node.PROCESS_MODE_INHERIT
	set_physics_process(true)
	if open_camera_first:
		open_camera_first = false
		restart()


func _cancel_camera() -> void:
	if open_camera_first:
		_leave_camera()
	else:
		_close_camera()


func _leave_camera() -> void:
	_camera_lab.persist()
	_return_to_lab()
