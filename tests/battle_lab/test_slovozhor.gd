extends SceneTree

const Lab := preload("res://scripts/battle_lab/battle_lab.gd")
const Duel := preload("res://scripts/battle_lab/slovozhor_duel.gd")
const Ruins := preload("res://scripts/battle_lab/slovozhor_ruins_attacks.gd")
const State := Duel.State

var duel: Duel
var failures := 0
var finished := 0
var shield_contacts := 0
var previews: Array[String] = []
var slab_piles: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(844, 390)
	change_scene_to_file("res://scenes/experiments/BattleLab.tscn")
	await scene_changed
	var lab := current_scene as Lab
	lab.view.select_slovozhor()
	_check(lab.view.slovozhor_phase_pick.visible and lab.view.slovozhor_phase_pick.item_count == 4,
		"menu exposes the full fight and all three phases")
	lab.view._start()
	duel = lab.slovozhor
	duel.layout_seed = 2048
	duel.restart()
	duel.intro.shield_contact.connect(func() -> void: shield_contacts += 1)
	duel.arena.first_attack_announced.connect(func(kind: String) -> void: previews.append(kind))
	duel.arena.ruins_impact.connect(_record_slab)
	duel.battle_words_finished.connect(_finished)
	_check(duel.state == State.INTRO and not duel.arena.visible and not duel.arena.active,
		"the pixel intro blocks the controls while the shield receives the first hit")
	await _wait(State.CHOOSE)
	_check(shield_contacts == 1 and duel.health == 100, "the intro has one harmless shield contact")
	_check(duel.question["word"] == "Б_РЁЗА" and duel.question["options"].has("Е")
		and duel.letters.pickups.is_empty() and not duel.arena.active, "the first phase uses only answer buttons")
	var slot_origin := duel.hud.slot_point(duel.letters.missing_index)
	_check(duel.hud._word_tiles.visible and not duel.hud._word_panel.visible and duel.hud._word_tiles.glyphs == duel.letters.template
		and slot_origin.y < duel.arena._origin.y, "the choice phase displays the same upper slots as collection")
	await _choose_on_canvas("И")
	_check(duel.state == State.REVEAL and duel.solved == 0 and duel.health == 100
		and "".join(duel.hud._word_tiles.glyphs) == "БЕРЁЗА" and duel.hud._word_tiles.highlights.has(duel.letters.missing_index)
		and duel.hud._correction.visible and duel.hud._correction.text.ends_with("Е")
		and duel.hud.slot_point(duel.letters.missing_index) == slot_origin,
		"an error restores the highlighted letter in the same slot")
	await _wait(State.DODGE)
	_check(duel.hud._word_tiles.visible and not duel.hud._letters.visible and not duel.hud._correction.visible,
		"the solved word stays above the arena during defense")
	_check(duel.arena.cues.size() == 1 and duel.arena.cues[0]["kind"] == Ruins.SLAB
		and duel.arena.has_preview(duel.arena.cues[0]), "the first answer teaches the moving shadow of the slab")
	await _move_with_touch()
	await _check_slab()
	await _wait(State.CHOOSE)
	duel.health = 1000
	for word: int in range(duel._goal()):
		duel.answer(duel.question["answers"][0])
		_check(duel.state == State.STRIKE and duel.solved == word + 1 and not duel.arena.active,
			"correct choice gives exactly one gold strike without active hazards")
		_check(duel.hud._word_tiles.glyphs == duel.letters.slots and duel.hud._word_tiles.highlights.has(duel.letters.missing_index),
			"correct choice is highlighted directly in the template")
		await _wait(State.DODGE)
		_check(not duel.arena.cues.any(duel.arena.has_preview), "later slabs have only the natural warning")
		_check(duel.arena._actor.armor_lost == word + 1, "every landed gold strike chips a distinct armor section")
		if word < duel._goal() - 1:
			await _wait(State.CHOOSE)

	await _wait(State.PREVIEW)
	_check(duel.phase == 1 and duel.question["word"] == "Б_РЁЗА" and duel.phase_words == 0
		and duel.hud.slot_point(duel.letters.missing_index) == slot_origin,
		"the fourth correct choice changes both the phase and the interaction")
	_check(slab_piles.size() == 5 and duel.arena._rubble_taken == slab_piles
		and slab_piles.min() < 3 and slab_piles.max() >= 3,
		"five throws remove five different stones from both sides of the boss")
	var template := duel.letters.slots.duplicate()
	await _wait(State.EXTRACT)
	_check(duel.letters.slots == template and duel.arena._visible_glyphs == [""],
		"the one-letter extraction leaves the known slots and conceals the solution")
	await _wait(State.SCATTER)
	_check(duel.letters.pickups.size() == 3 and not duel.arena.active and duel.arena.bullets.is_empty(),
		"three pickups take flight while the defense clock is stopped")
	await _wait(State.COLLECT)
	_check(duel.arena.cues.size() == 1 and duel.arena.cues[0]["kind"] == Ruins.RIFT
		and duel.arena.cues[0]["at"] > 1.0 and duel.arena.bullets.is_empty(),
		"the rift begins with a reaction window after the letters land")
	await _check_rift()
	var placed := duel.letters.pickups.duplicate(true)
	for index: int in range(24):
		await physics_frame
	_check(duel.letters.pickups == placed, "landed letters stay in place")
	_check_tiles()
	var health := duel.health
	_touch_pickup(-1)
	_check(duel.letters.slots == template and duel.health == health and duel.phase_words == 0
		and duel.letters.pickups.size() == 2 and duel.arena.decoy_progress == 0.0
		and duel.hud._hint.text.contains("приостановлен"), "a decoy breaks and pauses pickup without damage")
	var pickup_deadline := duel._pickup_resume_at
	_check(is_equal_approx(pickup_deadline - duel._time, .70), "the pickup pause lasts 0.7 seconds")
	_touch_pickup(duel.letters.missing_index)
	_check(duel.state == State.COLLECT and duel.letters.pickups.size() == 2 and duel.letters.slots == template,
		"a correct letter stays on the floor during the penalty")
	await _move_with_touch()
	_check(duel._pickup_resume_at == pickup_deadline and duel.arena.decoy_progress > 0.0
		and duel.arena.decoy_progress < 1.0, "the penalty animates while the player can move")
	_touch_pickup(duel.letters.missing_index)
	await _wait(State.STRIKE)
	_check(duel.state == State.STRIKE and duel.phase_words == 1 and "".join(duel.letters.slots) == "БЕРЁЗА"
		and duel.letters.pickups.is_empty() and duel.arena.decoy_progress == 1.0,
		"staying on a correct letter picks it up as soon as the penalty ends")
	for word: int in range(1, duel._goal()):
		await _wait(State.COLLECT)
		_touch_pickup(duel.letters.missing_index)

	await _wait(State.PREVIEW)
	_check(duel.phase == 2 and duel.letters.template == template
		and duel.hud.slot_point(duel.letters.missing_index) == slot_origin, "phase three shows the same starting template")
	await _wait(State.EXTRACT)
	_check(duel.letters.slots.count("") == 6 and duel.arena._visible_glyphs == template,
		"all six slots remain while the visible letters are extracted")
	await _wait(State.COLLECT)
	_check(duel.letters.pickups.size() == 8 and duel.arena.cues.map(func(cue: Dictionary) -> String: return cue["kind"]) == [Ruins.PALM, Ruins.PALM, Ruins.RIFT],
		"the full word lands before two palm strikes and a rift")
	_check_tiles()
	var palm := duel.arena.cues[0]
	var second_palm := duel.arena.cues[1]
	var locked_target := Vector2(617, 153)
	duel.arena.knight.position = locked_target
	await _wait_for_key(palm, "center")
	_check(palm["center"] == locked_target and palm.has("hand") and duel.arena.hazards.areas.is_empty(),
		"the first palm prepares a shot from the boss's hand at the knight")
	_touch_pickup(5)
	var collected := duel.letters.slots.duplicate()
	_touch_pickup(-1)
	_check(duel._pickup_resume_at > duel._time and duel.letters.slots == collected,
		"phase three pauses pickup while keeping already filled slots")
	await _wait_for_key(palm, "start")
	_check(palm["center"] == locked_target and Ruins.touches(palm, duel.arena.elapsed, locked_target, 12.0)
		and not Ruins.touches(palm, duel.arena.elapsed, duel.arena.knight.position, 12.0),
		"the palm strikes the aim locked before the knight moved to a letter")
	var next_target := Vector2(117, 153)
	duel.arena.knight.position = next_target
	await _wait_for_key(second_palm, "center")
	_check(second_palm["center"] == next_target and not duel.arena.has_preview(second_palm),
		"the second palm acquires a fresh aim and uses the natural cue")
	duel.arena.knight.position = Vector2(369, 224)
	await _wait_for_key(second_palm, "start")
	_check(second_palm["center"] == next_target and Ruins.touches(second_palm, duel.arena.elapsed, next_target, 12.0)
		and not Ruins.touches(second_palm, duel.arena.elapsed, duel.arena.knight.position, 12.0),
		"the second strike stays locked and can be evaded separately")
	duel._hit(10)
	_check(duel.letters.slots == collected and duel.letters.slots[5] == "А" and duel.phase_words == 0,
		"partial progress survives an attack hit")
	var attack_cycle := duel._attack_count
	for index: int in range(365):
		await physics_frame
	_check(duel._attack_count > attack_cycle and duel.letters.slots == collected and duel.letters.pickups.size() == 6
		and duel._pickup_resume_at == 0.0,
		"the attack pattern repeats without moving or resetting pickups")
	var milk: Dictionary = duel.config["extra_words"][1]
	duel.words.deck.assign([milk])
	for slot: int in [2, 1, 0, 3, 4]:
		_touch_pickup(slot)
	_check(duel.state == State.STRIKE and duel.phase_words == 1
		and "".join(duel.letters.slots) == "БЕРЁЗА" and duel.arena.bullets.is_empty(), "a scrambled pickup order reconstructs the exact word")
	await _wait(State.COLLECT)
	_check(duel.question["fullWord"] == "МОЛОКО", "the repeat-letter exercise comes from the word deck")
	_touch_pickup(3)
	_check(duel.letters.slots == ["", "", "", "О", "", ""] and duel.phase_words == 1,
		"one О fills its own slot while the other two remain empty")
	for slot: int in [5, 1, 0, 2, 4]:
		_touch_pickup(slot)
	_check(duel.phase_words == 2 and duel.state == State.STRIKE and "".join(duel.letters.slots) == "МОЛОКО",
		"three О pickups are distinct parts of a single successful word")
	for word: int in range(2, duel._goal()):
		await _wait(State.COLLECT)
		for slot: int in range(duel.letters.target.length() - 1, -1, -1):
			_touch_pickup(slot)

	await _wait(State.COLLAPSE)
	_check(not duel.arena.active and duel.arena.gesture_progress < 1.0 and finished == 0,
		"the wind carries away the disintegrating boss before the epilogue")
	await _wait(State.EPILOGUE)
	_check(duel.boss_health == 0 and duel.solved == 12 and not duel.arena.active and finished == 0,
		"the last sword strike settles the battle and opens the story beat exactly once")
	_check(duel.arena._actor.armor_lost == 12 and previews == [Ruins.SLAB, Ruins.RIFT, Ruins.PALM],
		"all gold strikes leave marks and only the first attack each phase receives the full hint")
	duel._advance_epilogue()
	duel._advance_epilogue()
	duel._advance_epilogue()
	_check(duel.state == State.WON and finished == 1, "the epilogue leads to one final victory signal")
	duel.lab_requested.emit()
	_check(lab.slovozhor == null and lab.view.menu.is_visible_in_tree(), "return releases the encounter and restores the lab")
	lab.view.select_slovozhor()
	lab.view.slovozhor_phase_pick.select(2)
	lab.view._start()
	duel = lab.slovozhor
	_check(duel.phase == 1 and not duel.intro.visible and duel.health == 100 and duel.boss_health == 120,
		"the phase selector starts the selected test directly")
	await _wait(State.COLLECT)
	_touch_pickup(-1)
	duel._hit(100)
	_check(duel.state == State.LOST and duel.letters.pickups.is_empty() and not duel.arena.active
		and duel._pickup_resume_at == 0.0 and duel.arena.decoy_progress == 1.0,
		"defeat clears the penalty, remaining letters and attack state")
	duel.restart()
	_check(duel.phase == 1 and duel.state == State.PREVIEW and duel.health == 100, "replay restarts the practice phase cleanly")
	lab.open_menu()
	print("PASS: Slovozhor's rubble piles, aimed slab and rift, two individually aimed palms, armor and word recovery"
		if failures == 0 else "FAILURES %d" % failures)
	quit(failures)


