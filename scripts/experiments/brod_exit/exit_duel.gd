extends "res://scripts/battle_lab/inkling_duel.gd"

const ExitArena := preload("res://scripts/experiments/brod_exit/exit_arena.gd")
const DioramaHUD := preload("res://scripts/experiments/klyaksa_diorama/diorama_hud.gd")
const CameraLab := preload("res://scripts/experiments/klyaksa_diorama/camera_lab.gd")

var open_camera_first := false
var _camera_lab: CameraLab


func _ready() -> void:
	super._ready()
	intro.backdrop_override = (arena as ExitArena).intro_backdrop()
	(hud as DioramaHUD).camera_requested.connect(_open_camera)
	_camera_lab = CameraLab.new()
	_camera_lab.battle_save_path = "user://brod_exit_camera.cfg"
	_camera_lab.battle_title = "Выход из Тихого Брода"
	_camera_lab.changed.connect(_apply_view_settings)
	_camera_lab.accepted.connect(_close_camera)
	_camera_lab.cancelled.connect(_cancel_camera)
	_camera_lab.left_lab.connect(_leave_camera)
	add_child(_camera_lab)
	_camera_lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if open_camera_first:
		intro.cancel()
		_reveal_arena()
		_open_camera()


func restart() -> void:
	super.restart()
	if is_node_ready():
		(arena as ExitArena).set_intro_backdrop(true)


func _reveal_arena() -> void:
	super._reveal_arena()
	(arena as ExitArena).set_intro_backdrop(false)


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
