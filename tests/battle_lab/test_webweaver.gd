extends SceneTree

const Lab := preload("res://scripts/battle_lab/battle_lab.gd")
const Duel := preload("res://scripts/battle_lab/inkling_duel.gd")
const Intro := preload("res://scripts/battle_lab/lab_duel_intro.gd")
const Hazards := preload("res://scripts/battle_lab/lab_hazards.gd")
const Motion := preload("res://scripts/battle_lab/webweaver_motion.gd")
const WebArena := preload("res://scripts/battle_lab/webweaver_arena.gd")
const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const STEP := 1.0 / 60.0

var failures := 0
var duel: Duel


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/experiments/BattleLab.tscn")
	await scene_changed
	var lab := current_scene as Lab
	lab.view.enemy_pick.select(lab.view.WEBWEAVER_INDEX)
	lab.view._start()
	duel = lab.inkling
	if duel == null:
		printerr("FAIL: Library selection must launch the Webweaver")
		quit(1)
		return
	_check(duel.intro.place == Intro.Place.LIBRARY and not duel.arena.visible, "Library intro precedes the arena")
	_check(Motion.attack_index(-.01) < Motion.CAST_FRAME and Motion.attack_index(0.0) == Motion.CAST_FRAME,
		"the referenced net timing lines up with the gameplay release")
	_check(Motion.pose(Motion.attack_index(0.0)) == Sprites.Pose.SWING
		and Motion.pose(Motion.attack_index(Motion.RECOVERY)) == Sprites.Pose.IDLE,
		"the Battle Lab sprite attacks at release and returns to idle")
	await _wait(Duel.State.WORD)
	_check(duel.question["word"] == "П_УТИНА" and duel.arena.visible, "the library opens with ПАУТИНА")
	for option: String in duel.question["options"]:
		if option != "А":
			duel.answer(option)
			break
	_check(duel.state == Duel.State.REVEAL and duel.health == 100 and duel.correct == 0, "a wrong answer shows the spelling and costs no HP")
	await _wait(Duel.State.DODGE)
	_check(duel.arena.cues.filter(duel.arena.has_preview).size() == 1, "first net hints its path")
	while duel.arena.elapsed < .66 and duel.state == Duel.State.DODGE:
		await physics_frame
	_check(duel.arena.cues[0]["announced"] and duel.arena.hazards.areas.is_empty() and duel.health == 100,
		"the first thread is announced before it can damage the knight")
	while duel.arena.elapsed < 1.14 and duel.state == Duel.State.DODGE:
		await physics_frame
	_check(duel.health == 88 and not duel.arena.hazards.areas.is_empty(), "a tightened thread has a real hitbox")
	var web_arena := duel.arena as WebArena
	_check(not duel.arena.hazards.areas.is_empty() and
		is_equal_approx(web_arena._cast_at + web_arena._cast_flight, float(duel.arena.hazards.areas[0]["start"])),
		"airborne silk lands when the floor web starts dealing damage")
	await _wait(Duel.State.WORD)
	_check(duel.arena.hazards.areas.is_empty(), "active webs clear before the next word")
	_check(is_equal_approx(duel.speed_multiplier(), 1.0), "a wrong answer does not increase attack speed")
	duel.health = 1000
	for answer: int in range(12):
		_check(duel.phase_index == floori(answer / 4.0), "four words per phase")
		duel.answer(duel.question["answers"][0])
		await _wait(Duel.State.WON if answer == 11 else Duel.State.DODGE)
		if answer < 11:
			var expected_tempo := .90 if answer >= 4 else 1.0
			_check(is_equal_approx(duel.arena._wave_tempo, expected_tempo), "the late phases run at 90% attack tempo")
			_check(web_arena._show_aim_warning == (answer < 4) and web_arena._contour_web_warnings == (answer >= 4),
				"phases two and three hide the shot hint and use the silk contour")
			_check(duel.arena.cues.filter(duel.arena.has_preview).size() == (1 if answer in [4, 8] else 0),
				"only the first net of a new phase hints its complete path")
			await _wait(Duel.State.WORD)
	_check(duel.correct == 12 and not duel.arena.active and duel.arena.defeat_progress == 1.0,
		"the last correct word clears attacks and lets the spider finish collapsing")
	_check_routes()
	_check_tracked_strips()
	_check_locked_shot_and_cocoon()
	duel.restart()
	_check(duel.health == 100 and duel.state == Duel.State.INTRO and duel.intro.place == Intro.Place.LIBRARY,
		"replay restores the library and resets the fight")
	lab.open_menu()
	print("PASS: library intro, word cycle, web warnings and damage, six dodge routes, victory and replay" if not failures
		else "FAILURES %d" % failures)
	quit(failures)


