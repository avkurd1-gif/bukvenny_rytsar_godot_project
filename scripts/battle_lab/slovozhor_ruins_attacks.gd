extends RefCounted

const Art := preload("res://scripts/battle_lab/slovozhor_art.gd")
const Shadows := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
const SLAB := "slab"
const RIFT := "rift"
const PALM := "palm"
const RUBBLE_OFFSETS := [Vector2(-227, -21), Vector2(-148, -53), Vector2(-78, -13),
	Vector2(89, -47), Vector2(167, -15), Vector2(247, -38)]
const RUBBLE_CAPS := [Vector2(59, 27), Vector2(65, 30), Vector2(46, 22),
	Vector2(49, 25), Vector2(57, 29), Vector2(64, 24)]
const RUBBLE_LIFT := 12.0
const RIFT_SPREAD := .68
const STONES_PER_LANE := 8
const STONE_INTERVAL := .145
const STONE_LIFE := .36
const CRACK := Color("#ba2248")
const STONE := Color("#625665")
const STONE_FACE := Color("#302936")
const PALM_SHAPE := [Vector2(-.52, -.65), Vector2(.44, -.62), Vector2(.49, -.09),
	Vector2(.66, .32), Vector2(.50, .41), Vector2(.31, .06), Vector2(.31, .66),
	Vector2(.14, .72), Vector2(.04, .20), Vector2(-.02, .83), Vector2(-.23, .79),
	Vector2(-.26, .21), Vector2(-.37, .68), Vector2(-.53, .58), Vector2(-.44, .03),
	Vector2(-.74, .22), Vector2(-.88, .07), Vector2(-.61, -.24)]


static func rubble_origin(feet: Vector2, index: int) -> Vector2:
	return (feet + Vector2(RUBBLE_OFFSETS[index])).round()


static func draw_rubble(canvas: CanvasItem, at: Vector2, index: int, cap_present: bool) -> void:
	var cap: Vector2 = RUBBLE_CAPS[index]
	var extent := cap + Vector2(11, 5 + index % 2 * 3)
	var foundation := Rect2(at - extent * .5 + Vector2(0, 4), extent)
	_shadow(canvas, foundation, .67)
	_stone(canvas, foundation, 0, 9.0, index + 1, .60)
	_stone(canvas, Rect2(at + Vector2(-cap.x * .57, -7 + index % 3 * 4), cap * Vector2(.48, .63)),
		4.0, 7.0, index + 2, .70)
	_stone(canvas, Rect2(at + Vector2(6, -8 - index % 2 * 6), cap * Vector2(.43, .73)),
		3.0, 7.0, index + 3, .65)
	if cap_present:
		_stone(canvas, Rect2(at - cap * .5, cap), RUBBLE_LIFT, 10.0, index, .78)


static func prepare_rift(cue: Dictionary, bounds: Rect2, origin: Vector2, target: Vector2) -> void:
	var aim := Vector2.DOWN.angle_to(origin.direction_to(target))
	var first_angle := aim - RIFT_SPREAD
	var aimed_lane := 1
	# Keep separated lanes even when the knight is close to a side wall.
	if first_angle < -PI * .5:
		first_angle = aim
		aimed_lane = 0
	elif aim + RIFT_SPREAD > PI * .5:
		first_angle = aim - RIFT_SPREAD * 2.0
		aimed_lane = 2
	var arena := bounds.grow(-8.0)
	var lanes: Array[PackedVector2Array] = []
	for lane: int in range(3):
		var direction := Vector2.DOWN.rotated(first_angle + RIFT_SPREAD * lane)
		var wall := arena.end.x if direction.x > 0 else arena.position.x
		var across := INF if is_zero_approx(direction.x) else (wall - origin.x) / direction.x
		var down := INF if direction.y < .001 else (arena.end.y - origin.y) / direction.y
		var distance := minf(across, down)
		var near := distance * .20
		var target_step := -1
		if lane == aimed_lane:
			var reach := origin.distance_to(target)
			near = minf(near, reach)
			target_step = roundi(inverse_lerp(near, distance, reach) * (STONES_PER_LANE - 1))
		var path := PackedVector2Array([origin])
		for step: int in STONES_PER_LANE:
			var reach := lerpf(near, distance, float(step) / (STONES_PER_LANE - 1))
			var jag := (float((step * 7 + lane * 3) % 9) - 4.0) * 1.4
			var point := origin + direction * reach + direction.orthogonal() * jag
			path.append(target if step == target_step else point.clamp(arena.position, arena.end).round())
		lanes.append(path)
	cue["lanes"] = lanes


