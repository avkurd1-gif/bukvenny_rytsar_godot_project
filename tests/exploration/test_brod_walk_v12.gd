extends SceneTree

const WALK := "res://scenes/exploration/TikhiyBrodWalk.tscn"
const COMIC := "res://scenes/story/TikhiyBrodComic.tscn"
const BATTLE := "res://scenes/battle/Battle.tscn"
const MAP := "res://scenes/map/WorldMap.tscn"
const State := preload("res://scripts/game_state.gd")

var failures := 0
var walk: Variant


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var state := root.get_node("GameState") as State
	change_scene_to_file(MAP)
	await scene_changed
	current_scene.get_node("MapLayers/RuntimeStageButton_1").pressed.emit()
	await scene_changed
	_check(current_scene.scene_file_path == COMIC, "the first map stop opens the existing introductory comic")
	await _advance_comic()
	walk = current_scene if current_scene.scene_file_path == WALK else null
	if walk == null:
		_check(false, "the introduction leads to the native v12 scene")
		quit(1)
		return
	_check(walk.hero.position.is_equal_approx(Vector3(0, 0, 13.7)), "new progress starts at the village entrance")
	_check(walk._waters.size() == 11 and walk.get_node("Collisions").get_child_count() == 38,
		"the GLB route retains the reference assets, puddles and physical obstacles")
	_check(walk.hero.visual.texture.atlas.get_size() == Vector2(1664, 1024), "the original eight-row sprite atlas is active")

	_tap(&"pause")
	_check(paused and walk.hud.blocked, "the mobile pause button freezes the route")
	walk.hud.continue_button.pressed.emit()
	_check(not paused, "the existing pause menu resumes the walk")

	root.size = Vector2i(390, 844)
	await _frames(3)
	_check(walk.camera.fov > walk.camera_fov and walk.hud.targets[&"right"].get_global_rect().has_area(),
		"portrait recomputes the camera and preserves touch controls")
	_send(&"right", 0, true)
	await _frames(45)
	_check(walk.hero.position.z < Vector3(0, 0, 13.7).z - 1.6 and walk.hero.facing == 3 and walk.hero._walking,
		"holding right moves laterally across the camera and plays the corresponding row")
	_send(&"right", 0, false)
	await _frames(2)
	var stopped: Vector3 = walk.hero.position
	await _frames(10)
	_check(walk.hero.position.is_equal_approx(stopped) and not walk.hero._walking,
		"letting go stops motion and switches back to idle")

	# Press against the physical road boundary. Rotate back and follow the street to the tavern.
	_send(&"down", 0, true)
	await _frames(160)
	_send(&"down", 0, false)
	_check(walk.hero.position.x <= 5.11 and walk.hero.position.x > 4.0, "roadside collider stops the knight")
	_send(&"up", 0, true)
	await _frames(112)
	_send(&"up", 0, false)

	root.size = Vector2i(1280, 720)
	await _frames(3)
	_send(&"right", 0, true)
	for frame: int in range(500):
		if walk.hero.position.z < -5.4:
			break
		await physics_frame
	_send(&"right", 0, false)
	_send(&"up", 0, true)
	for frame: int in range(120):
		if walk.near_tavern:
			break
		await physics_frame
	_send(&"up", 0, false)
	_check(walk.near_tavern and walk.hud.targets[&"action"].visible, "both mobile directions reach the tavern prompt")
	_check(state.get_brod_checkpoint() == State.BrodCheckpoint.TAVERN, "arrival updates the existing checkpoint")
	if not walk.near_tavern:
		quit(1)
		return
	_tap(&"action")
	await scene_changed
	_check(current_scene.scene_file_path == COMIC and state.get_brod_checkpoint() == State.BrodCheckpoint.TAVERN_COMIC,
		"the tavern uses the existing comic instead of opening another combat scene")
	await _advance_comic()
	_check(current_scene.scene_file_path == BATTLE and state.get_brod_checkpoint() == State.BrodCheckpoint.BATTLE,
		"the final comic panel enters the existing word battle")
	state.complete_current_stage()
	state.open_tikhiy_brod()
	await scene_changed
	_check(current_scene.scene_file_path == COMIC and state.get_brod_checkpoint() == State.BrodCheckpoint.DEPARTURE,
		"the existing victory checkpoint still opens the departure comic")
	await _advance_comic()
	_check(current_scene.scene_file_path == MAP and state.is_stage_unlocked(2), "the story continues on the world map")

	state.start_brod_replay(State.BrodCheckpoint.FORK)
	state.open_tikhiy_brod()
	await scene_changed
	_check(current_scene.scene_file_path == WALK and current_scene.hero.position.z > 0.9,
		"a saved fork checkpoint resumes on the street")
	state.start_brod_replay(State.BrodCheckpoint.TAVERN)
	state.open_tikhiy_brod()
	await scene_changed
	_check(current_scene.scene_file_path == WALK and current_scene.hero.position.z < -5.0,
		"a saved tavern checkpoint resumes near the door")
	print("PASS: map, intro, 3D walk, portrait and touch, collisions, old checkpoints, tavern comic, Battle.tscn and departure" if failures == 0 else "FAILURES %d" % failures)
	quit(failures)


func _advance_comic() -> void:
	var pages: int = current_scene.pages.size()
	for index: int in range(pages):
		current_scene.next.pressed.emit()
	await scene_changed


func _tap(key: StringName) -> void:
	_send(key, 0, true)
	_send(key, 0, false)


func _send(key: StringName, finger: int, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = finger
	touch.pressed = pressed
	touch.position = walk.hud.targets[key].get_global_rect().get_center()
	root.push_input(touch, true)


func _frames(count: int) -> void:
	for frame: int in range(count):
		await physics_frame


func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL: ", message)
		failures += 1
