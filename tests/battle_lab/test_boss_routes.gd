extends SceneTree

const Arena := preload("res://scripts/battle_lab/lab_arena.gd")
const Boss := preload("res://scripts/battle_lab/lab_boss.gd")
const Hazards := preload("res://scripts/battle_lab/lab_hazards.gd")
const STEP := 1.0 / 60.0

var arena := Arena.new()
var failures := 0
var paths := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.add_child(arena)
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/battle_lab/balance.json"))
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Boss.DATA))
	var boss := Boss.new()
	for stage: int in data["phases"].size():
		boss.start(data, {"stage": stage})
		var config := boss.arena_config(base)
		var stage_data := boss.phase_data()
		for key: String in stage_data["patterns"]:
			for difficulty: Dictionary in base["difficulties"]:
				if stage == 1:
					# Test every phase-II pattern with all four permanent flood strips active.
					boss.flooded.assign([0, 1, 2, 3])
				var attack := boss.prepare_attack(key)
				var seconds := float(stage_data["duration"])
				_safe_route(config, attack, difficulty, seconds, key)
	_check_flood(base, data)
	_check_successive_cleanses(base, data)
	_check_target_lock(base, data)
	_check_arm_count(data)
	print("PASS: %d unshielded Klyaksa routes, flood bounds and warning lock" % paths if not failures else "FAILURES %d" % failures)
	quit(failures)


func _safe_route(config: Dictionary, attack: Dictionary, difficulty: Dictionary, seconds: float, key: String) -> void:
	var succeeded := false
	for candidate: int in range(120):
		arena.start(config, attack, difficulty, seconds, false)
		var saw_attack := false
		for frame: int in range(ceil(seconds / STEP) + 2):
			var t := frame * STEP
			var target := Vector2(.27 + (candidate % 7) * .076, .13 + (floori(candidate / 7.0) % 5) * .18)
			if candidate >= 35:
				target.x = .5 + (.10 + (candidate % 3) * .05) * sin(t * (1.25 + candidate % 9 * .22) + candidate * .43)
				target.y = .49 + .33 * sin(t * (1.1 + candidate % 6 * .2) + candidate * .20)
			var direction := (target * arena.bounds.size - arena.knight.position) / (float(config["hero"]["speed"]) * STEP)
			arena.advance(STEP, direction.limit_length(), false)
			saw_attack = saw_attack or not (arena.bullets.is_empty() and arena.puddles.is_empty())
			for area: Dictionary in arena.hazards.areas:
				saw_attack = saw_attack or area["kind"] != "flood"
			if not arena.active or arena.hit_count > 0:
				break
		if not arena.active and arena.hit_count == 0 and saw_attack:
			paths += 1
			succeeded = true
			print("PASS ", key, " / ", difficulty["name"], " route ", candidate + 1)
			break
	_check(succeeded, "safe route for %s / %s" % [key, difficulty["name"]])


func _check_flood(base: Dictionary, data: Dictionary) -> void:
	var boss := Boss.new()
	boss.start(data, {"stage": 1})
	var config := boss.arena_config(base)
	var cleared: Array[int] = []
	for turn: int in range(9):
		var attack := boss.prepare_attack(boss.next_pattern("rising"))
		if turn == 0:
			arena.start(config, attack, base["difficulties"][1], 6.5, true)
			arena.knight.position = Vector2(18, 55)
			for frame: int in range(50):
				arena.advance(STEP, Vector2.ZERO, true)
			_check(arena.hit_count == 0, "a flood warning deals no damage")
			for frame: int in range(40):
				arena.advance(STEP, Vector2.ZERO, true)
			_check(arena.hit_count == 1, "an active flood hits through the shield")
			var flood := arena.hazards.areas[0]
			var full_width := boss.flood_width() * arena.bounds.size.x
			var edge := Hazards.rectangles(flood, arena.bounds, arena.elapsed, false)[0]
			_check(edge.size.x > 0.0 and edge.size.x < full_width, "flood has a moving edge after the warning")
			for frame: int in range(20):
				arena.advance(STEP, Vector2.ZERO, false)
			edge = Hazards.rectangles(flood, arena.bounds, arena.elapsed, false)[0]
			_check(is_equal_approx(edge.size.x, full_width), "flood stops at the marked boundary")
		var unsafe_width := boss.flood_width() * boss.flooded.size()
		_check(unsafe_width <= .5 and boss.flooded.size() <= 4, "flood has a finite bound")
		for tile: int in cleared:
			_check(not boss.flooded.has(tile), "cleaned tile stays dry")
		if turn >= 4 and not boss.flooded.is_empty():
			boss.golden_hit(92)
			_check(not boss.flooded.has(boss.last_clean), "golden hit removes a strip")
			cleared.append(boss.last_clean)
	_check(cleared.size() == 4 and boss.cleared_enough(), "four existing strips can be cleared")


func _check_successive_cleanses(base: Dictionary, data: Dictionary) -> void:
	var boss := Boss.new()
	boss.start(data, {"stage": 1})
	var hp := boss.phase_hp(1)
	var cleansed: Array[int] = []
	for strike: int in range(4):
		var attack := boss.prepare_attack(boss.next_pattern(""))
		if strike == 0:
			var onsets: Array[float] = []
			for cue: Dictionary in attack["steps"]:
				if cue["kind"] == "flood":
					onsets.append(float(cue["at"]))
			_check(onsets.size() == 3 and onsets[2] > onsets[0], "third opening strip warns and arrives later")
		for id: int in cleansed:
			_check(not boss.flooded.has(id), "successful defence preserves previously cleared strips")
		hp -= int(base["hero"]["sword_damage"])
		boss.golden_hit(hp)
		_check(boss.last_clean >= 0, "each of four regular strikes reclaims a strip")
		cleansed.append(boss.last_clean)
	_check(cleansed == [2, 3, 1, 0] and boss.cleared_enough(), "each clearance joins the center without requiring errors")


func _check_arm_count(data: Dictionary) -> void:
	var boss := Boss.new()
	boss.start(data, {"stage": 0})
	for test_case: Array in [[180, 3], [150, 2], [135, 1]]:
		boss.golden_hit(test_case[0])
		var attack := boss.prepare_attack("vertical")
		_check(attack["steps"].size() == int(test_case[1]), "fewer live arms supply fewer swipes")


func _check_target_lock(base: Dictionary, data: Dictionary) -> void:
	var boss := Boss.new()
	boss.start(data, {"stage": 0})
	var definition := boss.prepare_attack(boss.next_pattern("target"))
	arena.start(boss.arena_config(base), definition, base["difficulties"][1], 5.5, true)
	while arena.elapsed < .44:
		arena.advance(STEP, Vector2.ZERO, false)
	var lock: Vector2 = arena.cues[0]["center"]
	while arena.elapsed < 1.23:
		arena.advance(STEP, Vector2.RIGHT, false)
	_check(arena.hazards.areas[0]["center"] == lock, "aimed tentacle preserves warning position")
	_check(arena.hit_count == 0 and arena.knight.position.distance_to(lock) > 40.0, "aimed tentacle can be escaped")


func _check(ok: bool, subject: String) -> void:
	if not ok:
		printerr("FAIL: ", subject)
		failures += 1