static func touches(area: Dictionary, elapsed: float, point: Vector2, radius: float) -> bool:
	var age := elapsed - float(area["start"])
	if age < 0.0:
		return false
	match String(area["kind"]):
		SLAB:
			return age < .17 and _touches_rect(_slab_rect(area, area["center"]), point, radius)
		PALM:
			return age < .15 and point.distance_to(area["center"]) <= float(area["impact_radius"]) + radius
		RIFT:
			for path: PackedVector2Array in area["lanes"]:
				for step: int in STONES_PER_LANE:
					if _lift(age, step) >= 5.0 and _touches_rect(_rift_rect(path, step), point, radius):
						return true
	return false


static func draw_warning(canvas: CanvasItem, cue: Dictionary, elapsed: float, clock: float, preview: bool) -> void:
	var progress := smoothstep(float(cue["at"]) - float(cue["warning"]), float(cue["at"]), elapsed)
	match String(cue["kind"]):
		SLAB:
			var lock_at := float(cue["at"]) - float(cue["hold"])
			var source: Vector2 = cue["source"]
			var target: Vector2 = cue["center"]
			var pile := int(cue["rubble"])
			var cap: Vector2 = RUBBLE_CAPS[pile]
			var slide := smoothstep(float(cue["at"]) - float(cue["warning"]) + .09, lock_at, elapsed)
			var ground := source.lerp(target, slide)
			var height := lerpf(RUBBLE_LIFT, 124.0, smoothstep(0.0, .66, slide))
			height *= 1.0 - pow(smoothstep(lock_at, float(cue["at"]), elapsed), 2.5)
			var extent := cap.lerp(_slab_size(cue), slide)
			var footprint := Rect2(ground - extent * .5, extent)
			_shadow(canvas, footprint, .52 + .31 * slide + (.1 if preview else 0.0))
			if slide < .99:
				Art.tether(canvas, cue["hand"], ground - Vector2(0, height), clock, .73 * sin(progress * PI))
				_dust(canvas, source, progress, 36.0, pile)
			_stone(canvas, footprint, height, lerpf(10.0, 17.0, slide), pile, .78 + slide * .22)
		RIFT:
			for path: PackedVector2Array in cue["lanes"]:
				var length := path.size() if preview else 3
				var shade := .37 if preview else .19
				_draw_crack(canvas, path.slice(0, length), progress * shade)
				for step: int in mini(length - 1, 3):
					var tremor := absf(sin(clock * 33.0 + step * 2.2)) * progress * 4.0
					_stone(canvas, _rift_rect(path, step).grow(-5.0), tremor, 3.0, step, progress * .65)
		PALM:
			var target: Vector2 = cue["center"]
			var strength := smoothstep(.1, .81, progress)
			var radius := float(cue["impact_radius"])
			Shadows.shadow(canvas, target, radius * lerpf(.8, 1.0, strength), strength * (.69 if preview else .53))
			Art.glow(canvas, target, Vector2(2.6, 1.2) * radius, Art.ENERGY, strength * (.27 if preview else .16))
			Art.sparks(canvas, target, Vector2.UP, clock, strength * (.80 if preview else .54), radius * .74)
			var remaining := float(cue["at"]) - elapsed
			var flight_time := float(cue["flight"])
			if remaining < flight_time:
				var fraction := 1.0 - remaining / flight_time
				var floor_start: Vector2 = cue["launch_floor"]
				var ground := floor_start.lerp(target, fraction)
				Shadows.shadow(canvas, ground, radius * lerpf(.41, .98, fraction), .50)


static func draw_impact(canvas: CanvasItem, area: Dictionary, elapsed: float, clock: float) -> void:
	var age := elapsed - float(area["start"])
	var progress := clampf(age / float(area["duration"]), 0.0, 1.0)
	match String(area["kind"]):
		SLAB:
			var center: Vector2 = area["center"]
			var footprint := _slab_rect(area, center)
			var fade := 1.0 - smoothstep(.57, 1.0, progress)
			_shadow(canvas, footprint, fade * .88)
			_stone(canvas, footprint, 0.0, 17.0 * fade, int(area["rubble"]), fade)
			_dust(canvas, center, progress, 104.0, 5)
		RIFT:
			for path: PackedVector2Array in area["lanes"]:
				_draw_rift(canvas, path, age, progress)
		PALM:
			var center: Vector2 = area["center"]
			var radius := float(area["impact_radius"])
			_draw_palm_impact(canvas, center, radius, age, float(area["angle"]))
			Art.sparks(canvas, center, Vector2.UP, clock, (1.0 - progress) * .83, radius * 1.2)
			_dust(canvas, center, progress, radius * 1.44, 9)


