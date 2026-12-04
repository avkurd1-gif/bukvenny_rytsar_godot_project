extends RefCounted

const Art := preload("res://scripts/battle_lab/slovozhor_art.gd")
const Shadows := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
const SLAB := "slab"
const RIFT := "rift"
const INTERCEPT := "intercept"
const RIFT_EXITS := [Vector2(.065, .94), Vector2(.48, .96), Vector2(.92, .94)]
const STONES_PER_LANE := 8
const STONE_INTERVAL := .145
const STONE_LIFE := .36
const CRACK := Color("#ba2248")
const STONE := Color("#625665")
const STONE_FACE := Color("#302936")


static func rubble_origin(bounds: Rect2) -> Vector2:
	return bounds.position + Vector2(47, -17)


static func draw_rubble(canvas: CanvasItem, at: Vector2) -> void:
	var foundation := Rect2(at - Vector2(35, 13), Vector2(72, 29))
	_shadow(canvas, foundation, .59)
	_stone(canvas, foundation, 0, 9.0, 1, .84)
	_stone(canvas, Rect2(at + Vector2(-32, -14), Vector2(34, 20)), 8.0, 10.0, 2, .85)
	_stone(canvas, Rect2(at + Vector2(1, -8), Vector2(29, 21)), 5.0, 8.0, 3, .81)


static func prepare_rift(cue: Dictionary, bounds: Rect2, origin: Vector2) -> void:
	var lanes: Array[PackedVector2Array] = []
	for lane: int in RIFT_EXITS.size():
		var end: Vector2 = bounds.position + bounds.size * RIFT_EXITS[lane]
		var path := PackedVector2Array([origin])
		for step: int in STONES_PER_LANE:
			var progress := lerpf(.20, 1.0, float(step) / (STONES_PER_LANE - 1))
			var jag := (float((step * 7 + lane * 3) % 9) - 4.0) * 1.8
			path.append((origin.lerp(end, progress) + Vector2(jag, 0)).round())
		lanes.append(path)
	cue["lanes"] = lanes


static func touches(area: Dictionary, elapsed: float, point: Vector2, radius: float) -> bool:
	var age := elapsed - float(area["start"])
	if age < 0.0:
		return false
	match String(area["kind"]):
		SLAB:
			return age < .17 and _touches_rect(_slab_rect(area, area["center"]), point, radius)
		INTERCEPT:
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
			var slide := smoothstep(float(cue["at"]) - float(cue["warning"]) + .09, lock_at, elapsed)
			var ground := source.lerp(target, slide)
			var height := lerpf(3.0, 124.0, smoothstep(0.0, .66, slide))
			height *= 1.0 - pow(smoothstep(lock_at, float(cue["at"]), elapsed), 2.5)
			var footprint := _slab_rect(cue, ground)
			_shadow(canvas, footprint, .52 + .31 * slide + (.1 if preview else 0.0))
			if slide < .99:
				Art.tether(canvas, cue["hand"], ground - Vector2(0, height), clock, .73 * sin(progress * PI))
				_dust(canvas, source, progress, 36.0, 0)
			_stone(canvas, footprint, height, 17.0, 0, progress * .66 + .34)
		RIFT:
			for path: PackedVector2Array in cue["lanes"]:
				var length := path.size() if preview else 3
				var shade := .37 if preview else .19
				_draw_crack(canvas, path.slice(0, length), progress * shade)
				for step: int in mini(length - 1, 3):
					var tremor := absf(sin(clock * 33.0 + step * 2.2)) * progress * 4.0
					_stone(canvas, _rift_rect(path, step).grow(-5.0), tremor, 3.0, step, progress * .65)
		INTERCEPT:
			if not cue.has("center"):
				return
			var target: Vector2 = cue["center"]
			var palm: Vector2 = cue["hand"]
			var thread := palm.lerp(target, smoothstep(0.0, .40, progress))
			Art.tether(canvas, palm, thread, clock, lerpf(.28, 1.0, progress))
			if progress > .29:
				Art.sparks(canvas, target, Vector2.UP, clock, progress * (.95 if preview else .69), 19.0)


static func draw_impact(canvas: CanvasItem, area: Dictionary, elapsed: float, clock: float) -> void:
	var age := elapsed - float(area["start"])
	var progress := clampf(age / float(area["duration"]), 0.0, 1.0)
	match String(area["kind"]):
		SLAB:
			var center: Vector2 = area["center"]
			var footprint := _slab_rect(area, center)
			var fade := 1.0 - smoothstep(.57, 1.0, progress)
			_shadow(canvas, footprint, fade * .88)
			_stone(canvas, footprint, 0.0, 17.0 * fade, 0, fade)
			_dust(canvas, center, progress, 104.0, 5)
		RIFT:
			for path: PackedVector2Array in area["lanes"]:
				_draw_rift(canvas, path, age, progress)
		INTERCEPT:
			var center: Vector2 = area["center"]
			var radius := float(area["impact_radius"])
			var fade := 1.0 - smoothstep(.20, .58, progress)
			Shadows.shadow(canvas, center, radius, fade * .70)
			if fade > .0:
				_draw_palm(canvas, center, radius, fade)
			Art.sparks(canvas, center, Vector2.UP, clock, (1.0 - progress) * .75, radius * .85)
			_dust(canvas, center, progress, radius * 1.44, 9)


static func _slab_rect(area: Dictionary, center: Vector2) -> Rect2:
	var extent := Vector2(float(area["width"]), float(area["depth"]))
	return Rect2(center - extent * .5, extent)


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


static func _draw_palm(canvas: CanvasItem, at: Vector2, radius: float, fade: float) -> void:
	var center := at - Vector2(0, 8.0 + 16.0 * (1.0 - fade))
	var hand := PackedVector2Array()
	for point: Vector2 in [Vector2(-.52, -.65), Vector2(.44, -.62), Vector2(.49, -.09),
			Vector2(.66, .32), Vector2(.50, .41), Vector2(.31, .06), Vector2(.31, .66),
			Vector2(.14, .72), Vector2(.04, .20), Vector2(-.02, .83), Vector2(-.23, .79),
			Vector2(-.26, .21), Vector2(-.37, .68), Vector2(-.53, .58), Vector2(-.44, .03),
			Vector2(-.74, .22), Vector2(-.88, .07), Vector2(-.61, -.24)]:
		hand.append((center + point * radius).round())
	canvas.draw_colored_polygon(hand, Color("#761631", fade * .87))
	canvas.draw_polyline(hand.slice(0, 5), Color(Art.ENERGY, fade * .77), 2.3)
	var lifeline := PackedVector2Array([center + Vector2(-.37, -.47) * radius,
		center + Vector2(-.20, -.23) * radius, center + Vector2(-.06, -.19) * radius,
		center + Vector2(.15, .12) * radius])
	canvas.draw_polyline(lifeline, Color(Art.CORE, fade * .68), 2.5)
