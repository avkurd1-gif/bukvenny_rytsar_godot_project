extends SceneTree

const Duel := preload("res://scripts/battle_lab/inkling_duel.gd")
const Intro := preload("res://scripts/battle_lab/lab_duel_intro.gd")
const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const Lab := preload("res://scripts/battle_lab/battle_lab.gd")
const State := Duel.State
const DELTA := 1.0 / 60.0

var failures := 0
var duel: Duel
var shield_contacts := 0
var blackouts := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(844, 390)
	change_scene_to_file("res://scenes/experiments/BattleLab.tscn")
	await scene_changed
	var lab := current_scene as Lab
	await process_frame
	_check(lab.view.enemy_pick.item_count == 5 and lab.view.enemy_pick.get_item_text(0) == "Кляксёныш — у таверны",
		"the lab offers one Inkling and four separate bosses")
	for node: Node in lab.view.menu.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == "Начать бой":
			await _click(button)
			break
	duel = lab.inkling
	_check(duel != null and not lab.view.visible, "the menu launches the top-down duel")
	if duel == null:
		quit(1)
		return
	duel.intro.shield_contact.connect(func() -> void:
		shield_contacts += 1
		_check(duel.intro._knight_frame() == Sprites.Pose.SWING,
			"the blow lands during the approved raised-shield pose")
	)
	duel.intro.black_reached.connect(func() -> void: blackouts += 1)
	while duel.intro.elapsed < 2.90:
		await physics_frame
	duel.answer("О")
	_check(duel.state == State.INTRO and not duel.arena.visible and not duel.hud.visible
		and shield_contacts == 0 and duel.correct == 0 and duel.intro._knight_frame() == Sprites.Pose.IDLE,
		"the first three seconds use the approved idle pose and cannot accept answers")
	while duel.intro.elapsed < Intro.FADE_START + .20:
		await physics_frame
	_check(duel.intro.visible and shield_contacts == 1 and not duel.arena.visible,
		"shield contact occurs once before the screen finishes darkening")
	while duel.intro.elapsed < Intro.BLACK_TIME + .06:
		await physics_frame
	_check(blackouts == 1 and duel.arena.visible and duel.intro.visible and duel.state == State.INTRO,
		"the top-down arena takes over under the blackout")
	await _wait(State.WORD)
	_check(not duel.intro.visible and duel.health == 100 and not duel.arena.active,
		"the first word opens at full health after the fade")
	_check(duel.hud._word_tiles.is_visible_in_tree() and duel.hud._word_tiles.get_global_rect().end.y < duel.arena._origin.y,
		"the word uses the upper row above the field")
	var missed: String = duel.question["fullWord"]
	for letter: String in duel.question["options"]:
		if letter != duel.question["answers"][0]:
			duel.answer(letter)
			break
	_check(duel.state == State.REVEAL and duel.words.reviews.has(missed), "wrong spelling is shown and queued")
	_check("".join(duel.hud._word_tiles.glyphs) == missed and duel.hud._correction.visible
		and duel.hud._correction.text.ends_with(duel.question["answers"][0]), "mistake reveals the full word and correct letter")
	for frame: int in range(3):
		await process_frame
	_check(duel.hud._correction.get_global_rect().end.y < duel.arena._origin.y,
		"correction fits beside the upper word row after the answer buttons hide")
	await _wait(State.DODGE)
	_check(duel.hud._word_tiles.is_visible_in_tree() and not duel.hud._correction.visible,
		"the word stays in place through defense")
	_check(duel.health == 100 and duel.correct == 0 and duel.arena.cues[0]["speed"] == 1.0, "mistake preserves health and starting speed")
	_check(duel.arena.cues.filter(duel.arena.has_preview).size() == 1, "only the first shot is marked when opening with a mistake")
	var origin := duel.arena.knight.position
	_touch("right", true)
	for frame: int in range(10):
		await physics_frame
	_check(duel.arena.knight.position.x > origin.x + 20.0, "screen arrow moves the knight")
	_touch("right", false)
	await physics_frame
	_check(duel.hud.direction().is_zero_approx(), "touch release stops movement")
	await _wait(State.WORD)

	duel.health = 1000
	for count: int in range(1, 13):
		duel.answer(duel.question["answers"][0])
		_check(duel.state == State.SHOT and duel.correct == count, "correct letter starts ranged strike")
		_check(duel.hud._word_tiles.highlights.has(duel.question["word"].find("_")), "restored letter has a gold accent")
		if count == 12:
			await _wait(State.ENEMY_DEFEAT)
			_check(not duel.arena.active and duel.arena.defeat_progress < 1.0 and not duel.hud._word_panel.visible,
				"the ink collapse has the arena to itself before results")
			await _wait(State.WON)
			break
		await _wait(State.DODGE)
		_check(duel.phase_index == mini(2, floori((count - 1) / 4.0)), "the wave belongs to the answered word's phase")
		var previews := duel.arena.cues.filter(duel.arena.has_preview)
		_check(previews.size() == (1 if count > 1 and count % 4 == 1 else 0), "only the first shot of each phase is marked")
		_check(is_equal_approx(duel.arena.cues[0]["speed"], 1.0 + .03 * count), "each correct answer adds exactly 3 percent")
		await _wait(State.WORD)
		_check(duel.phase_index == mini(2, floori(count / 4.0)), "next word opens the next phase after four correct answers")
		if count == 2:
			_check(duel.question["fullWord"] == missed, "word returns after two other questions")
		if count == 5:
			for letter: String in duel.question["options"]:
				if letter != duel.question["answers"][0]:
					duel.answer(letter)
					break
			await _wait(State.DODGE)
			_check(not duel.arena.cues.any(duel.arena.has_preview) and is_equal_approx(duel.arena.cues[0]["speed"], 1.15),
				"a later mistake neither restores trajectories nor increases speed")
			await _wait(State.WORD)
	_check(duel.state == State.WON and duel.correct == 12 and not duel.arena.active and duel.arena.defeat_progress == 1.0,
		"twelfth answer wins after the puddle forms")
	await _click(duel.hud._restart)
	await _wait(State.WORD)
	_check(duel.correct == 0 and duel.health == 100 and duel.phase_index == 0 and duel.arena.defeat_progress == 0.0,
		"restart resets the encounter and clears the puddle")
	duel.answer(duel.question["answers"][0])
	await _wait(State.DODGE)
	duel.health = 1
	await _wait(State.LOST)
	_check(duel.hits == 1 and not duel.arena.active, "real collision causes defeat")
	_check_routes()
	duel.lab_requested.emit()
	_check(lab.inkling == null and lab.view.menu.is_visible_in_tree() and lab.view.enemy_pick.item_count == 5,
		"return restores the single-Inkling menu")
	lab.start_inkling()
	lab.open_menu()
	_check(lab.inkling == null and lab.phase == Lab.Phase.MENU, "the introduction can be cancelled")
	_check_options(lab)
	print("PASS: single Inkling, pixel intro, touch, three phases, review, outcomes and all six dodge patterns" if not failures else "FAILURES %d" % failures)
	quit(failures)