static func draw_palm_cast(canvas: CanvasItem, cue: Dictionary, elapsed: float, clock: float) -> void:
	var hand: Vector2 = cue["hand"]
	var target: Vector2 = cue["center"]
	var angle := float(cue["angle"])
	var fire_at := float(cue["at"])
	var launch := fire_at - float(cue["flight"])
	if elapsed < launch:
		var charge := smoothstep(fire_at - float(cue["warning"]) + .07, launch, elapsed)
		Art.glow(canvas, hand, Vector2(70, 61) * lerpf(.6, 1.0, charge), Art.ENERGY, charge * .90)
		for index: int in range(7):
			var t := fposmod(clock * 2.45 + index / 7.0, 1.0)
			var ray := Vector2.from_angle(index * TAU / 7.0 - clock * 1.8)
			var point := (hand + ray * lerpf(28.0, 4.0, t)).round()
			canvas.draw_line(point, point + ray * 4.0, Color(Art.CORE, charge * sin(t * PI)), 1.7)
		canvas.draw_circle(hand, 2.0 + 4.2 * charge, Color(Art.CORE, charge * .95))
		return
	var flight := clampf(inverse_lerp(launch, fire_at, elapsed), 0.0, 1.0)
	var radius := float(cue["impact_radius"])
	var center := _palm_position(hand, target, flight)
	var trail := _palm_position(hand, target, maxf(0.0, flight - .18))
	var direction := trail.direction_to(center)
	var fade := smoothstep(.0, .13, flight)
	Art.glow(canvas, hand, Vector2(55, 55), Art.CORE, .49 * (1.0 - fade))
	if fade > .01 and not direction.is_zero_approx():
		var side := direction.orthogonal()
		var wake := PackedVector2Array([trail, center + side * (radius * .38), center - side * (radius * .38)])
		canvas.draw_colored_polygon(wake, Color(Art.SHADE, fade * .73))
		Art.glow(canvas, trail, Vector2(86, 73), Art.ENERGY, fade * .45)
		Art.sparks(canvas, trail, -direction, clock, fade * .81, 31.0)
	Art.glow(canvas, center, Vector2(128, 114), Art.ENERGY, .62 + fade * .16)
	_draw_palm(canvas, center, radius * lerpf(.42, 1.0, smoothstep(0.0, .88, flight)), .91, angle)


static func _palm_position(hand: Vector2, target: Vector2, progress: float) -> Vector2:
	return (hand.lerp(target, progress) - Vector2(0, sin(progress * PI) * 21.0)).round()


static func _slab_rect(area: Dictionary, center: Vector2) -> Rect2:
	var extent := _slab_size(area)
	return Rect2(center - extent * .5, extent)


static func _slab_size(area: Dictionary) -> Vector2:
	return Vector2(float(area["width"]), float(area["depth"]))


static func _rift_rect(path: PackedVector2Array, step: int) -> Rect2:
	var extent := Vector2(35.0 + step % 3 * 5.0, 19.0 + step % 2 * 6.0)
	return Rect2(path[step + 1] - extent * .5, extent)


static func _touches_rect(rect: Rect2, point: Vector2, radius: float) -> bool:
	return point.distance_squared_to(point.clamp(rect.position, rect.end)) <= radius * radius


static func _lift(age: float, step: int) -> float:
	var progress := clampf((age - .035 - step * STONE_INTERVAL) / STONE_LIFE, 0.0, 1.0)
	return sin(progress * PI) * (23.0 + step % 3 * 5.0)


