extends SceneTree

const Arena := preload("res://scripts/battle_lab/lab_arena.gd")
const Knight := preload("res://scripts/battle_lab/lab_knight.gd")
var arena := Arena.new()
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.add_child(arena)
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/battle_lab/balance.json"))
	var delta := 1.0 / 60.0
	for enemy: Dictionary in config["enemies"]:
		for pattern: String in enemy["patterns"]:
			var definition: Dictionary = config["patterns"][pattern]
			for difficulty: Dictionary in config["difficulties"]:
				var passed := false
				for variant: int in range(80):
					arena.start(config, definition, difficulty, float(enemy["duration"]), false)
					var shown_attack := false
					for frame: int in range(ceil(float(enemy["duration"]) / delta) + 2):
						var time := frame * delta
						var target := Vector2(.19 + (variant % 5) * .155, .16 + (variant / 5 % 4) * .22)
						if variant >= 20:
							target.x = .5 + (.20 + (variant % 3) * .05) * sin(time * (1.45 + variant % 7 * .29) + variant * .54)
						var direction := (target * arena.bounds.size - arena.knight.position) / (float(config["hero"]["speed"]) * delta)
						arena.advance(delta, direction.limit_length(), false)
						shown_attack = shown_attack or not arena.bullets.is_empty() or not arena.puddles.is_empty()
						if arena.hit_count > 0 or not arena.active:
							break
					if arena.hit_count == 0 and not arena.active and shown_attack:
						passed = true
						print("PASS ", pattern, " / ", difficulty["name"], " route ", variant + 1)
						break
				_check(passed, "safe complete route for %s / %s" % [pattern, difficulty["name"]])
	var bounds := Rect2(0, 0, 440, 184)
	var knight := Knight.new()
	knight.setup(config["hero"], config["shield"], bounds.get_center())
	var origin := knight.position
	knight.move(.20, Vector2.RIGHT, false, bounds)
	var normal := knight.position.distance_to(origin)
	knight.setup(config["hero"], config["shield"], bounds.get_center())
	knight.move(.20, Vector2.RIGHT, true, bounds)
	_check(is_equal_approx(knight.position.distance_to(origin) / normal, float(config["shield"]["slowdown"])), "shield slows movement")
	_check(knight.contact(true) == Knight.Contact.BLOCK, "shield blocks permitted shots")
	_check(knight.contact(false) == Knight.Contact.HIT, "shield cannot block puddles")
	_check(knight.contact(false) == Knight.Contact.IGNORED, "invulnerability consumes no HP")
	knight.move(.81, Vector2.ZERO, false, bounds)
	_check(knight.contact(false) == Knight.Contact.HIT, "invulnerability expires")
	print("PASS: 33 paths and shield collision rules" if failures == 0 else "FAILURES %s" % failures)
	quit(failures)

func _check(ok: bool, subject: String) -> void:
	if not ok:
		printerr("FAIL: ", subject)
		failures += 1
