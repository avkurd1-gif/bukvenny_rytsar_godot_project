extends SceneTree

const Lab := preload("res://scripts/battle_lab/battle_lab.gd")
var lab: Lab
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(420, 820)
	change_scene_to_file("res://scenes/experiments/BattleLab.tscn")
	await scene_changed
	lab = current_scene
	await physics_frame
	lab.view.mode_pick.select(1)
	lab.view.enemy_pick.select(0)
	lab.view._patterns_for(0)
	lab.view.pattern_pick.select(1)
	lab.view._start()
	await _wait_for(Lab.Phase.HUNT)
	_check(lab.view.arena.runes.size() == 3 and lab.view.status.text == "С_БАКА", "runes and readable masked word share the arena")
	_check(lab.view.arena.bullets.is_empty() and not lab.view.word_box.visible, "first volley leaves time to see the runes")
	await _walk_to(_rune(lab.question["answers"][0]))
	_check(lab.phase == Lab.Phase.STRIKE, "a touch-controlled knight actually collects the right rune")
	await _wait_for(Lab.Phase.HUNT)
	_check(lab.enemy_hp == 15 and lab.light >= 1, "correct rune produces sword damage and Light")

	var mistaken_word: String = lab.question["fullWord"]
	var wrong := ""
	for letter: String in lab.question["options"]:
		if letter != lab.question["answers"][0]:
			wrong = letter
			break
	var hp_before := lab.hero_hp
	lab.view.arena.knight.position = _rune(wrong)
	await _wait_for(Lab.Phase.REVEAL)
	_check(lab.hero_hp == hp_before and lab.errors == 1, "wrong rune gives feedback without automatic damage")
	_check(lab.view.prompt.text == mistaken_word and lab.words.reviews.has(mistaken_word), "the correct spelling is shown and queued")

	await _wait_for(Lab.Phase.HUNT)
	var old_word: String = lab.question["fullWord"]
	var first_wave := lab.view.arena.duration
	for frame: int in range(400):
		if lab.view.arena.elapsed > first_wave + 0.6:
			break
		await physics_frame
	_check(lab.phase == Lab.Phase.HUNT and lab.view.arena.elapsed > first_wave + 0.6, "a wave can repeat while the player decides")
	_check(lab.view.arena.runes.size() == 3 and lab.question["fullWord"] == old_word, "the wave preserves the question and all runes")
	lab.view.arena.knight.position = _rune(lab.question["answers"][0])
	await _wait_for(Lab.Phase.VICTORY)
	_check(lab.enemy_hp == 0 and not lab.view.arena.active, "the second correct rune wins")
	lab.restart_enemy()
	await _wait_for(Lab.Phase.HUNT)
	_check(lab.enemy_hp == 30 and lab.view.arena.runes.size() == 3, "restarting keeps mode B")
	lab.hero_hp = 5
	lab.view.arena.puddles.append({"position": lab.view.arena.knight.position, "time": 1.0})
	await _wait_for(Lab.Phase.DEFEAT)
	_check(lab.hero_hp == 0 and lab.view.arena.runes.is_empty(), "a real collision can end the hunt")
	print("PASS: hunt mode, touch pickup, feedback, repeating wave, victory and defeat" if failures == 0 else "FAILURES %s" % failures)
	quit(failures)


func _rune(letter: String) -> Vector2:
	for rune: Dictionary in lab.view.arena.runes:
		if rune["letter"] == letter:
			return rune["position"]
	_check(false, "rune is present")
	return Vector2.ZERO


func _walk_to(target: Vector2) -> void:
	var offset_x := target.x - lab.view.arena.knight.position.x
	if absf(offset_x) > 3.0:
		var horizontal := "right" if offset_x > 0 else "left"
		_touch(horizontal, true)
		for frame: int in range(100):
			if absf(target.x - lab.view.arena.knight.position.x) <= 3.0:
				break
			await physics_frame
		_touch(horizontal, false)
	_touch("up", true)
	for frame: int in range(100):
		if lab.phase != Lab.Phase.HUNT:
			break
		await physics_frame
	_touch("up", false)


func _touch(key: String, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.pressed = pressed
	event.position = lab.view._inputs[key].get_global_rect().get_center()
	root.push_input(event, true)


func _wait_for(wanted: int) -> void:
	for frame: int in range(160):
		if lab.phase == wanted:
			return
		await physics_frame
	_check(false, "expected phase %s, got %s" % [wanted, lab.phase])


func _check(ok: bool, subject: String) -> void:
	if not ok:
		printerr("FAIL: ", subject)
		failures += 1
