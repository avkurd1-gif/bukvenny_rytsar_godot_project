extends SceneTree

const Lab := preload("res://scripts/battle_lab/battle_lab.gd")
const Duel := preload("res://scripts/battle_lab/inkling_duel.gd")
const Klyaksa := preload("res://scripts/battle_lab/klyaksa_duel.gd")
const LakeArena := preload("res://scripts/battle_lab/klyaksa_arena.gd")
const State := Duel.State
const DT := 1.0 / 60.0

var lab: Lab
var duel: Klyaksa
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(844, 390)
	change_scene_to_file("res://scenes/experiments/BattleLab.tscn")
	await scene_changed
	lab = current_scene as Lab
	lab.view.select_boss()
	_check(lab.view.boss_phase_pick.is_visible_in_tree() and lab.view.boss_phase_pick.item_count == 4,
		"the boss uses the same phase picker as Slovozhor")
	_check(not lab.view.pattern_pick.is_visible_in_tree() and not lab.view.difficulty_pick.is_visible_in_tree()
		and not lab.view.hitbox_toggle.is_visible_in_tree() and not lab.view.debug_toggle.is_visible_in_tree(),
		"the boss menu exposes no extra settings")
	lab.view.tempo_pick.select(1)
	lab.view.immortal_toggle.button_pressed = true
	lab.view._start()
	duel = lab.inkling as Klyaksa
	if duel == null:
		_check(false, "menu launches the Klyaksa duel")
		quit(1)
		return
	var standard: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Duel.DATA))
	_check(duel.intro.visible and duel.intro.place == Duel.Intro.Place.LAKE
		and not duel.arena.visible and duel.state == State.INTRO, "the fight starts with the shared side-view intro")
	await _wait(State.WORD)
	_check(duel.arena.bounds.size == Vector2(standard["arena"]["width"], standard["arena"]["height"])
		and duel.arena._origin == Duel.Arena.ORIGIN and duel.config["hero"] == standard["hero"],
		"arena origin, dimensions and knight rules match the Inkling duel")
	_check(duel.hud.get_script() == Duel.HUD and root.content_scale_size == Duel.VIEW_SIZE
		and root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP,
		"the duel uses the exact shared HUD and landscape viewport")
	_check(duel.hud._word_tiles.is_visible_in_tree() and duel.enemy_hp == 180,
		"the word and first phase open at full boss health")
	var answer: String = duel.question["answers"][0]
	var wrong: String = duel.question["options"].filter(func(option: String) -> bool: return option != answer)[0]
	var missed: String = duel.question["fullWord"]
	duel.answer(wrong)
	_check(duel.state == State.REVEAL and duel.words.reviews.has(missed)
		and "".join(duel.hud._word_tiles.glyphs) == missed and duel.hud._correction.text.ends_with(answer),
		"mistakes use the common spelling correction and review")
	await _wait(State.DODGE)
	_check(duel.arena.cues.any(duel.arena.has_preview) and is_equal_approx(duel.arena.tempo, .8),
		"the opening shock teaches its attack at the chosen battle speed")
	_check(duel.hud._dpad.get_child_count() == 4 and duel.immortal, "four direction controls and god mode")
	duel.set_physics_process(false)
	var before := duel.arena.knight.position
	_touch("right", 0, true)
	for frame: int in range(10):
		duel._physics_process(DT)
	var moved := duel.arena.knight.position
	_check(is_equal_approx(moved.x - before.x, 10.0 * DT * float(standard["hero"]["speed"])),
		"held touch moves at the common knight speed")
	root.size = Vector2i(390, 844)
	await process_frame
	await process_frame
	duel._physics_process(DT)
	_check(duel.arena.knight.position.x > moved.x and root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP,
		"rotation retains the same aspect and held direction")
	_touch("right", 0, false)
	_check(duel.hud.direction().is_zero_approx(), "touch release stops movement")
	root.size = Vector2i(844, 390)
	duel._hit(20)
	_check(duel.hits == 1 and duel.health == 100, "god mode preserves health and counts hits")
	var standing := duel.arena.knight.position
	duel.set_physics_process(true)
	await _wait(State.WORD)
	_check(duel.arena.knight.position.is_equal_approx(standing), "the knight stays where the wave ended")
	for turn: int in range(12):
		duel.answer(duel.question["answers"][0])
		_check(duel.state == State.SHOT, "a correct word attacks")
		if turn == 11:
			await _wait(State.ENEMY_DEFEAT)
			_check(duel.enemy_hp == 0 and not duel.arena.active and not duel.hud._word_panel.visible,
				"the boss sinks before the shared results appear")
			await _wait(State.WON)
			break
		await _wait(State.DODGE)
		_check(duel.arena.knight.position.is_equal_approx(standing), "waves and phase transitions keep knight position")
		_check(is_equal_approx(duel.arena.tempo, .8 * (1.0 + .025 * (turn % 4 + 1))),
			"correct answers slightly accelerate the current phase")
		_check(duel.arena.cues.any(duel.arena.has_preview) == (turn in [4, 8]),
			"only the first wave of each phase shows the teaching cue")
		if turn in [3, 7]:
			await _wait(State.SETTLE)
			var next_phase := duel.phase_index + 1
			duel._physics_process(.44)
			_check(duel.state == State.WORD and duel.phase_index == next_phase,
				"the next phase opens after the normal pause between words")
		await _wait(State.WORD)
		if turn == 0:
			var tempo := duel.arena.tempo
			var other: String = duel.question["options"].filter(func(option: String) -> bool:
				return option != duel.question["answers"][0])[0]
			duel.answer(other)
			await _wait(State.DODGE)
			_check(is_equal_approx(duel.arena.tempo, tempo), "a mistake keeps the tempo")
			await _wait(State.WORD)
	_check(duel.boss.stage == 2 and duel.correct == 12 and duel.hud._restart.visible
		and duel.arena.defeat_progress >= 1.0, "all three phases retain attacks, sink animation and replay")
	duel.restart()
	_check(duel.intro.visible and duel.correct == 0 and duel.boss.stage == 0 and duel.health == 100,
		"shared replay resets the full fight")
	duel.lab_requested.emit()
	_check(lab.inkling == null and lab.view.menu.is_visible_in_tree(), "shared return opens Battle Lab")
	lab.view.boss_phase_pick.select(2)
	lab.view.immortal_toggle.button_pressed = false
	lab.view._start()
	duel = lab.inkling as Klyaksa
	await _wait(State.WORD)
	_check(duel.boss.stage == 1 and duel.enemy_hp == 120 and not duel.intro.visible,
		"the phase picker starts a separate phase")
	duel.answer(duel.question["answers"][0])
	await _wait(State.DODGE)
	duel._hit(100)
	_check(duel.state == State.LOST and duel.hud._restart.visible and not duel.arena.active,
		"the shared defeat panel shows replay")
	lab.open_menu()
	print("PASS: Klyaksa standard menu, viewport, touch, three phases, tempo, victory, defeat and replay" if not failures else "FAILURES %d" % failures)
	quit(failures)


func _wait(expected: int) -> void:
	for frame: int in range(850):
		if duel.state == expected:
			return
		await physics_frame
	_check(false, "expected %s, got %s" % [State.keys()[expected], State.keys()[duel.state]])


func _touch(control: String, finger: int, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = finger
	touch.pressed = pressed
	touch.position = duel.hud._buttons[control].get_global_rect().get_center()
	root.push_input(touch, true)


func _check(ok: bool, subject: String) -> void:
	if not ok:
		printerr("FAIL: ", subject)
		failures += 1
