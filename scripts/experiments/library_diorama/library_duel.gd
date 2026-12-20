extends "res://scripts/battle_lab/inkling_duel.gd"

signal opening_frame_ready

const DioramaHUD := preload("res://scripts/experiments/klyaksa_diorama/diorama_hud.gd")
const Profile := preload("res://scripts/experiments/diorama/diorama_profile.gd")
const CameraLab := preload("res://scripts/experiments/klyaksa_diorama/camera_lab.gd")
const DEMO_TIME := 1.65

@export var room_title := "Библиотека"
@export var camera_save_path := "user://library_diorama.cfg"
@export var boss_strength := 120
@export var room_view: Dictionary

var _camera_lab: CameraLab
var _arrival: Tween
@onready var _diorama: Variant = arena


func _ready() -> void:
	super._ready()
	(hud as DioramaHUD).camera_requested.connect(_open_camera)
	_camera_lab = CameraLab.new()
	_camera_lab.battle_save_path = camera_save_path
	_camera_lab.extended_diorama = true
	_camera_lab.living_diorama = true
	_camera_lab.battle_title = room_title
	_camera_lab.battle_overrides = Profile.LAKE_CAMERA.merged(Profile.LIVING_IMAGE).merged({
		"brightness": 111.0, "bloom": 26.0, "fog": 39.0, "dof_strength": 95.0,
		"focus_width": .75, "near_blur": 118.0, "far_blur": 115.0,
	}, true).merged(room_view, true)
	_camera_lab.changed.connect(_apply_view_settings)
	_camera_lab.accepted.connect(_close_camera)
	_camera_lab.cancelled.connect(_close_camera)
	_camera_lab.left_lab.connect(_return_to_lab)
	add_child(_camera_lab)
	_camera_lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_start_arrival(true)


func restart() -> void:
	super.restart()
	if not is_node_ready():
		return
	intro.cancel()
	_reveal_arena()
	if is_instance_valid(_camera_lab):
		_start_arrival()


func answer(letter: String) -> void:
	var waiting := state == State.WORD
	super.answer(letter)
	if waiting and (state == State.SHOT or state == State.REVEAL):
		_diorama.face_enemy()


func _start_arrival(first_entry := false) -> void:
	if _arrival and _arrival.is_valid():
		_arrival.kill()
	hud.hide()
	_camera_lab._apply(_camera_lab.values.merged(Profile.BATTLE_ANGLES, true))
	_apply_arrival_pitch(Profile.OPENING_PITCH)
	var arrival := create_tween().set_ignore_time_scale(true)
	_arrival = arrival
	arrival.pause()
	arrival.tween_interval(Profile.OPENING_HOLD_TIME)
	arrival.tween_property(arena, "opening_time", DEMO_TIME, DEMO_TIME).from(0.0)
	arrival.tween_callback(arena.set.bind("opening_time", INF))
	arrival.tween_method(_apply_arrival_pitch, Profile.OPENING_PITCH, Profile.BATTLE_PITCH,
		Profile.ARRIVAL_TILT_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	arrival.tween_callback(_start_words)
	if DisplayServer.get_name() != "headless":
		if first_entry:
			hide()
			_diorama.render_opening_frame()
			await RenderingServer.frame_post_draw
			if not is_inside_tree() or not arrival.is_valid():
				return
			show()
			opening_frame_ready.emit()
		await RenderingServer.frame_post_draw
		if not is_inside_tree() or not arrival.is_valid():
			return
		_diorama.finish_opening_render()
	elif first_entry:
		opening_frame_ready.emit()
	arrival.play()


func _apply_arrival_pitch(pitch: float) -> void:
	var pose := _camera_lab.values.merged({"pitch": pitch, "yaw": Profile.BATTLE_YAW}, true)
	_diorama.apply_camera_pose(pose)


func _start_words() -> void:
	hud.show()
	_show_next_word()


func _refresh() -> void:
	super._refresh()
	var remaining := maxi(0, _total_words() - correct)
	(hud as DioramaHUD).show_boss_health(roundi(boss_strength * remaining / float(_total_words())), boss_strength)


func _apply_view_settings(values: Dictionary) -> void:
	_camera_lab.show_fitted_fov(_diorama.apply_view_settings(values))


func _open_camera() -> void:
	set_physics_process(false)
	arena.walk = Vector2.ZERO
	hud._touches.clear()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	_camera_lab.open("Продолжить бой", true)


func _close_camera() -> void:
	_camera_lab.persist()
	_camera_lab.hide()
	hud.process_mode = Node.PROCESS_MODE_INHERIT
	set_physics_process(true)