func _check_options(lab: Lab) -> void:
	lab.view.tempo_pick.select(0)
	lab.view.immortal_toggle.button_pressed = true
	for index: int in lab.view.enemy_pick.item_count:
		lab.view.select_encounter(index)
		_check(lab.view.tempo_pick.is_visible_in_tree() and lab.view.immortal_toggle.is_visible_in_tree(),
			"speed and god mode are visible for enemy %d" % index)
		if index == 1:
			continue
		lab.view._start()
		if index == lab.view.SLOVOZHOR_INDEX:
			var boss := lab.slovozhor
			boss._enter(boss.State.COLLECT)
			boss._hit(20)
			_check(is_equal_approx(boss.arena.tempo, .65) and boss.health == 100 and boss.hits == 1,
				"Slovozhor uses the chosen speed and god mode")
		else:
			var rival := lab.inkling
			rival._enter(State.DODGE)
			rival._hit(20)
			_check(is_equal_approx(rival.arena.tempo, .65) and rival.health == 100 and rival.hits == 1,
				"enemy %d uses the chosen speed and god mode" % index)
		lab.open_menu()


func _check_routes() -> void:
	var arena := duel.arena
	for phase: Dictionary in duel.config["phases"]:
		var seconds := float(phase["duration"])
		for pattern: Dictionary in phase["patterns"]:
			var passed := false
			for candidate: int in range(50):
				arena.start(duel._settings, pattern, {"speed": 1.33}, seconds, false)
				var fired := false
				for frame: int in range(ceil(seconds / DELTA) + 1):
					var time := frame * DELTA
					var target := Vector2(.5 + .32 * sin((time + candidate * .14) * (1.7 + candidate % 6 * .2)), .27 + (candidate % 5) * .14)
					var axis := (target * arena.bounds.size - arena.knight.position) / (float(duel.config["hero"]["speed"]) * DELTA)
					arena.advance(DELTA, axis, false)
					fired = fired or not arena.bullets.is_empty()
					if arena.hit_count > 0 or not arena.active:
						break
				if fired and arena.hit_count == 0 and not arena.active:
					passed = true
					break
			_check(passed, "damage-free route in " + String(phase["name"]))
	var final_phase: Dictionary = duel.config["phases"].back()
	for pattern: Dictionary in final_phase["patterns"]:
		arena.start(duel._settings, pattern, {"speed": 1.0}, float(final_phase["duration"]), false)
		arena._launch(arena.cues.back())
		_check(arena.bullets.size() == 4, "the fan fires only along its four marked rays")
	arena.stop()


func _wait(expected: int) -> void:
	for frame: int in range(580):
		if duel.state == expected:
			return
		await physics_frame
	_check(false, "expected %s, got %s" % [State.keys()[expected], State.keys()[duel.state]])


func _touch(key: String, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 4
	event.pressed = pressed
	event.position = duel.hud._buttons[key].get_global_rect().get_center()
	root.push_input(event, true)


func _click(button: Button) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		root.push_input(event, true)
		await process_frame


func _check(ok: bool, subject: String) -> void:
	if not ok:
		printerr("FAIL: ", subject)
		failures += 1