static func _draw_rift(canvas: CanvasItem, path: PackedVector2Array, age: float, progress: float) -> void:
	var exposed := minf(1.0 + maxf(0.0, age) / STONE_INTERVAL, STONES_PER_LANE)
	var section := floori(exposed)
	var crack := path.slice(0, section + 1)
	if section < STONES_PER_LANE:
		crack.append(path[section].lerp(path[section + 1], exposed - section))
	var fade := 1.0 - smoothstep(.68, 1.0, progress)
	_draw_crack(canvas, crack, fade)
	for step: int in range(section):
		var height := _lift(age, step)
		if height < 1.0:
			continue
		var ground := _rift_rect(path, step)
		_shadow(canvas, ground, clampf(height / 15.0, .20, .77))
		_stone(canvas, ground, height, 7.0, step, clampf(height / 4.0, .0, 1.0))
		var dust_age := clampf((age - .035 - step * STONE_INTERVAL) / STONE_LIFE, .0, 1.0)
		_dust(canvas, ground.get_center(), dust_age, 19.0, step)


static func _draw_crack(canvas: CanvasItem, path: PackedVector2Array, opacity: float) -> void:
	var ridge := PackedVector2Array([path[0]])
	for index: int in range(1, path.size()):
		var start := path[index - 1]
		var end := path[index]
		var side := start.direction_to(end).orthogonal() * (1.0 if index % 2 == 0 else -1.0)
		var elbow := (start.lerp(end, .47) + side * minf(6.0, start.distance_to(end) * .27)).round()
		ridge.append(elbow)
		ridge.append(end)
		if index % 2 == 0 and start.distance_to(end) > 16.0:
			var branch := (elbow + side * 13.0 + start.direction_to(end) * 5.0).round()
			canvas.draw_line(elbow, branch, Color(CRACK, opacity * .45), 1.7)
	canvas.draw_polyline(ridge, Color("#180c18", opacity * .97), 6.0)
	canvas.draw_polyline(ridge, Color(CRACK, opacity * .83), 2.3)


static func _facets(rect: Rect2) -> PackedVector2Array:
	var edge := rect.size * Vector2(.09, .18)
	return PackedVector2Array([rect.position + Vector2(edge.x, 0), Vector2(rect.end.x - edge.x, rect.position.y + 2.0),
		Vector2(rect.end.x, rect.position.y + edge.y), rect.end - Vector2(edge.x, 1.0),
		Vector2(rect.position.x + edge.x, rect.end.y), Vector2(rect.position.x, rect.end.y - edge.y)])


static func _shadow(canvas: CanvasItem, rect: Rect2, opacity: float) -> void:
	canvas.draw_colored_polygon(_facets(rect.grow(3.0)), Color("#080811", opacity * .40))
	canvas.draw_colored_polygon(_facets(rect), Color("#060609", opacity))


static func _stone(canvas: CanvasItem, ground: Rect2, height: float, thickness: float, seed: int, opacity: float) -> void:
	var slab := Rect2((ground.position - Vector2(0, height)).round(), ground.size)
	var surface := _facets(slab)
	if thickness >= 1.0:
		var below := Vector2(0, thickness)
		for edge: int in range(2, 5):
			var left := surface[edge]
			var right := surface[edge + 1]
			canvas.draw_colored_polygon(PackedVector2Array([left, right, right + below, left + below]),
				Color(STONE_FACE.lightened(.082 if edge == 3 else .01), opacity))
	canvas.draw_colored_polygon(surface, Color(STONE.lightened((seed % 3) * .028), opacity))
	canvas.draw_line(surface[0], surface[1], Color("#93808a", opacity * .76), 2.0)
	canvas.draw_line(surface[4], surface[3], Color("#97909b", opacity * .62), 1.6)
	var seam := PackedVector2Array([slab.position + slab.size * Vector2(.27, .02),
		slab.position + slab.size * Vector2(.38, .31), slab.position + slab.size * Vector2(.34, .57),
		slab.position + slab.size * Vector2(.67, .72), slab.position + slab.size * Vector2(.73, .98)])
	canvas.draw_polyline(seam, Color(STONE_FACE, opacity * .87), 2.0)
	canvas.draw_line(seam[2], slab.position + slab.size * Vector2(.10, .78), Color(STONE_FACE, opacity * .69), 1.2)
	var grain_count := 12 if slab.size.x > 60.0 else 4
	for index: int in grain_count:
		var u := float((index * 17 + seed * 5) % 69) * .01 + .16
		var v := float((index * 31 + seed * 9) % 73) * .01 + .11
		var chip := (slab.position + slab.size * Vector2(u, v)).round()
		var tint := Color("#93808a") if index % 3 == 0 else STONE_FACE
		canvas.draw_rect(Rect2(chip, Vector2(2.0 + index % 3, 1.0 + index % 2)), Color(tint, opacity * .46))


