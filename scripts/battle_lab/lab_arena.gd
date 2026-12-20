extends Control

signal hit(damage: int)
signal blocked
signal completed(perfect: bool)
signal volley_warned(fire_at: float)
signal volley_fired(at: float)
signal rune_collected(letter: String)

const KnightStyle := preload("res://scripts/battle_lab/knight_style.gd")
const Knight := preload("res://scripts/battle_lab/lab_knight.gd")
const Patterns := preload("res://scripts/battle_lab/lab_patterns.gd")
const Hazards := preload("res://scripts/battle_lab/lab_hazards.gd")
const AttackShadows := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
const HERO := preload("res://assets/battle_lab/fighters/knight/idle.png")
const GOLD := Color("#ffd98c")
const PURPLE := Color("#b17cec")

var knight := Knight.new()
var hazards := Hazards.new()
var bounds := Rect2()
var settings: Dictionary
var cues: Array[Dictionary] = []
var bullets: Array[Dictionary] = []
var puddles: Array[Dictionary] = []
var runes: Array[Dictionary] = []
var elapsed := 0.0
var duration := 0.0
var tempo := 1.0
var active := false
var hitboxes := false
var hit_count := 0
var _block_flash := 0.0
var _hunt_settings: Dictionary = {}
var _hunt_pattern: Dictionary = {}
var _hunt_difficulty: Dictionary = {}
var _hunt_timing: Dictionary = {}
var _wave_end := 0.0
var _wave_hits := 0
var _wave_tempo := 1.0
var _preview_at := -1.0


func start(config: Dictionary, definition: Dictionary, difficulty: Dictionary, seconds: float, debug_hitboxes: bool,
		letters: Array = [], teach_first_attack := false) -> void:
	settings = config["arena"]
	bounds = Rect2(Vector2.ZERO, Vector2(float(settings["width"]), float(settings["height"])))
	duration = seconds
	_wave_tempo = float(definition.get("tempo", 1.0))
	hitboxes = debug_hitboxes
	elapsed = 0.0
	hit_count = 0
	_block_flash = 0.0
	bullets.clear()
	puddles.clear()
	hazards.areas.clear()
	runes.clear()
	_wave_end = duration
	_wave_hits = 0
	var timing: Dictionary = config["timing"]
	if not letters.is_empty():
		_hunt_settings = config["hunt"]
		_hunt_pattern = definition
		_hunt_difficulty = difficulty
		_hunt_timing = timing.duplicate()
		_hunt_timing["first_shot"] = _hunt_settings["first_shot"]
		timing = _hunt_timing
		_place_runes(letters)
	cues = Patterns.schedule(definition, difficulty, timing, duration)
	_preview_at = -1.0
	if teach_first_attack:
		for cue: Dictionary in cues:
			var fire_at := float(cue["at"])
			if fire_at > 0.0 and _warning_time(cue) > 0.0 and (_preview_at < 0.0 or fire_at < _preview_at):
				_preview_at = fire_at
	knight.setup(config["hero"], config["shield"], Patterns.point(settings["spawn"], bounds))
	active = true
	queue_redraw()


func stop() -> void:
	active = false
	_preview_at = -1.0
	cues.clear()
	bullets.clear()
	puddles.clear()
	hazards.areas.clear()
	runes.clear()
	queue_redraw()


func has_preview(cue: Dictionary) -> bool:
	return _preview_at >= 0.0 and is_equal_approx(float(cue["at"]), _preview_at)


func advance(real_delta: float, axis: Vector2, shield_held: bool) -> void:
	if not active:
		return
	var delta := real_delta * tempo * _wave_tempo
	elapsed += delta
	_block_flash = maxf(0.0, _block_flash - real_delta)
	knight.move(real_delta, axis, shield_held, bounds)
	for index: int in range(cues.size() - 1, -1, -1):
		var cue := cues[index]
		if elapsed < float(cue["at"]) - _warning_time(cue):
			continue
		if not cue.get("announced", false):
			cue["announced"] = true
			_lock_cue(cue)
			if cue["kind"] != "flood":
				volley_warned.emit(float(cue["at"]))
		if elapsed >= float(cue["at"]):
			cues.remove_at(index)
			_launch(cue)
			if cue["kind"] != "flood":
				volley_fired.emit(elapsed)
	hazards.expired(elapsed)
	for area: Dictionary in hazards.areas:
		if _hazard_hits(area):
			_contact(false, int(area["damage"]))
			if not active:
				return
	_tick_bullets(delta)
	if not active:
		return
	_tick_puddles(delta)
	if not active:
		return
	for rune: Dictionary in runes:
		if knight.position.distance_to(rune["position"]) <= knight.radius + float(_hunt_settings["pickup_radius"]):
			var letter: String = rune["letter"]
			stop()
			rune_collected.emit(letter)
			return
	queue_redraw()
	if elapsed >= _wave_end:
		if runes.is_empty():
			active = false
			completed.emit(hit_count == 0)
		else:
			_repeat_wave()