func _wait(expected: int) -> void:
	for index: int in range(565):
		if duel.state == expected:
			return
		await physics_frame
	_check(false, "expected %s, got %s" % [State.keys()[expected], State.keys()[duel.state]])


func _touch_pickup(slot: int) -> void:
	for item: Dictionary in duel.letters.pickups:
		if int(item["slot"]) == slot:
			duel.arena.knight.position = item["position"]
			duel._collect_at_knight()
			return
	_check(false, "pickup for slot %d exists" % slot)


func _check_tiles() -> void:
	var truth: String = duel.question["fullWord"]
	var controls := duel.hud._dpad.get_global_rect()
	var points: Array[Vector2] = []
	for item: Dictionary in duel.letters.pickups:
		var point: Vector2 = item["position"]
		_check(duel.arena.bounds.grow(-22).has_point(point), "each token clears the margins")
		_check(not controls.has_point(duel.arena._origin + point), "no token lands beneath the touch controls")
		for prior: Vector2 in points:
			_check(point.distance_to(prior) > 47.0, "tokens do not overlap")
		points.append(point)
		if int(item["slot"]) < 0:
			_check(not truth.contains(item["letter"]), "decoys differ from every letter of the target word")


func _move_with_touch() -> void:
	var before := duel.arena.knight.position
	var point: Vector2 = duel.hud._buttons["left"].get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = point
		event.pressed = pressed
		root.push_input(event, true)
		if pressed:
			for index: int in range(10):
				await physics_frame
	_check(duel.arena.knight.position.x < before.x - 24.0 and duel.hud.direction().is_zero_approx(), "mobile movement responds and releases")


