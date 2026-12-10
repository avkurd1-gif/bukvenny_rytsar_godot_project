extends "res://scripts/battle_lab/inkling_duel.gd"

const ExitArena := preload("res://scripts/experiments/brod_exit/exit_arena.gd")
const DioramaHUD := preload("res://scripts/experiments/klyaksa_diorama/diorama_hud.gd")
const Profile := preload("res://scripts/experiments/diorama/diorama_profile.gd")
const CameraLab := preload("res://scripts/experiments/klyaksa_diorama/camera_lab.gd")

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
	_camera_lab.battle_overrides = Profile.LAKE_CAMERA.merged(Profile.LIVING_IMAGE)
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
		_animate_arrival()


func restart() -> void:
	super.restart()
	if not is_node_ready():
		return
	intro.cancel()
	_reveal_arena()
	if is_instance_valid(_camera_lab):
		_animate_arrival()


func _animate_arrival() -> void:
	if _arrival and _arrival.is_valid():
		_arrival.kill()
	hud.hide()
	_apply_arrival(0.0)
	_arrival = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_arrival.tween_method(_apply_arrival, 0.0, 1.0, 1.25)
	_arrival.tween_callback(_start_words)


func _apply_arrival(progress: float) -> void:
	(arena as ExitArena).apply_camera_pose(Profile.arrival(progress, _camera_lab.values))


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
