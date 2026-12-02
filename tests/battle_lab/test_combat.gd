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
	await process_frame
	_check(lab.words.pool.size() == 28, "28 words from the existing dictionary")
	_check(not lab.view.mode_pick.is_item_disabled(1) and lab.view.mode_pick.is_item_disabled(2), "hunt is available and the future tactical mode is inactive")
	lab.words.reset()
	var first := lab.words.next()
	lab.words.remember(first)
	_check(lab.words.next()["fullWord"] != first["fullWord"], "review does not immediately repeat")
	_check(lab.words.next()["fullWord"] != first["fullWord"], "two intervening words")
	_check(lab.words.next()["fullWord"] == first["fullWord"], "misspelled word returns")
	lab.view.enemy_pick.select(2)
	lab.view.enemy_pick.item_selected.emit(2)
	lab.view.pattern_pick.select(1)
	lab.view.hitbox_toggle.button_pressed = true
	lab.view.debug_toggle.button_pressed = true
	await _frames(3)
	var started := false
	for node: Node in lab.view.menu.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == "Начать бой":
			await _click(button)
			started = true
			break
	_check(started, "menu exposes a start button")
	await _await_phase(Lab.Phase.WORD)
	_check(lab.question["fullWord"] == "СОБАКА", "intro ends in the opening word")
	await _frames(130)
	_check(lab.phase == Lab.Phase.WORD, "word phase has no timer")
	_wrong()
	_check(lab.errors == 1 and lab.control_errors == 0 and lab.hero_hp == 100, "spelling error has no immediate damage")
	await _await_phase(Lab.Phase.DEFENSE)
	_check(lab.pattern == "heavy" and lab.view.arena.hitboxes, "selected pattern and hitboxes")
	_send_touch("right", 1, true)
	_send_touch("guard", 2, true)
	await _frames(8)
	_check(lab.view.direction().x > .9 and lab.view.guard_held(), "simultaneous movement and shield touch")
	_send_touch("right", 1, false)
	_send_touch("guard", 2, false)
	await _frames(1)
	_check(lab.view.direction() == Vector2.ZERO and not lab.view.guard_held(), "both touches release")
	# Stay under the first heavy drop with the shield raised.
	lab.view.arena.knight.position = Vector2(lab.view.arena.bounds.get_center().x, 93)
	_send_touch("guard", 2, true)
	await _await_defense_time(.30)
	_check(lab.view.banner.enemy_pose() == &"windup" and lab.view.arena.bullets.is_empty(), "visible warning starts the monster windup")
	await _await_defense_time(.74)
	_check(lab.view.banner.enemy_pose() == &"swing" and not lab.view.arena.bullets.is_empty(), "the monster attacks on the actual projectile release")
	await _await_defense_time(1.00)
	_check(lab.view.banner.enemy_pose() == &"recovery", "monster settles after release")
	await _frames(140)
	_check(lab.blocks > 0 and lab.light > 0 and lab.hero_hp == 100, "shield blocks the heavy shot and gives Light")
	lab.view.arena.puddles.append({"position": lab.view.arena.knight.position, "time": 1.2})
	await _frames(3)
	_check(lab.hero_hp == 95 and lab.control_errors == 1 and lab.errors == 1, "puddle hits through the shield; counters are separate")
	_send_touch("guard", 2, false)
	await _await_phase(Lab.Phase.WORD)
	lab.light = int(lab.config["light"]["powered_cost"])
	lab._toggle_power(true)
	_correct()
	await _frames(30)
	_check(lab.view.banner.enemy_pose() == &"hit", "sword contact plays the monster hit pose")
	await _await_phase(Lab.Phase.DEFENSE)
	_check(lab.enemy_hp == 30 and lab.light == 1, "powered sword spends 3, damages 30 and earns 1")
	lab.restart_enemy()
	await _await_phase(Lab.Phase.WORD)
	_check(lab.enemy_hp == 60 and lab.hero_hp == 100, "restart resets the current fight")

	lab.start_run(0, 1, "drop", false, false, false, false)
	await _await_phase(Lab.Phase.WORD)
	_wrong()
	await _await_phase(Lab.Phase.DEFENSE)
	lab.hero_hp = 5
	lab.view.arena.puddles.append({"position": lab.view.arena.knight.position, "time": 1.2})
	await _await_phase(Lab.Phase.DEFEAT)
	_check(lab.hero_hp == 0, "collision produces defeat")
	lab.open_menu()
	_check(lab.phase == Lab.Phase.MENU, "return to lab")

	lab.start_run(0, 0, "", true, true, false, true)
	for enemy: int in range(3):
		await _await_phase(Lab.Phase.WORD)
		_check(lab.enemy_index == enemy, "ordered encounter %s" % (enemy + 1))
		for strike: int in range(5):
			if lab.phase == Lab.Phase.VICTORY:
				break
			_correct()
			for frame: int in range(580):
				if lab.phase in [Lab.Phase.WORD, Lab.Phase.VICTORY]:
					break
				await physics_frame
		_check(lab.phase == Lab.Phase.VICTORY and lab.enemy_hp == 0, "win encounter %s" % (enemy + 1))
		_check(lab.view.banner.enemy_pose() == &"down", "defeat animation starts with the fall")
		_check(lab.hero_hp == 100, "immortality holds despite collisions")
		lab._advance_outcome()
	_check(lab.phase == Lab.Phase.MENU, "sequence ends at lab")
	print("PASS: whole mode A, touch, shield, Light, review, three enemies, both outcomes" if failures == 0 else "FAILURES %s" % failures)
	quit(failures)

func _send_touch(key: String, id: int, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.pressed = pressed
	event.position = lab.view._inputs[key].get_global_rect().get_center()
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

func _correct() -> void:
	lab.answer(lab.question["answers"][0])

func _wrong() -> void:
	for option: String in lab.question["options"]:
		if option != lab.question["answers"][0]:
			lab.answer(option)
			return

func _await_phase(wanted: int) -> void:
	for frame: int in range(660):
		if lab.phase == wanted:
			return
		await physics_frame
	_check(false, "expected phase %s, got %s" % [wanted, lab.phase])

func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame

func _await_defense_time(seconds: float) -> void:
	for frame: int in range(120):
		if lab.view.arena.elapsed >= seconds:
			return
		await physics_frame
	_check(false, "defense clock reached its expected cue")

func _check(ok: bool, subject: String) -> void:
	if not ok:
		printerr("FAIL: ", subject)
		failures += 1
