extends SceneTree

const Lake := preload("res://scripts/battle_lab/klyaksa_arena.gd")
const Boss := preload("res://scripts/battle_lab/lab_boss.gd")
const DT := 1.0 / 60.0

var arena := Lake.new()
var boss := Boss.new()
var config: Dictionary
var failures := 0
var paths := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(arena)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Boss.DATA))
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/battle_lab/balance.json"))
	boss.start(data, 0)
	config = boss.arena_config()
	config["shield"] = base["shield"]
	config["timing"] = base["timing"]
	for stage: int in 3:
		boss.stage = stage
		for variant: int in 2:
			var attack := boss.attack(variant)
			_check(attack == boss.attack(variant + 2), "waves alternate")
			for rate: float in [.65, .80, 1.0, 1.15, 1.43]:
				_find_route(attack, rate)
			_check_warning_and_impact(attack, stage, variant)
			if stage >= 1:
				_check_splash_sequence(attack, stage, variant)
	print("PASS: %d unshielded Klyaksa routes, edge locks, alternating lanes and retargeted splash strikes" % paths if not failures else "FAILURES %d" % failures)
	quit(failures)


func _start(attack: Dictionary, tempo: float) -> void:
	arena.tempo = tempo
	arena.start(config, attack, {"speed": 1.0}, boss.phase_data()["duration"], false, [], true)


func _find_route(attack: Dictionary, tempo: float) -> void:
	for seed: int in range(40):
		_start(attack, tempo)
		for frame: int in range(ceil(arena.duration / (DT * tempo)) + 2):
			var time := frame * DT
			var point := Vector2(.5 + .32 * sin(time * (1.5 + seed % 7 * .19) + seed * .23),
				.51 + .36 * cos(time * (1.67 + seed % 5 * .25) + seed * .31))
			var direction := (point * arena.bounds.size - arena.knight.position) / (float(config["hero"]["speed"]) * DT)
			arena.advance(DT, direction, false)
			if not arena.active or arena.hit_count > 0:
				break
		if not arena.active and arena.hit_count == 0:
			paths += 1
			return
	_check(false, "%s safe route at %.2f" % [attack["name"], tempo])


func _check_warning_and_impact(attack: Dictionary, stage: int, variant: int) -> void:
	_start(attack, 1.0)
	var first := arena.cues[0]
	var spawn := arena.knight.position
	while not first.get("announced", false) and arena.active:
		arena.advance(DT, Vector2.LEFT, false)
	var recorded := arena.knight.position
	_check(first.get("announced", false) and arena.hazards.areas.is_empty() and arena.hit_count == 0,
		"water or shadow warning comes before damage")
	_check(first["locked_target"] == recorded and recorded != spawn,
		"the warning and body tell use the position at the start of the warning, including movement that frame")
	if first["swing"] != "lane":
		_check(first["center"] == recorded, "the circular warning is centered on the last position")
	var locked: Variant = first.get("box", []).duplicate() if first["swing"] == "lane" else first["center"]
	var axis := Vector2.UP if first.get("axis", "") == "h" else Vector2.RIGHT
	for tick: int in 40:
		arena.advance(DT, axis, false)
	_check(locked == (first.get("box", []) if first["swing"] == "lane" else first["center"]), "the warning stays where it began")
	while arena.elapsed < float(first["at"]) + .02:
		arena.advance(DT, Vector2.ZERO, false)
	_check(arena.hazards.areas.size() == 1 and arena.hit_count == 0, "a move off the warning avoids the strike")
	_check(arena.hazards.areas[0]["locked_target"] == recorded and arena.knight.position != recorded,
		"impact and the body follow-through keep the warned target after the knight moves")
	var expected_splash := 4 + variant if stage == 1 else 0
	_check(arena.bullets.size() == expected_splash, "damage droplets appear with the overhead impact in phase II")
	if stage == 2:
		_check(first["axis"] == ("v" if variant == 0 else "h"), "phase III reverses the order of axes")
	if arena.cues.is_empty():
		return
	var second := arena.cues[0]
	# Check that a later strike takes a new target even next to the arena edge.
	arena.knight.position = Vector2.ONE * (arena.knight.radius + 3.0)
	while not second.get("announced", false) and arena.active:
		arena.advance(DT, Vector2.ZERO, false)
	_check(second["locked_target"] == arena.knight.position and second["locked_target"] != recorded,
		"each strike locks the new position at its own warning")
	if second["swing"] == "lane":
		var rect := Lake.Hazards.box(second["box"], arena.bounds)
		_check(arena.bounds.encloses(rect) and rect.has_point(arena.knight.position),
			"an edge warning covers the last position and stays inside the arena")


func _check_splash_sequence(attack: Dictionary, stage: int, variant: int) -> void:
	_start(attack, 1.43)
	var expected := ["overhead", "overhead"]
	if stage == 2:
		expected = ["v", "h", "overhead"] if variant == 0 else ["h", "v", "overhead"]
	_check(arena.cues.size() == expected.size(), "the wave schedules all required strikes")
	if arena.cues.size() != expected.size():
		return
	var last_target := Vector2.INF
	for shape: String in expected:
		var cue := arena.cues.front() as Dictionary
		_check(cue.get("axis", cue["swing"]) == shape, "strikes follow the configured order")
		while not cue.get("announced", false) and arena.active:
			arena.advance(DT, Vector2.ZERO, false)
		var target := arena.knight.position
		_check(cue.get("locked_target", Vector2.INF) == target and target != last_target,
			"the next warning locks the position reached by dodging the previous strike")
		_check(arena.hazards.areas.is_empty(), "the previous impact has ended when the next warning appears")
		var middle := arena.bounds.get_center()
		var direction := Vector2.RIGHT if target.x < middle.x else Vector2.LEFT
		if shape == "h":
			direction = Vector2.DOWN if target.y < middle.y else Vector2.UP
		while arena.elapsed < float(cue["at"]) and arena.active:
			arena.advance(DT, direction, false)
		_check(not arena.hazards.areas.is_empty() and arena.hazards.areas.back().get("locked_target") == target
			and arena.knight.position.distance_to(target) > 60.0, "the warned strike lands after the knight has moved away")
		if shape == "overhead":
			_check(cue.get("center", Vector2.INF) == target, "the splash strike lands at the fixed shadow")
			var new_drops := arena.bullets.filter(func(drop: Dictionary) -> bool:
				return target.distance_to(drop["position"]) < 4.0)
			_check(new_drops.size() == 4 + variant, "every splash strike spawns its own droplets at impact")
		last_target = target


func _check(ok: bool, subject: String) -> void:
	if not ok:
		printerr("FAIL: ", subject)
		failures += 1
