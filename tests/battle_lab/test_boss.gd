extends SceneTree

const Lab := preload("res://scripts/battle_lab/battle_lab.gd")
const Phase := Lab.Phase
const Stage := preload("res://scripts/battle_lab/lab_boss_stage.gd")
const SCENE := preload("res://scenes/experiments/BattleLab.tscn")

var lab: Lab
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(844, 390)
	lab = SCENE.instantiate()
	root.add_child(lab)
	lab.view.select_boss()
	_check(lab.view.boss_form.visible and lab.view.pattern_pick.item_count == 16, "boss and 15 patterns in menu")
	lab.view.tempo_pick.select(1)
	lab.view.immortal_toggle.button_pressed = true
	lab.view._start()
	_check(lab.phase == Phase.BOSS_INTRO and lab.intro.visible and not lab.view.visible
		and not lab.view.arena.active, "the full boss fight opens with the side view")
	await _wait_for(Phase.BOSS_SHIFT)
	_check(lab.intro.visible and lab.view.arena.is_visible_in_tree() and lab.boss.stats["phase_times"][0] == 0.0,
		"the boss arena replaces the side view under the blackout before the battle clock starts")
	await _wait_for(Phase.WORD)
	_check(lab.boss.stage == 0 and lab.enemy_hp == 180, "start at the tentacles")
	_check(lab.view.arena.is_visible_in_tree() and lab.view.arena.projection == lab.view.banner
		and root.content_scale_size == Vector2i(1024, 576), "landscape arena stays visible during the question")
	var stage := lab.view._boss_stage
	_check(stage.word_tiles.is_visible_in_tree() and stage.word_tiles.get_rect().end.y < stage.play_area.position.y,
		"the word is above the arena")
	_check(lab.words.pool.size() == lab.config["words"]["pool"].size(), "all curated words are unambiguous records in the project dictionary")
	var word: String = lab.question["fullWord"]
	var wrong: String = lab.question["options"].filter(func(option: String) -> bool: return option != lab.question["answers"][0])[0]
	lab.answer(wrong)
	_check(lab.phase == Phase.REVEAL and not lab.view.arena.active and lab.hero_hp == 100, "wrong letter only reveals")
	_check("".join(stage.word_tiles.glyphs) == word and lab.words.reviews.has(word)
		and stage.word_tiles.highlights.has(lab.question["word"].find("_")) and stage.correction.visible
		and stage.correction.text.ends_with(lab.question["answers"][0]), "word spelling, correct letter and delayed review")
	await _wait_for(Phase.DEFENSE)
	_check(stage.word_tiles.is_visible_in_tree() and not stage.correction.visible and not lab.view.letters.visible,
		"dodge keeps the word above the field and hides the choices")
	_check(is_equal_approx(lab.view.arena.tempo, .8), "boss uses the selected battle speed")
	_check(lab.view.arena.cues.filter(lab.view.arena.has_preview).size() == 1, "the first tentacle gives the full hint")
	var spawn := lab.view.arena.knight.position
	var guard: Button = lab.view._inputs["guard"]
	_check(not guard.is_visible_in_tree() and lab.view._boss_stage.touch.get_child_count() == 4,
		"boss layout only shows four movement buttons")
	for key: String in Stage.PAD:
		var button: Button = lab.view._inputs[key]
		_check(button.get_global_rect().position.y >= stage.position.y + stage.play_area.end.y,
			"landscape movement buttons are below the play area")
	_touch("left", 0, true)
	guard.set_pressed_no_signal(true)
	for frame: int in range(8):
		await physics_frame
	_check(lab.view.arena.knight.position.x < spawn.x - 15.0 and not lab.view.arena.knight.guarding
		and not lab.view.guard_held(), "touch movement runs at full speed without guard")
	_touch("left", 0, false)
	guard.set_pressed_no_signal(false)
	await _check_portrait(stage)
	var standing := lab.view.arena.knight.position
	await _wait_for(Phase.WORD)
	_check(lab.view.arena._visual_feet.is_equal_approx(standing), "the knight stays where the player left it")
	for index: int in range(2):
		lab.answer(lab.question["answers"][0])
		await _wait_for(Phase.DEFENSE)
		_check(lab.view.arena.knight.position.is_equal_approx(standing), "a new wave starts from the same position")
		_check(not lab.view.arena.cues.any(lab.view.arena.has_preview), "later attacks give only local cues")
		await _wait_for(Phase.WORD)
	_check(lab.question["fullWord"] == word and lab.boss.tentacles == 2, "repeat after two words and one weakened arm")
	lab.light = 3
	lab._toggle_power(true)
	lab.answer(lab.question["answers"][0])
	await _wait_for(Phase.BOSS_SHIFT)
	_check(lab.boss.stage == 1 and not lab.view.arena.active and lab.light == 1, "gold changes phase and preserves earned Light")
	_check(lab.view.arena.knight.position.is_equal_approx(standing), "a phase transition preserves position too")
	await _wait_for(Phase.WORD)
	var count: int = lab.boss.flooded.size()
	_check(count == 3 and not lab.view.arena.active, "the staggered opening flood persists to the question")
	lab.answer(lab.question["answers"][0])
	for frame: int in range(32):
		await physics_frame
	_check(lab.boss.last_clean >= 0 and lab.boss.flooded.size() == count - 1, "gold impact reclaims a strip before next defense")
	_check(lab.boss.stats["cleaned"] == 1 and lab.view.arena.is_visible_in_tree()
		and not lab.view.arena.reclaimed_tile.is_empty(), "cleanup counted and drawn directly on the arena")
	_check(lab.view.arena.scale == Vector2.ONE, "strikes keep the arena framed at the same scale")
	var saw_outro := false
	for turn: int in range(12):
		if lab.phase in [Phase.VICTORY, Phase.DEFEAT]:
			break
		if lab.phase != Phase.WORD:
			for frame: int in range(850):
				if lab.phase in [Phase.WORD, Phase.VICTORY, Phase.DEFEAT]:
					break
				if lab.phase == Phase.BOSS_END and not saw_outro:
					saw_outro = true
					_check(lab.view.status.text == "Чернила оседают. Вода успокаивается.", "outro only describes the lake settling")
				await physics_frame
		if lab.phase == Phase.WORD:
			lab.answer(lab.question["answers"][0])
	_check(lab.phase == Phase.VICTORY and lab.boss.stage == 2 and lab.enemy_hp == 0, "three-stage victory")
	_check(saw_outro and not lab.view.arena.active and lab.view.banner.progress >= 1.0, "final animation and cleared arena")
	_check(lab.boss.stats["powered"] == 1 and lab.boss.stats["wrong"] == 1 and lab.boss.stats["missed"].has(word), "results count misses and powered strikes")
	_check(float(lab.boss.stats["phase_times"][2]) > 0.0, "records time per phase")

	lab.restart_enemy()
	_check(lab.boss.stage == 0 and lab.boss.stats["questions"] == 0 and lab.phase == Phase.BOSS_INTRO,
		"whole fight restart resets stats and replays the introduction")
	lab.open_menu()
	_check(not lab.intro.visible, "return to lab cancels the cinematic")
	lab.view.tempo_pick.select(2)
	lab.view.boss_form.phase_pick.select(2)
	lab.view._patterns_for(lab.view.enemy_pick.selected)
	_check(lab.view.pattern_pick.item_count == 6, "phase limits pattern selection")
	lab.start_boss({"stage": 1, "pattern": "squeeze", "hp": 195, "flood": .10, "speed": 1.15,
		"warning": .66, "debug": true})
	await _wait_for(Phase.DEFENSE)
	_check(lab.boss.stage == 1 and lab.pattern == "squeeze" and lab.enemy_hp == 130, "standalone stage and chosen pattern")
	_check(is_equal_approx(lab.boss.flood_width(), .10) and is_equal_approx(lab.view.arena.settings["warning"], .66),
		"flood width and warning override")
	_check(is_equal_approx(lab.view.arena.settings["projectile_speed"], 98.0 * 1.15), "projectile speed override")
	lab.hero_hp = 1
	lab.view.arena.knight.position = Vector2(20, 85)
	await _wait_for(Phase.DEFEAT)
	_check(lab.boss.stats["hits"] == 1 and lab.boss.stats["damage"] == 1 and not lab.view.arena.active, "defeat from live arena damage")
	lab.restart_boss_phase()
	_check(lab.hero_hp == 100 and lab.boss.stage == 1 and lab.boss.stats["hits"] == 0, "phase retry restores checkpoint")
	lab.force_next_boss_phase()
	_check(lab.boss.stage == 2 and lab.phase == Phase.BOSS_SHIFT and not lab.view.arena.active, "debug next phase")
	lab.open_menu()
	lab.start_run(0, 1, "", false, false, false, false, 1)
	await _wait_for(Phase.HUNT)
	_check(lab.boss == null and lab.view.banner.boss_art == null and lab.view.arena.projection == null
		and lab.view.arena.get_parent() == lab.view._middle, "normal encounters restore the classic layout")
	print("PASS: menus, answers, flood, phases, victory, defeat, settings and restarts" if not failures else "FAILURES %d" % failures)
	quit(failures)