func time_left() -> float:
	return maxf(0.0, _wave_end - elapsed) / (tempo * _wave_tempo)


func _place_runes(letters: Array) -> void:
	var margin := float(_hunt_settings["rune_margin"])
	var height := float(_hunt_settings["rune_y"])
	for index: int in letters.size():
		var x := lerpf(margin, 1.0 - margin, float(index) / maxi(1, letters.size() - 1))
		runes.append({"position": bounds.position + Vector2(x, height) * bounds.size, "letter": String(letters[index])})


func _repeat_wave() -> void:
	var perfect := _wave_hits == hit_count
	_wave_hits = hit_count
	bullets.clear()
	puddles.clear()
	cues = Patterns.schedule(_hunt_pattern, _hunt_difficulty, _hunt_timing, duration)
	var restart_at := elapsed + float(_hunt_settings["wave_pause"])
	for cue: Dictionary in cues:
		cue["at"] += restart_at
	_wave_end = restart_at + duration
	completed.emit(perfect)


func _lock_cue(cue: Dictionary) -> void:
	if cue["kind"] == "aim":
		cue["target"] = knight.position
	elif Hazards.accepts(cue["kind"]):
		Hazards.lock(cue, bounds, knight.position)


func _hazard_hits(area: Dictionary) -> bool:
	return Hazards.contains(area, bounds, elapsed, knight.position, knight.radius)


func _launch(cue: Dictionary) -> void:
	var radius := _radius(cue)
	var speed := float(settings["projectile_speed"]) * float(cue["speed"])
	if Hazards.accepts(cue["kind"]):
		var center := hazards.add(cue, bounds, elapsed)
		if cue.has("splash"):
			_radial(center, speed, radius * .77, true, int(cue["splash"]), .27, [], _damage({}))
		return
	var origins := Patterns.sources(cue, bounds, radius)
	var direction_sign := -1.0 if cue.get("reverse", false) else 1.0
	var source := origins[0]
	var damage := _damage(cue)
	var blockable: bool = cue["blockable"]
	match String(cue["kind"]):
		"v", "h":
			var axis := Vector2.DOWN if cue["kind"] == "v" else Vector2.RIGHT
			for origin: Vector2 in origins:
				_add_bullet(origin, axis * speed * direction_sign, radius, blockable, damage)
		"aim":
			var target: Vector2 = cue["target"]
			_add_bullet(source, source.direction_to(target) * speed, radius, blockable, damage)
			if cue.get("stop_at_target", false):
				var bullet: Dictionary = bullets.back()
				bullet["landing"] = source.distance_to(target) / speed
				bullet["stop_at_target"] = true
		"ring":
			_radial(source, speed, radius, blockable, int(cue["rays"]), float(cue["angle"]), cue.get("skip", []), damage)
		"pool":
			var fall := source + Vector2.UP * minf(source.y + radius, 84.0)
			var travel := float(settings["drop_travel"])
			_add_bullet(fall, (source - fall) / travel, radius, false, damage, travel)


func _radial(origin: Vector2, speed: float, radius: float, blockable: bool, count: int, rotation: float, skip: Array, damage: int) -> void:
	for ray: int in count:
		if not skip.has(ray):
			var angle := TAU * ray / count + rotation
			_add_bullet(origin, Vector2.from_angle(angle) * speed, radius, blockable, damage)


func _add_bullet(origin: Vector2, velocity: Vector2, radius: float, blockable: bool, damage: int, landing := -1.0) -> void:
	bullets.append({"position": origin, "velocity": velocity, "radius": radius, "blockable": blockable,
		"damage": damage, "landing": landing})