func _check_routes() -> void:
	var field := WebArena.new()
	root.add_child(field)
	for phase: Dictionary in duel.config["phases"]:
		for pattern: Dictionary in phase["patterns"]:
			var attack := pattern.merged(phase.get("attack_settings", {}), true)
			var safe := false
			for candidate: int in range(42):
				var time := float(phase["duration"])
				field.start(duel._settings, attack, {"speed": 1.288}, time, false)
				for frame: int in ceili(field.time_left() / STEP) + 2:
					var x := float(frame) * STEP
					var aim := Vector2(.5 + .33 * sin(x * (1.1 + .10 * (candidate % 7)) + candidate * .41),
						.5 + .32 * sin(x * (1.77 + .16 * (candidate % 6)) + candidate * .69)) * field.bounds.size
					field.advance(STEP, (aim - field.knight.position) / (285.0 * STEP), false)
					if not field.active or field.hit_count > 0:
						break
				if not field.active and field.hit_count == 0:
					safe = true
					break
			_check(safe, "safe route for %s" % phase["name"])
	field.queue_free()


func _check_tracked_strips() -> void:
	var field := WebArena.new()
	root.add_child(field)
	for vertical: bool in [true, false]:
		var box := [.46, 0.0, .08, 1.0] if vertical else [0.0, .36, 1.0, .12]
		var template := box.duplicate()
		var step := {"at": 1.0, "kind": "area", "box": box, "duration": .65, "damage": 12}
		field.start(duel._settings, {"steps": [step]}, {"speed": 1.0}, 2.0, false)
		var locked_at := Vector2(16, 148) if vertical else Vector2(490, field.bounds.size.y - 14)
		field.knight.position = locked_at
		field.advance(.40, Vector2.ZERO, false)
		var cue := field.cues[0]
		var warning := Hazards.box(cue["box"], field.bounds)
		_check(warning.has_point(locked_at) and cue["web_landing"] == locked_at,
			"the warned strip covers the knight's position at lock")
		_check(field.bounds.encloses(warning), "the edge of the strip is clipped to the arena")
		field.knight.position = field.bounds.get_center()
		field.advance(.64, Vector2.ZERO, false)
		var impact := Hazards.box(field.hazards.areas[0]["box"], field.bounds)
		_check(impact == warning and field._cast_target == locked_at and field.hit_count == 0,
			"the silk strikes the warned strip and a knight who leaves it avoids damage")
		_check(step["box"] == template, "targeting leaves the scheduled strip template reusable")
	field.queue_free()


func _check_locked_shot_and_cocoon() -> void:
	var field := WebArena.new()
	root.add_child(field)
	var phase: Dictionary = duel.config["phases"][2]
	var attack: Dictionary = phase["patterns"][0].merged(phase["attack_settings"], true)
	field.start(duel._settings, attack, {"speed": 1.0}, float(phase["duration"]), false)
	var locked_at := Vector2(490, 176)
	field.knight.position = locked_at
	field.advance(.40, Vector2.ZERO, false)
	_check(is_equal_approx(field.elapsed, .36), "phase three advances at 90% of real time")
	var cue := field.cues[0]
	var warning := Hazards.box(cue["box"], field.bounds)
	_check(warning.get_center().is_equal_approx(locked_at) and cue["web_landing"] == locked_at,
		"the cocoon marks the knight's position at the start of the warning")
	field.knight.position = Vector2(90, 43)
	field.advance(.90, Vector2.ZERO, false)
	_check(Hazards.box(field.hazards.areas[0]["box"], field.bounds) == warning and field.hit_count == 0,
		"the cocoon lands in the warned area after the knight moves")

	attack["steps"] = [{"at": 1.0, "kind": "aim", "origin": [.5, .07], "radius": 14}]
	field.start(duel._settings, attack, {"speed": 1.0}, 3.0, false)
	locked_at = Vector2(335, 132)
	field.knight.position = locked_at
	field.advance(.35, Vector2.ZERO, false)
	cue = field.cues[0]
	_check(cue["target"] == locked_at and cue["stop_at_target"], "the shot locks to the announced point")
	field.knight.position = Vector2(335, 230)
	field.advance(.85, Vector2.ZERO, false)
	_check(field._cast_target == locked_at and field.bullets.is_empty() and field.puddles.is_empty() and field.hit_count == 0,
		"the shot stops at the marked point and cannot hit the knight beyond it")
	field.queue_free()


func _wait(expected: int) -> void:
	for frame: int in range(520):
		if duel.state == expected:
			return
		await physics_frame
	_check(false, "timed out waiting for duel state %d" % expected)


func _check(passed: bool, description: String) -> void:
	if not passed:
		printerr("FAIL: ", description)
		failures += 1
