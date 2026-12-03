extends SceneTree

const Lab := preload("res://scripts/battle_lab/battle_lab.gd")
const Duel := preload("res://scripts/battle_lab/inkling_duel.gd")
const Intro := preload("res://scripts/battle_lab/lab_duel_intro.gd")
const Arena := preload("res://scripts/battle_lab/lab_arena.gd")
const STEP := 1.0 / 60.0

var failures := 0
var duel: Duel


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/experiments/BattleLab.tscn")
	await scene_changed
	var lab := current_scene as Lab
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
			_check(duel.arena.show_tracks == (answer % 4 == 0), "projectile tracks appear on each phase opener")
			await _wait(Duel.State.WORD)
	_check(duel.correct == 12 and not duel.arena.active, "final golden strike wins")
	duel.restart()
	_check(duel.health == 100 and duel.intro.place == Intro.Place.CELLAR and duel.state == Duel.State.INTRO,
		"replay restores the introductory duel")
	lab.open_menu()
	print("PASS: Putanik intro, three phases, twelve words, six dodge routes, victory and replay" if not failures
		else "FAILURES %d" % failures)
	quit(failures)


func _check_routes() -> void:
	var field := Arena.new()
	root.add_child(field)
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
