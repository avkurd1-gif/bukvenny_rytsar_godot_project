extends SceneTree

const Lab := preload("res://scripts/battle_lab/battle_lab.gd")
const Duel := preload("res://scripts/battle_lab/inkling_duel.gd")
const Intro := preload("res://scripts/battle_lab/lab_duel_intro.gd")
const Arena := preload("res://scripts/battle_lab/putanik_arena.gd")
const Fighter := preload("res://scripts/battle_lab/putanik_fighter_art.gd")
const STEP := 1.0 / 60.0

var failures := 0
var duel: Duel


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/experiments/BattleLab.tscn")
	await scene_changed
	var lab := current_scene as Lab
	_check(is_equal_approx(lab.view.battle_tempo(), 1.0), "standard tempo is selected by default")
	lab.view.enemy_pick.select(lab.view.PUTANIK_INDEX)
	lab.view._start()
	duel = lab.inkling
	if not is_instance_valid(duel):
		printerr("FAIL: Putanik menu entry")
		quit(1)
		return
	_check(duel.intro.place == Intro.Place.CELLAR and not duel.arena.visible, "profile intro precedes top-down combat")
	await _wait(Duel.State.WORD)
	_check(duel.question["word"] == "К_ПЮШОН" and duel.arena.visible, "cellar word cycle opens")
	var wrong: String = duel.question["options"].filter(func(option: String) -> bool: return option != "А")[0]
	duel.answer(wrong)
	_check(duel.state == Duel.State.REVEAL and duel.health == 100 and duel.correct == 0, "misspelling permits defense")
	await _wait(Duel.State.DODGE)
	_check(duel.arena.cues.filter(duel.arena.has_preview).size() == 1, "the opening spell has the only full preview")
	while duel.arena.elapsed < .7 and duel.state == Duel.State.DODGE:
		await physics_frame
	var cue: Dictionary = duel.arena.cues[0]
	_check(cue["announced"] and cue["center"] == duel.arena.knight.position and duel.health == 100,
		"seal locks before impact")
	while duel.arena.elapsed < 1.19 and duel.state == Duel.State.DODGE:
		await physics_frame
	_check(duel.health == 88 and duel.speed_multiplier() == 1.0, "only the armed seal deals damage")
	await _wait(Duel.State.WORD)
	_check(duel.arena.hazards.areas.is_empty(), "damage zones clear before spelling")
	_check_routes()
	duel.health = 1000
	for answer: int in range(12):
		_check(duel.phase_index == floori(answer / 4.0), "four answers per phase")
		duel.answer(duel.question["answers"][0])
		await _wait(Duel.State.WON if answer == 11 else Duel.State.DODGE)
		if answer < 11:
			_check(duel.arena.cues.filter(duel.arena.has_preview).size() == (1 if answer in [4, 8] else 0),
				"only the opening spell of a new phase has a full preview")
			await _wait(Duel.State.WORD)
	_check(duel.correct == 12 and not duel.arena.active and duel.arena.defeat_progress == 1.0
		and Fighter.defeat_pose(.32) == 8 and Fighter.defeat_pose(duel.arena.defeat_progress) == 24,
		"the final strike ends with the kneeling wizard's face revealed")
	duel.restart()
	_check(duel.health == 100 and duel.intro.place == Intro.Place.CELLAR and duel.state == Duel.State.INTRO
		and duel.arena.defeat_progress == 0.0,
		"replay restores the introductory duel")
	lab.open_menu()
	_check_tempo(lab)
	print("PASS: Putanik intro, three phases, twelve words, six dodge routes, victory and replay" if not failures
		else "FAILURES %d" % failures)
	quit(failures)


func _check_tempo(lab: Lab) -> void:
	for index: int in [0, lab.view.tempo_pick.item_count - 1]:
		lab.view.tempo_pick.select(index)
		lab.view._start()
		var field := lab.inkling.arena
		var rate := lab.view.battle_tempo()
		_check(is_equal_approx(field.tempo, rate), "selected tempo reaches the arena")
		lab.inkling.set_physics_process(false)
		lab.inkling._begin_wave()
		field.advance(.2, Vector2.RIGHT, false)
		var expected_x := field.bounds.get_center().x + float(lab.inkling.config["hero"]["speed"]) * .2
		_check(is_equal_approx(field.knight.position.x, expected_x), "tempo preserves movement")
		_check(is_equal_approx(field.elapsed, .2 * rate), "counterattack advances at the selected tempo")
		_check(is_equal_approx(field.time_left(), field.duration / rate - .2), "timer shows real seconds")
		lab.inkling.restart()
		_check(is_equal_approx(field.tempo, rate), "replay keeps the selected tempo")
		lab.open_menu()


func _check_routes() -> void:
	var field := Arena.new()
	root.add_child(field)
	_check_staff(field)
	for phase: Dictionary in duel.config["phases"]:
		for pattern: Dictionary in phase["patterns"]:
			var safe := false
			for route: int in range(56):
				var duration := float(phase["duration"])
				field.start(duel._settings, pattern, {"speed": 1.288}, duration, false)
				for frame: int in range(ceili(duration / STEP) + 2):
					var time := frame * STEP
					var x := .5 + .30 * sin(time * (.75 + .09 * (route % 9)) + route * .45)
					var goal := Vector2(x, .32 + (route % 6) * .10) * field.bounds.size
					field.advance(STEP, (goal - field.knight.position) / (285.0 * STEP), false)
					if not field.active or field.hit_count > 0:
						break
				if not field.active and field.hit_count == 0:
					safe = true
					break
			_check(safe, "safe route for %s" % phase["name"])
	field.queue_free()


func _check_staff(field: Arena) -> void:
	var phase: Dictionary = duel.config["phases"][2]
	field.start(duel._settings, phase["patterns"][0], {"speed": 1.0}, float(phase["duration"]), false)
	var ring := field.cues[1]
	field.cues.clear()
	field._launch(ring)
	_check(is_equal_approx(field._enemy_feet().x, field.bounds.get_center().x), "Putanik is centered")
	_check(field.bullets.size() == 4, "four shots leave the staff")
	for bullet: Dictionary in field.bullets:
		var point: Vector2 = bullet["position"]
		var velocity: Vector2 = bullet["velocity"]
		_check(point.is_equal_approx(field._shot_origin()) and velocity.y > 0.0, "shot starts at the tip and travels into the arena")
	field.advance(STEP, Vector2.ZERO, false)
	_check(field.bullets.size() == 4, "shots above the arena remain visible")


func _wait(expected: int) -> void:
	for frame: int in range(600):
		if duel.state == expected:
			return
		await physics_frame
	_check(false, "timed out waiting for duel state %d" % expected)


func _check(passed: bool, description: String) -> void:
	if not passed:
		printerr("FAIL: ", description)
		failures += 1