func _tick_bullets(delta: float) -> void:
	for index: int in range(bullets.size() - 1, -1, -1):
		var bullet := bullets[index]
		var before: Vector2 = bullet["position"]
		var landing := float(bullet["landing"])
		var stop_at_target: bool = bullet.get("stop_at_target", false)
		var step := minf(landing, delta) if landing >= 0.0 else delta
		var position: Vector2 = before + bullet["velocity"] * step
		bullet["position"] = position
		var nearest := Geometry2D.get_closest_point_to_segment(knight.position, before, position)
		if nearest.distance_squared_to(knight.position) <= pow(float(bullet["radius"]) + knight.radius, 2):
			var collision := _contact(bullet["blockable"], _damage(bullet))
			if not active:
				return
			if collision and (landing < 0.0 or stop_at_target):
				bullets.remove_at(index)
				continue
		if landing >= 0.0:
			bullet["landing"] = landing - step
			if bullet["landing"] <= 0.0001:
				if not stop_at_target:
					puddles.append({"position": position, "time": float(settings["puddle_duration"])})
				bullets.remove_at(index)
		elif not _projectile_bounds(float(bullet["radius"])).has_point(position):
			bullets.remove_at(index)


func _projectile_bounds(radius: float) -> Rect2:
	return bounds.grow(radius + 4.0)


func _tick_puddles(delta: float) -> void:
	for index: int in range(puddles.size() - 1, -1, -1):
		var pool := puddles[index]
		pool["time"] -= delta
		if pool["time"] <= 0.0:
			puddles.remove_at(index)
		elif knight.position.distance_squared_to(pool["position"]) <= pow(float(settings["puddle_radius"]) + knight.radius, 2):
			_contact(false, _damage(pool))
			if not active:
				return


func _contact(blockable: bool, damage: int) -> bool:
	match knight.contact(blockable):
		Knight.Contact.BLOCK:
			_block_flash = .18
			blocked.emit()
			return true
		Knight.Contact.HIT:
			hit_count += 1
			hit.emit(damage)
			return true
	return false


func _damage(item: Dictionary) -> int:
	return int(item.get("damage", settings["projectile_damage"]))


func _warning_time(cue: Dictionary) -> float:
	return float(cue.get("warning", settings["warning"]))


func _radius(cue: Dictionary) -> float:
	var explicit := float(cue["radius"])
	return explicit if explicit > 0.0 else float(settings["projectile_radius"])


func _draw() -> void:
	if not active:
		return
	var ratio := minf(size.x / bounds.size.x, size.y / bounds.size.y)
	var offset := (size - bounds.size * ratio) * .5
	draw_set_transform(offset, 0.0, Vector2.ONE * ratio)
	draw_rect(bounds, Color("#0d1021"))
	for x: int in range(24, int(bounds.size.x), 24):
		draw_line(Vector2(x, 0), Vector2(x, bounds.size.y), Color("#1c213b"), 1)
	for y: int in range(24, int(bounds.size.y), 24):
		draw_line(Vector2(0, y), Vector2(bounds.size.x, y), Color("#1c213b"), 1)
	_draw_attacks()
	for rune: Dictionary in runes:
		_draw_rune(rune)
	if knight.invulnerability <= 0.0 or floori(knight.invulnerability * 15) % 2 == 0:
		draw_texture_rect(KnightStyle.texture(HERO), Rect2(knight.position - Vector2(18, 19), Vector2(36, 31)), false)
	if knight.guarding:
		draw_arc(knight.position, 16, -.9, 2.4, 18, GOLD, 2 if _block_flash <= 0.0 else 4)
	if hitboxes:
		draw_arc(knight.position, knight.radius, 0, TAU, 20, Color.GREEN_YELLOW, 1)
	draw_rect(bounds, Color("#d6b7ef"), false, 2)


func _draw_attacks() -> void:
	for area: Dictionary in hazards.areas:
		_draw_hazard(area)
	for cue: Dictionary in cues:
		if cue.get("announced", false):
			_draw_warning(cue)
	for pool: Dictionary in puddles:
		_draw_puddle(pool)
	_draw_projectile_shadows()
	for bullet: Dictionary in bullets:
		_draw_bullet(bullet)


func _draw_projectile_shadows() -> void:
	_paint_projectile_shadows(self)


