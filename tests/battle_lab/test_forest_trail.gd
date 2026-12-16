extends SceneTree

const Lab := preload("res://scripts/battle_lab/battle_lab.gd")
const Trail := preload("res://scripts/experiments/forest/forest_trail.gd")
const Stage := Trail.Stage
const State := Trail.Klyaksa.State

var trail: Trail
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1024, 576)
	change_scene_to_file("res://scenes/experiments/BattleLab.tscn")
	await scene_changed
	var lab := current_scene as Lab
	lab.view.select_boss()
	lab.view.immortal_toggle.button_pressed = true
	lab.view._forest_button.pressed.emit()
	trail = lab.forest
	if trail == null:
		_check(false, "Klyaksa menu opens the forest")
		quit(1)
		return
	await _frames(8)
	await _capture("01-trail")
	_touch_up(true)
	await _frames(80)
	_touch_up(false)
	var stopped := trail.world.hero.position
	await _frames(12)
	_check(stopped.z < -2.0 and is_equal_approx(stopped.z, trail.world.hero.position.z),
		"holding and releasing the touch arrow walks and stops")
	_check(trail.world.hero.is_on_floor(), "the knight follows the ground collision")
	root.size = Vector2i(390, 844)
	await _frames(3)
	_check(root.content_scale_size == Trail.VIEW_SIZE and root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP,
		"rotating the window retains a stable camera frame")
	root.size = Vector2i(1024, 576)
	_touch_up(true)
	await _frames(1460)
	_touch_up(false)
	await _capture("02-shore")
	_touch_up(true)
	await _wait_stage(Stage.ARRIVAL, 420)
	_check(not trail.world.walking and trail.hud._chapter.visible, "the shore freezes exploration and opens the comic")
	await _frames(15)
	_check(trail._page == 0, "holding movement does not skip the comic")
	_touch_up(false)
	await _capture("03-comic")
	trail.hud._continue.pressed.emit()
	trail.hud._continue.pressed.emit()
	_check(trail.stage == Stage.BATTLE and trail.duel.state == State.INTRO and trail.duel.immortal,
		"comic hands off to the real lake intro and respects lab settings")
	var boss := trail.duel
	for round_index: int in range(12):
		for frame: int in range(850):
			if boss.state == State.WORD:
				break
			await physics_frame
		_check(boss.state == State.WORD, "battle accepts twelve words")
		if boss.state != State.WORD:
			break
		boss.answer(boss.question["answers"][0])
		if round_index in [0, 4, 8]:
			await _frames(121)
			await _capture("04-attack-%d" % boss.phase_index)
	await _wait_stage(Stage.AFTERMATH, 510)
	_check(trail.duel == null and trail.hud._chapter.visible, "true full victory returns to the epilogue")
	trail.hud._continue.pressed.emit()
	trail.hud._continue.pressed.emit()
	_check(trail.stage == Stage.EXIT and trail.world.walking, "the epilogue restores movement")
	_touch_up(true)
	await _wait_stage(Stage.FINISHED, 320)
	_check(trail.duel == null, "continuing past the lake never repeats the boss")
	trail.hud._continue.pressed.emit()
	_check(lab.forest == null and lab.view.menu.is_visible_in_tree(), "the forest returns to Battle Lab")
	print("PASS: forest touch, viewport, shore comic, twelve-word Klyaksa, epilogue and shoreline exit" if failures == 0 else "FAILURES %d" % failures)
	quit(failures)


func _capture(name: String) -> void:
	var folder := OS.get_environment("FOREST_CAPTURE_DIR")
	if folder.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join(name + ".png"))


func _wait_stage(expected: int, frames: int) -> void:
	for frame: int in range(frames):
		if trail.stage == expected:
			return
		await physics_frame
	_check(false, "expected %s, got %s" % [Stage.keys()[expected], Stage.keys()[trail.stage]])


func _touch_up(pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.pressed = pressed
	event.position = trail.hud._buttons["up"].get_global_rect().get_center()
	root.push_input(event, true)


func _frames(count: int) -> void:
	for frame: int in range(count):
		await physics_frame


func _check(ok: bool, subject: String) -> void:
	if not ok:
		printerr("FAIL: ", subject)
		failures += 1