static func _dust(canvas: CanvasItem, center: Vector2, progress: float, reach: float, seed: int) -> void:
	var opacity := smoothstep(.0, .13, progress) * (1.0 - smoothstep(.35, 1.0, progress))
	if opacity <= .01:
		return
	var heavy := reach >= 90.0
	var count := 21 if heavy else 8 if reach > 40.0 else 5
	for index: int in count:
		var axis := Vector2.from_angle((index + seed) * 2.40)
		var ground := center + axis * Vector2(1.0, .55) * reach * (.32 + .75 * progress)
		var lift := sin(progress * PI) * (8.0 + index % 4 * 3.5)
		var chip := (ground - Vector2(0, lift)).round()
		var side := float(3 + index % 4)
		if heavy and index % 3 != 0:
			var puff := Vector2(side * 2.8, side) * (1.0 + progress * .65)
			var curl := Rect2(chip - puff * .5, puff)
			canvas.draw_colored_polygon(_facets(curl), Color("#a39294", opacity * .32))
		else:
			canvas.draw_rect(Rect2(chip, Vector2(side * 1.5, side)), Color("#a39294", opacity * .42))
		if index % (2 if heavy else 3) == 0:
			Shadows.shadow(canvas, ground, 4.0, opacity * .49)
			canvas.draw_colored_polygon(PackedVector2Array([chip, chip + Vector2(6, -2), chip + Vector2(2, 4)]),
				Color(STONE, opacity))


static func _draw_palm_impact(canvas: CanvasItem, center: Vector2, radius: float, age: float, angle: float) -> void:
	var spread := clampf(age / .35, 0.0, 1.0)
	var opacity := 1.0 - smoothstep(.11, 1.0, spread)
	if opacity <= .01:
		return
	Shadows.shadow(canvas, center, radius, opacity * .77)
	Art.glow(canvas, center, Vector2(3.9, 2.7) * radius, Art.ENERGY, opacity * .93)
	Art.glow(canvas, center, Vector2(2.2, 1.31) * radius, Art.CORE, opacity * opacity * .67)
	_draw_palm(canvas, center, radius * (1.0 + .24 * spread), opacity * (1.0 - spread), angle)
	for index: int in range(3):
		var start := angle + index * TAU / 3.0 - .20 * spread
		var crest := PackedVector2Array()
		for vertex: int in range(9):
			var ray := Vector2.from_angle(start + .18 * vertex)
			var reach := radius * (.61 + spread * 1.03 + sin(vertex * .80) * .07)
			crest.append((center + ray * Vector2(1.0, .61) * reach).round())
		canvas.draw_polyline(crest, Color(Art.SHADE, opacity * .76), 8.0 - 4.0 * spread)
		canvas.draw_polyline(crest, Color(Art.ENERGY, opacity * .89), 3.8 - 1.9 * spread)
		canvas.draw_polyline(crest.slice(2, 7), Color(Art.CORE, opacity * .77), 1.8)
	for shard: int in range(13):
		var ray := Vector2.from_angle(shard * 2.4 + angle)
		var reach := radius * (.35 + spread * (1.21 + shard % 4 * .19))
		var point := center + ray * Vector2(1.0, .63) * reach - Vector2(0, sin(spread * PI) * 18.0)
		var tail := point - ray * (5.0 + shard % 3 * 3.1) * (1.0 - spread)
		canvas.draw_line(tail.round(), point.round(), Color(Art.CORE if shard % 3 == 0 else Art.ENERGY, opacity), 2.3)


static func _draw_palm(canvas: CanvasItem, center: Vector2, radius: float, opacity: float, angle: float) -> void:
	var hand := PackedVector2Array()
	var colors := PackedColorArray()
	for point: Vector2 in PALM_SHAPE:
		hand.append((center + point.rotated(angle) * radius).round())
		var heat := smoothstep(-.69, .74, point.y)
		var tint := Color("#801635").lerp(Color("#ff5148"), heat)
		colors.append(Color(tint, opacity))
	canvas.draw_polygon(hand, colors)
	canvas.draw_polyline(hand.slice(2, 16), Color(Art.ENERGY, opacity * .85), 2.6)
	var lifeline := PackedVector2Array()
	for point: Vector2 in [Vector2(-.37, -.47), Vector2(-.20, -.23), Vector2(-.06, -.19), Vector2(.15, .12)]:
		lifeline.append(center + point.rotated(angle) * radius)
	canvas.draw_polyline(lifeline, Color(Art.CORE, opacity * .81), 2.5)
