extends "res://scripts/battle_lab/slovozhor_duel.gd"

const DioramaArena := preload("res://scripts/experiments/slovozhor_diorama/ruins_arena.gd")
const DioramaHUD := preload("res://scripts/experiments/slovozhor_diorama/ruins_hud.gd")
const CameraLab := preload("res://scripts/experiments/klyaksa_diorama/camera_lab.gd")
const Profile := preload("res://scripts/experiments/diorama/diorama_profile.gd")

var _camera_lab: CameraLab
var _arrival: Tween


func _ready() -> void:
	super._ready()
	(hud as DioramaHUD).camera_requested.connect(_open_camera)
	_camera_lab = CameraLab.new()
	_camera_lab.extended_diorama = true
	_camera_lab.living_diorama = true
	_camera_lab.battle_title = "Каменная плита · тест"
	_camera_lab.battle_save_path = "user://slovozhor_ruins_diorama_camera.cfg"
	_camera_lab.battle_overrides = Profile.LAKE_CAMERA.merged(Profile.LIVING_IMAGE).merged({
		"bloom": 16.0, "fog": 43.0, "brightness": 96.0, "contrast": 118.0,
		"focus_width": .48, "near_blur": 153.0, "far_blur": 146.0, "dof_strength": 117.0,
		"warm": 100.0, "reflections": 0.0,
	}, true)
	_camera_lab.changed.connect(_apply_view)
	_camera_lab.accepted.connect(_close_camera)
	_camera_lab.cancelled.connect(_close_camera)
	_camera_lab.left_lab.connect(_return_to_lab)
	add_child(_camera_lab)
	_camera_lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if practice_phase < 0:
		_start_arrival()
	else:
		_apply_view(_camera_lab.values)


func restart() -> void:
	if _arrival and _arrival.is_valid():
		_arrival.kill()
	super.restart()
	intro.cancel()
	if is_instance_valid(_camera_lab) and practice_phase < 0:
		_start_arrival()


func answer(letter: String) -> void:
	var choosing := state == State.CHOOSE
	super.answer(letter)
	if choosing and state != State.CHOOSE:
		(arena as DioramaArena).face_enemy()


func _start_arrival() -> void:
	_reveal_arena()
	hud.hide()
	_enter(State.INTRO)
	var field := arena as DioramaArena
	field.opening_time = -1.0
	_apply_view(_camera_lab.values.merged(Profile.BATTLE_ANGLES, true))
	_apply_pitch(Profile.OPENING_PITCH)
	var arrival := create_tween().set_ignore_time_scale(true)
	_arrival = arrival
	arrival.pause()
	arrival.tween_interval(Profile.OPENING_HOLD_TIME)
	arrival.tween_property(field, "opening_time", DioramaArena.DEMO_TIME, DioramaArena.DEMO_TIME).from(0.0)
	arrival.tween_callback(field.set.bind("opening_time", INF))
	arrival.tween_method(_apply_pitch, Profile.OPENING_PITCH, Profile.BATTLE_PITCH, Profile.ARRIVAL_TILT_TIME
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	arrival.tween_callback(_begin_questions)
	if DisplayServer.get_name() != "headless":
		hide()
		field.render_opening_frame()
		await RenderingServer.frame_post_draw
		if not is_inside_tree() or not arrival.is_valid():
			return
		show()
		await RenderingServer.frame_post_draw
		if not is_inside_tree() or not arrival.is_valid():
			return
		field.finish_opening_render()
	arrival.play()


func _apply_pitch(pitch: float) -> void:
	var pose := _camera_lab.values.merged({"pitch": pitch, "yaw": Profile.BATTLE_YAW}, true)
	(arena as DioramaArena).apply_camera_pose(pose)


func _apply_view(values: Dictionary) -> void:
	_camera_lab.show_fitted_fov((arena as DioramaArena).apply_view_settings(values))


func _begin_questions() -> void:
	hud.show()
	_ask()


func _open_camera() -> void:
	hud._touches.clear()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	set_physics_process(false)
	_camera_lab.open("Продолжить бой", false)


func _close_camera() -> void:
	_camera_lab.persist()
	_camera_lab.hide()
	hud.process_mode = Node.PROCESS_MODE_INHERIT
	set_physics_process(true)


func _return_to_lab() -> void:
	if lab_requested.has_connections():
		super._return_to_lab()
	else:
		get_tree().quit()