func _wait_for(expected: int) -> void:
	for frame: int in range(700):
		if lab.phase == expected:
			return
		await physics_frame
	_check(false, "wait for phase %s, ended in %s" % [Phase.keys()[expected], Phase.keys()[lab.phase]])


func _check_portrait(stage: Stage) -> void:
	_touch("right", 1, true)
	root.size = Vector2i(390, 844)
	for frame: int in range(3):
		await process_frame
	var right: Button = lab.view._inputs["right"]
	_check(root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND and stage._portrait
		and root.get_visible_rect().encloses(right.get_global_rect()) and right.size.y >= 110.0,
		"portrait adds a larger touch row fully inside the window")
	_check(lab.view.direction().is_equal_approx(Vector2.RIGHT), "resizing preserves held input until release")
	_touch("right", 1, false, true)
	_check(lab.view.direction().is_zero_approx(), "resized input can release its original touch")
	var start := lab.view.arena.knight.position
	_touch("right", 1, true, true)
	_touch("up", 2, true, true)
	for frame: int in range(8):
		await physics_frame
	var moved := lab.view.arena.knight.position
	_check(moved.x > start.x + 8.0 and moved.y < start.y - 8.0, "two scaled touches move diagonally in portrait")
	_touch("right", 1, false, true)
	_touch("up", 2, false, true)
	root.size = Vector2i(844, 390)
	for frame: int in range(3):
		await process_frame
	_check(not stage._portrait and stage.size.is_equal_approx(root.get_visible_rect().size)
		and lab.view.direction().is_zero_approx(), "rotation fills the wide window without stuck steering")


func _touch(control: String, finger: int, pressed: bool, use_window_coords := false) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = finger
	touch.pressed = pressed
	touch.position = lab.view._inputs[control].get_global_rect().get_center()
	if use_window_coords:
		touch.position = root.get_final_transform() * touch.position
	root.push_input(touch, not use_window_coords)


func _check(ok: bool, subject: String) -> void:
	if not ok:
		printerr("FAIL: ", subject)
		failures += 1
