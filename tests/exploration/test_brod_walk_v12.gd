extends SceneTree

const WALK := "res://scenes/exploration/TikhiyBrodWalk.tscn"
const COMIC := "res://scenes/story/TikhiyBrodComic.tscn"
const BATTLE := "res://scenes/battle/TikhiyBrodDuel.tscn"
const LEGACY_BATTLE := "res://scenes/battle/Battle.tscn"
const MAP := "res://scenes/map/WorldMap.tscn"
const State := preload("res://scripts/game_state.gd")
const Duel := preload("res://scripts/battle_lab/inkling_duel.gd")
const Fight := Duel.State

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
	_check(walk.hero.visual.texture.atlas.get_size() == Vector2(832, 512), "the pixel-grid eight-row sprite atlas is active")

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
	for page: int in range(current_scene.pages.size() - 1):
		current_scene.next.pressed.emit()
	_check(current_scene.first_enemy.visible and not current_scene.trio.visible, "the last panel shows one new Inkling")
	var previous_size := root.content_scale_size
	var previous_aspect := root.content_scale_aspect
	current_scene.next.pressed.emit()
	await scene_changed
	var battle := current_scene as Duel
	_check(current_scene.scene_file_path == BATTLE and state.get_brod_checkpoint() == State.BrodCheckpoint.BATTLE,
		"the final comic panel launches the Battle Lab native duel")
	if battle == null:
		quit(1)
		return
	await _play_battle(battle, state)
	if battle.state != Fight.WON:
		quit(1)
		return
	battle.hud._restart.pressed.emit()
	await scene_changed
	_check(root.content_scale_size == previous_size and root.content_scale_aspect == previous_aspect,
		"leaving the duel restores the campaign layout")
	_check(current_scene.scene_file_path == COMIC and state.get_brod_checkpoint() == State.BrodCheckpoint.DEPARTURE,
		"the existing victory checkpoint still opens the departure comic")
	await _advance_comic()
	_check(current_scene.scene_file_path == MAP and state.is_stage_unlocked(2), "the story continues on the world map")
	current_scene.get_node("MapLayers/RuntimeStageButton_2").pressed.emit()
	await scene_changed
	_check(current_scene.scene_file_path == LEGACY_BATTLE, "the next chapter still opens the campaign battle scene")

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
	print("PASS: map, native v12 walk, both comics, one Inkling, touch, defeat, twelve correct answers, original stage two and old checkpoints" if failures == 0 else "FAILURES %d" % failures)
	quit(failures)


func _play_battle(battle: Duel, state: State) -> void:
	_check(battle.intro.visible and not battle.arena.visible and root.content_scale_size == Duel.VIEW_SIZE,
		"the campaign uses the original profile intro and stable landscape canvas")
	var guard_frames: Array[int] = []
	battle.intro.shield_contact.connect(func() -> void: guard_frames.append(battle.intro._knight_frame()))
	if not await _wait_battle(battle, Fight.WORD):
		return
	_check(guard_frames == [Duel.Intro.Sprites.Pose.SWING] and battle.hud._word_tiles.visible,
		"the shield blocks in profile before the word appears above the top-down field")
	var correct_letter: String = battle.question["answers"][0]
	for letter: String in battle.question["options"]:
		if letter != correct_letter:
			battle.answer(letter)
			break
	_check(battle.state == Fight.REVEAL and battle.health == 100 and battle.hud._correction.text.ends_with(correct_letter),
		"wrong answer shows the right letter and does not take health")
	if not await _wait_battle(battle, Fight.DODGE):
		return
	var before := battle.arena.knight.position
	_fight_touch(battle, true)
	await _frames(10)
	_fight_touch(battle, false)
	_check(battle.arena.knight.position.x > before.x + 20.0 and battle.hud.direction() == Vector2.ZERO,
		"touch holds and releases movement during the counterattack")
	battle.health = 1
	if not await _wait_battle(battle, Fight.LOST):
		return
	_check(state.get_brod_checkpoint() == State.BrodCheckpoint.BATTLE and not state.is_stage_unlocked(2),
		"defeat preserves the battle checkpoint and keeps the next stage locked")
	battle.hud._restart.pressed.emit()
	_check(battle.state == Fight.INTRO and battle.health == 100 and battle.correct == 0, "retry replays the intro at full health")

	# Complete the word loop without letting a standing test knight end the scene early.
	battle.immortal = true
	for turn: int in range(12):
		if not await _wait_battle(battle, Fight.WORD):
			return
		_check(battle.phase_index == floori(turn / 4.0), "every four correct words change the duel phase")
		battle.answer(battle.question["answers"][0])
		_check(battle.hud._word_tiles.highlights.has(battle.question["word"].find("_")), "the correct letter lights up gold")
	if not await _wait_battle(battle, Fight.WON):
		return
	_check(battle.correct == 12 and battle.arena.defeat_progress == 1.0 and battle.hud._restart.text == "Продолжить",
		"the single Inkling dissolves into a puddle before showing Continue")
	var saved := ConfigFile.new()
	_check(saved.load(State.SAVE_PATH) == OK and saved.get_value("tikhiy_brod", "checkpoint") == State.BrodCheckpoint.DEPARTURE,
		"winning persists the epilogue checkpoint before the player continues")


func _wait_battle(battle: Duel, expected: int) -> bool:
	for frame: int in range(600):
		if battle.state == expected:
			return true
		await physics_frame
	_check(false, "expected %s, got %s" % [Fight.keys()[expected], Fight.keys()[battle.state]])
	return false


func _fight_touch(battle: Duel, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 4
	event.pressed = pressed
	event.position = battle.hud._buttons["right"].get_global_rect().get_center()
	root.push_input(event, true)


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
