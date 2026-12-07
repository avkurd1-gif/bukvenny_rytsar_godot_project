extends "res://scripts/battle_lab/klyaksa_duel.gd"

const DioramaHUD := preload("res://scripts/experiments/klyaksa_diorama/diorama_hud.gd")
const CameraLab := preload("res://scripts/experiments/klyaksa_diorama/camera_lab.gd")
const DioramaArena := preload("res://scripts/experiments/klyaksa_diorama/diorama_arena.gd")

var open_camera_first := false
var _camera_lab: CameraLab
var _preflight := false
var _resume_physics := true


func _ready() -> void:
	super._ready()
	var display := hud as DioramaHUD
	display.camera_requested.connect(_open_camera)
	_camera_lab = CameraLab.new()
	_camera_lab.changed.connect((arena as DioramaArena).set_camera)
	_camera_lab.accepted.connect(_close_camera)
	_camera_lab.left_lab.connect(_leave_camera)
	add_child(_camera_lab)
	_camera_lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if open_camera_first:
		_preflight = true
		intro.cancel()
		phase_index = boss.stage
		enemy_hp = boss.phase_hp(phase_index)
		_reveal_arena()
		_refresh()
		_open_camera()


func _open_camera() -> void:
	if _camera_lab.visible:
		return
	_resume_physics = is_physics_processing()
	set_physics_process(false)
	arena.walk = Vector2.ZERO
	hud._touches.clear()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	_camera_lab.open(_preflight)


func _close_camera() -> void:
	_camera_lab.persist()
	_camera_lab.hide()
	hud.process_mode = Node.PROCESS_MODE_INHERIT
	set_physics_process(_resume_physics)
	if _preflight:
		_preflight = false
		restart()


func _leave_camera() -> void:
	_camera_lab.persist()
	_return_to_lab()


func _unhandled_key_input(event: InputEvent) -> void:
	if is_instance_valid(_camera_lab) and _camera_lab.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			if _preflight:
				_leave_camera()
			else:
				_close_camera()
		get_viewport().set_input_as_handled()
		return
	super._unhandled_key_input(event)


func _refresh() -> void:
	super._refresh()
	(hud as DioramaHUD).show_boss_health(enemy_hp, boss.max_hp)