func _paint_projectile_shadows(canvas: CanvasItem) -> void:
	for bullet: Dictionary in bullets:
		var point: Vector2 = bullet["position"]
		var radius := float(bullet["radius"])
		var landing := float(bullet["landing"])
		if landing >= 0.0:
			var velocity: Vector2 = bullet["velocity"]
			var height := absf(velocity.y * landing)
			var nearness := 1.0 - smoothstep(0.0, 88.0, height)
			AttackShadows.shadow(canvas, point + velocity * landing + Vector2(2, 2),
				radius * lerpf(1.28, 1.0, nearness), lerpf(.36, .72, nearness))
		else:
			AttackShadows.shadow(canvas, point + Vector2(3, 12.0 + radius * .94), radius)


func _draw_hazard(area: Dictionary) -> void:
	Hazards.draw(self, area, bounds, elapsed, false, hitboxes)


func _draw_puddle(pool: Dictionary) -> void:
	var radius := float(settings["puddle_radius"])
	draw_circle(pool["position"], radius, Color("#3d154c"))
	draw_arc(pool["position"], radius - 1.0, 0, TAU, 22, Color("#be63e7"), 2)
	if hitboxes:
		draw_arc(pool["position"], radius, 0, TAU, 22, Color.RED, 1)


func _draw_bullet(bullet: Dictionary) -> void:
	var at: Vector2 = bullet["position"]
	var radius := float(bullet["radius"])
	draw_circle(at, radius, Color("#241230"))
	draw_arc(at, radius - 1, .1, PI * 1.72, 13, PURPLE, 2)
	draw_rect(Rect2(at - Vector2(radius * .42, radius * .48), Vector2(3, 3)), Color("#e2b9ff"))
	if hitboxes:
		draw_arc(at, radius, 0, TAU, 18, Color.CORAL if bullet["blockable"] else Color.RED, 1)


func _draw_rune(rune: Dictionary) -> void:
	var at: Vector2 = rune["position"]
	var radius := float(_hunt_settings["pickup_radius"])
	var tile := Rect2(at - Vector2.ONE * (radius + 2.0), Vector2.ONE * (radius + 2.0) * 2.0)
	draw_rect(tile, Color("#182537"))
	draw_rect(tile, Color("#efcb8d"), false, 1.5)
	var font := ThemeDB.fallback_font
	var letter: String = rune["letter"]
	var text_size := 19
	var width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	draw_string(font, Vector2(at.x - width * .5, at.y + 7.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, GOLD)
	if hitboxes:
		draw_arc(at, radius, 0, TAU, 20, Color.GOLD, 1)


func _draw_warning(cue: Dictionary) -> void:
	if not has_preview(cue) and not hitboxes:
		return
	if Hazards.accepts(cue["kind"]):
		Hazards.draw(self, cue, bounds, elapsed, true, hitboxes)
		return
	var radius := _radius(cue)
	var tint := Color(0.72, 0.43, 0.93, .26)
	for at: Vector2 in Patterns.sources(cue, bounds, radius):
		match String(cue["kind"]):
			"v":
				draw_rect(Rect2(at.x - radius, 0, radius * 2, bounds.size.y), tint)
			"h":
				draw_rect(Rect2(0, at.y - radius, bounds.size.x, radius * 2), tint)
			"aim":
				draw_dashed_line(at, cue.get("target", knight.position), Color("#d69be7"), 2, 6)
			"pool", "ring":
				var circle := float(settings["puddle_radius"]) if cue["kind"] == "pool" else radius * 2.0
				if cue["kind"] == "pool":
					var drop := minf(at.y + radius, 84.0)
					draw_rect(Rect2(at.x - radius, at.y - drop, radius * 2.0, drop), tint)
				draw_circle(at, circle, tint)
				draw_arc(at, circle, 0, TAU, 20, Color("#d69be7"), 2)
				if cue["kind"] == "ring" and cue.has("skip"):
					_draw_ring_directions(at, cue, circle)


func _draw_ring_directions(at: Vector2, cue: Dictionary, radius: float) -> void:
	for ray: int in int(cue["rays"]):
		if not cue["skip"].has(ray):
			var vector := Vector2.from_angle(TAU * ray / int(cue["rays"]) + float(cue["angle"]))
			draw_line(at + vector * radius, at + vector * (radius + 9), Color("#d69be7"), 1)
