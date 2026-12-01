extends SceneTree

const Duel := preload("res://scripts/battle_lab/inkling_duel.gd")
const State := Duel.State
const SCENE := preload("res://scenes/experiments/InklingDuel.tscn")
const DELTA := 1.0 / 60.0

var failures := 0
var duel: Duel


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(844, 390)
	duel = SCENE.instantiate()
	root.add_child(duel)
	await _wait(State.WORD)
	var missed: String = duel.question["fullWord"]
	for letter: String in duel.question["options"]:
		if letter != duel.question["answers"][0]:
			duel.answer(letter)
			break
	_check(duel.state == State.REVEAL and duel.words.reviews.has(missed), "wrong spelling is shown and queued")
	await _wait(State.DODGE)
	_check(duel.health == 100 and duel.correct == 0 and duel.arena.cues[0]["speed"] == 1.0, "mistake preserves health and starting speed")
	_check(duel.arena.show_tracks, "first word shows the trajectories even after a mistake")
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
		if count == 12:
			await _wait(State.WON)
			break
		await _wait(State.DODGE)
		_check(duel.phase_index == mini(2, floori((count - 1) / 4.0)), "the wave belongs to the answered word's phase")
		_check(duel.arena.show_tracks == (count % 4 == 1), "only the first word of each phase shows trajectories")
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
			_check(not duel.arena.show_tracks and is_equal_approx(duel.arena.cues[0]["speed"], 1.15),
				"a later mistake neither restores trajectories nor increases speed")
			await _wait(State.WORD)
	_check(duel.state == State.WON and duel.correct == 12 and not duel.arena.active, "twelfth answer wins without another wave")
	duel.restart()
	await _wait(State.WORD)
	_check(duel.correct == 0 and duel.health == 100 and duel.phase_index == 0, "restart resets the encounter")
	duel.answer(duel.question["answers"][0])
	await _wait(State.DODGE)
	duel.health = 1
	await _wait(State.LOST)
	_check(duel.hits == 1 and not duel.arena.active, "real collision causes defeat")
	_check_routes()
	print("PASS: touch controls, progress, speed, review, outcomes and all six dodge patterns" if not failures else "FAILURES %d" % failures)
	quit(failures)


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


func _check(ok: bool, subject: String) -> void:
	if not ok:
		printerr("FAIL: ", subject)
		failures += 1