func _wait_for_key(cue: Dictionary, key: String) -> void:
	for index: int in range(155):
		if cue.has(key):
			return
		await physics_frame
	_check(false, "the attack reaches %s" % key)


func _check_slab() -> void:
	var slab := duel.arena.cues[0]
	await _wait_for_key(slab, "center")
	_check(slab["source"] == Ruins.rubble_origin(duel.arena._enemy_feet(), int(slab["rubble"])),
		"the slab starts at the selected visible pile")
	var before: Vector2 = slab["center"]
	await _move_with_touch()
	_check(Vector2(slab["center"]).x < before.x - 24, "the moving shadow follows lateral movement")
	for index: int in range(90):
		if not duel.arena._slab_tracking(slab):
			break
		await physics_frame
	var locked: Vector2 = slab["center"]
	duel.arena.knight.position = locked + Vector2(100, 0)
	await _wait_for_key(slab, "start")
	_check(slab["center"] == locked and duel.health == 100
		and Ruins.touches(slab, duel.arena.elapsed, locked, 12.0)
		and not Ruins.touches(slab, duel.arena.elapsed, locked + Vector2(100, 0), 12.0),
		"the frozen area hits only the landing site and leaving it avoids damage")


func _check_rift() -> void:
	var rift := duel.arena.cues[0]
	var standing := duel.arena.knight.position
	var target := Vector2(369, 150)
	duel.arena.knight.position = target
	await _wait_for_key(rift, "lanes")
	duel.arena.knight.position = standing
	var lanes: Array = rift["lanes"]
	var area := rift.duplicate()
	area["start"] = 0.0
	_check(lanes.size() == 3, "the ground pound opens three lanes")
	var step := 5
	var age := .035 + step * Ruins.STONE_INTERVAL + Ruins.STONE_LIFE * .5
	var aimed := false
	for lane: int in lanes.size():
		var path: PackedVector2Array = lanes[lane]
		var focused := path.find(target) - 1
		if focused >= 0:
			var arrival := .035 + focused * Ruins.STONE_INTERVAL + Ruins.STONE_LIFE * .5
			aimed = Ruins.touches(area, arrival, target, 12.0)
		var stone := path[step + 1]
		_check(Ruins.touches(area, age, stone, 12) and not Ruins.touches(area, .0, stone, 12),
			"a stone hurts only when the rising wave reaches it")
		if lane + 1 < lanes.size():
			var next_path: PackedVector2Array = lanes[lane + 1]
			var middle := stone.lerp(next_path[step + 1], .5)
			_check(not Ruins.touches(area, age, middle, 28), "the two gaps fit the knight with room to spare")
	_check(rift["center"] == target and aimed, "the wave reaches the knight's position at the start of the windup")
	var bounds := duel.arena.bounds
	var origin: Vector2 = lanes[0][0]
	for edge: Vector2 in [bounds.position + Vector2(12, 12), Vector2(bounds.end.x - 12, 12)]:
		var cue: Dictionary = {}
		Ruins.prepare_rift(cue, bounds, origin, edge)
		var edge_lanes: Array = cue["lanes"]
		_check(edge_lanes.any(func(path: PackedVector2Array) -> bool: return path.has(edge)),
			"one lane aims exactly at the knight near either top corner")
		for path: PackedVector2Array in edge_lanes:
			for point: Vector2 in path:
				_check(bounds.has_point(point), "aimed stones stay on the arena floor")


func _record_slab(kind: String) -> void:
	if kind == Ruins.SLAB:
		var area: Dictionary = duel.arena.hazards.areas.back()
		var pile := int(area["rubble"])
		_check(not slab_piles.has(pile), "an intact pile is used before returning to a previous one")
		slab_piles.append(pile)


func _choose_on_canvas(letter: String) -> void:
	await process_frame
	for choice: Button in duel.hud._letters.get_children():
		if choice.text != letter:
			continue
		var rect := choice.get_global_rect()
		_check(rect.position.x > duel.hud.slot_point(duel.hud._word_tiles.glyphs.size() - 1).x + 25.0
			and rect.end.x <= Duel.VIEW_SIZE.x and rect.end.y < duel.arena._origin.y,
			"the letter button fits beside the template above the arena")
		for pressed: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = rect.get_center()
			event.global_position = event.position
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			root.push_input(event, true)
		return
	_check(false, "choice %s exists" % letter)


func _finished(victory: bool, hero_hp: int, enemy_hp: int) -> void:
	finished += 1
	_check(victory and hero_hp > 0 and enemy_hp == 0, "the story adapter receives the final result")


func _check(ok: bool, subject: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", subject)
