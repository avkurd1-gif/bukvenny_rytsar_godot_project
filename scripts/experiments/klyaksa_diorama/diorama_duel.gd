extends "res://scripts/battle_lab/klyaksa_duel.gd"

signal opening_frame_ready

const DioramaHUD := preload("res://scripts/experiments/klyaksa_diorama/diorama_hud.gd")
const CameraLab := preload("res://scripts/experiments/klyaksa_diorama/camera_lab.gd")
const DioramaArena := preload("res://scripts/experiments/klyaksa_diorama/diorama_arena.gd")
const BossSprite := preload("res://scripts/experiments/klyaksa_diorama/boss_sprite.gd")
const Profile := preload("res://scripts/experiments/diorama/diorama_profile.gd")
# At 22° the crest clears the ink and the full moon clears the top bar.
const LAKE_OPENING_PITCH := 22.0
const PHASE_TWO_SPLASH_COUNT := 2
const PHASE_TWO_DROP_SCALE := 1.25
const PHASE_TWO_LAST_STRIKE := 6.05
const PHASE_TWO_DURATION := 7.55
const PHASE_THREE_DROPS := 12

var open_camera_first := false
var miniature := false
var _camera_lab: CameraLab
var _preflight := false
var _resume_physics := true
var _arrival: Tween


func _ready() -> void:
	if miniature:
		(arena as DioramaArena).enable_miniature()
	super._ready()
	var display := hud as DioramaHUD
	display.camera_requested.connect(_open_camera)
	_camera_lab = CameraLab.new()
	if miniature:
		_camera_lab.extended_diorama = true
		_camera_lab.battle_overrides = Profile.LAKE_CAMERA.merged(Profile.LAKE_IMAGE)
		_camera_lab.battle_save_path = "user://black_lake_miniature_camera.cfg"
		_camera_lab.battle_title = "Чёрное озеро · Диорама"
	_camera_lab.changed.connect(_apply_view_settings)
	_camera_lab.accepted.connect(_close_camera)
	_camera_lab.cancelled.connect(_cancel_camera)
	_camera_lab.left_lab.connect(_leave_camera)
	add_child(_camera_lab)
	_camera_lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if open_camera_first:
		_preflight = true
		intro.cancel()
		phase_index = boss.stage
		enemy_hp = boss.phase_hp(phase_index)
		_reveal_arena()
		hud.show_for_intro()
		_refresh()
		_open_camera()
	elif miniature and practice_phase < 0:
		_start_arrival(true)


func restart() -> void:
	if _arrival != null and _arrival.is_valid():
		_arrival.kill()
	super.restart()
	if miniature and practice_phase < 0 and is_instance_valid(_camera_lab):
		_start_arrival(not visible)


func answer(letter: String) -> void:
	var waiting_for_answer := state == State.WORD
	super.answer(letter)
	if waiting_for_answer and (state == State.SHOT or state == State.REVEAL):
		arena.walk = Vector2.ZERO
		(arena as DioramaArena).lake.face_enemy()


func _start_arrival(first_entry := false) -> void:
	intro.cancel()
	phase_index = boss.stage
	enemy_hp = boss.phase_hp(phase_index)
	_reveal_arena()
	_refresh()
	var battle := arena as DioramaArena
	var actor := battle.lake.actor as BossSprite
	actor.opening_attack_time = INF
	_camera_lab._apply(_camera_lab.values.merged(Profile.BATTLE_ANGLES, true))
	_apply_arrival_pose(0.0)
	var arrival := create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	arrival.pause()
	arrival.tween_interval(Profile.OPENING_HOLD_TIME)
	arrival.tween_property(actor, "opening_attack_time", BossSprite.OPENING_ATTACK_TIME,
		BossSprite.OPENING_ATTACK_TIME).from(0.0).set_trans(Tween.TRANS_LINEAR)
	arrival.tween_callback(actor.set.bind("opening_attack_time", INF))
	arrival.tween_method(_apply_arrival_pose, 0.0, 1.0, Profile.ARRIVAL_TILT_TIME)
	arrival.tween_callback(_ask)
	_arrival = arrival
	var viewport_renders := DisplayServer.get_name() != "headless"
	if first_entry and viewport_renders:
		hide()
		# Draw the opening composition off-screen before handing over from the menu.
		battle.render_opening_frame()
		await RenderingServer.frame_post_draw
		if not is_inside_tree() or not arrival.is_valid():
			return
	if first_entry:
		show()
		opening_frame_ready.emit()
	if viewport_renders:
		# Start the clock only after the opening pose has appeared on screen.
		await RenderingServer.frame_post_draw
		if not is_inside_tree() or not arrival.is_valid():
			return
		battle.finish_opening_render()
	arrival.play()


func _apply_arrival_pose(progress: float) -> void:
	var field := arena as DioramaArena
	# Stage the intro with the reference lens, then ease back to the player's lens.
	var pose := _camera_lab.values.duplicate()
	pose["pitch"] = lerpf(LAKE_OPENING_PITCH, Profile.BATTLE_PITCH, progress)
	pose["yaw"] = Profile.BATTLE_YAW
	for key: String in ["distance", "fov", "height"]:
		pose[key] = lerpf(Profile.LAKE_CAMERA[key], _camera_lab.values[key], progress)
	field.lake.apply_camera_pose(pose, field.bounds, field.knight.radius)


func _load_config(lab_config: Dictionary) -> Dictionary:
	var data := super._load_config(lab_config)
	var radius := float(data["arena"]["projectile_radius"])
	data["phases"][1]["duration"] = PHASE_TWO_DURATION
	for pattern: String in data["phases"][1]["patterns"]:
		var steps: Array = data["patterns"][pattern]["steps"]
		var last_strike: Dictionary = steps.front().duplicate()
		last_strike["at"] = PHASE_TWO_LAST_STRIKE
		steps.append(last_strike)
		for step: Dictionary in steps:
			if step.has("splash"):
				step["splash"] = int(step["splash"]) * PHASE_TWO_SPLASH_COUNT
				step["splash_burst"] = PHASE_TWO_SPLASH_COUNT
				step["radius"] = radius * PHASE_TWO_DROP_SCALE
	for pattern: String in data["phases"][2]["patterns"]:
		for step: Dictionary in data["patterns"][pattern]["steps"]:
			if step.has("splash"):
				step["splash"] = PHASE_THREE_DROPS
	return data


func _open_camera() -> void:
	if _camera_lab.visible or (_arrival != null and _arrival.is_valid()):
		return
	_resume_physics = is_physics_processing()
	set_physics_process(false)
	arena.walk = Vector2.ZERO
	hud._touches.clear()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	_camera_lab.open("Начать бой" if _preflight else "Продолжить бой", _preflight)


func _apply_view_settings(settings: Dictionary) -> void:
	_camera_lab.show_fitted_fov((arena as DioramaArena).apply_view_settings(settings))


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


func _cancel_camera() -> void:
	if _preflight:
		_leave_camera()
	else:
		_close_camera()


func _refresh() -> void:
	super._refresh()
	(hud as DioramaHUD).show_boss_health(enemy_hp, boss.max_hp)
