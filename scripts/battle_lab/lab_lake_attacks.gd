extends RefCounted

const Hazards := preload("res://scripts/battle_lab/lab_hazards.gd")
const Tentacle := preload("res://scripts/battle_lab/lab_ink_tentacle.gd")
const Water := preload("res://scripts/battle_lab/lab_water_fx.gd")
const INK := Color("#150c24")
const STAIN := Color("#20122d")
const SHEEN := Color("#a571be")
const BANK_DIRECTIONS := {"left": Vector2.RIGHT, "right": Vector2.LEFT, "top": Vector2.DOWN, "bottom": Vector2.UP}


static func warning(canvas: CanvasItem, cue: Dictionary, bounds: Rect2, at: float,
		seconds: float, preview: bool) -> void:
	var phase := clampf(1.0 - (float(cue["at"]) - at) / maxf(.01, seconds), 0.0, 1.0)
	var opacity := lerpf(.53, .93, phase)
	if cue.has("area_radius"):
		var center: Vector2 = cue["center"]
		var radius := float(cue["area_radius"])
		Water.bubbles(canvas, center, radius * (.94 if preview else .76), at, opacity)
		if cue["kind"] == "slam":
			_aimed_slam(canvas, center, radius, phase, true)
		return
	for rect: Rect2 in Hazards.rectangles(cue, bounds, at, true):
		if cue["kind"] == "slam":
			var forward := _slam_direction(cue)
			var span := forward.abs().dot(rect.size)
			var root := rect.get_center() - forward * (span * .5 - 4.0)
			_boil(canvas, root, forward, span - 8.0, at, opacity, 6 if preview else (2 if span > 300.0 else 1))
			_long_slam(canvas, rect, forward, phase, true)
		else:
			var direction := _direction(cue)
			var across := direction.orthogonal()
			var length := across.abs().dot(rect.size)
			var edge := rect.get_center() - direction * maxf(0.0, direction.abs().dot(rect.size) * .5 - 3.0)
			_boil(canvas, edge - across * length * .5, across, length, at, opacity,
				maxi(3, mini(8, ceili(length / 36.0))) if preview else 3)


static func hazard(canvas: CanvasItem, area: Dictionary, bounds: Rect2, at: float, clock: float) -> void:
	var age := clampf(inverse_lerp(float(area["start"]), float(area["end"]), at), 0.0, 1.0)
	if area.has("area_radius"):
		var center: Vector2 = area["center"]
		var radius := float(area["area_radius"])
		blot(canvas, center, radius, clock, 1.0 - smoothstep(.71, 1.0, age))
		if area["kind"] == "slam":
			_aimed_slam(canvas, center, radius, age, false)
		return
	for rect: Rect2 in Hazards.rectangles(area, bounds, at, false):
		if area["kind"] == "slam":
			_long_slam(canvas, rect, _slam_direction(area), age, false)
		else:
			ink_front(canvas, rect, _direction(area), clock, 1.0 - .42 * smoothstep(.81, 1.0, age))


static func ink_front(canvas: CanvasItem, region: Rect2, forward: Vector2, clock: float, opacity := 1.0) -> void:
	var across := forward.orthogonal()
	var depth := forward.abs().dot(region.size)
	var span := across.abs().dot(region.size)
	if depth < .55 or span < 1.0:
		return
	var front := region.get_center() + forward * depth * .5
	var start := front - across * span * .5
	_stain_front(canvas, start, forward, span, depth, clock, opacity)
	_eddy_glints(canvas, start, forward, span, minf(depth, 34.0), clock, opacity)
	_reaching_arms(canvas, front, forward, depth, span, clock, opacity)


static func _stain_front(canvas: CanvasItem, start: Vector2, forward: Vector2, span: float,
		depth: float, clock: float, opacity: float) -> void:
	var across := forward.orthogonal()
	var steps := maxi(2, ceili(span / 9.0))
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for index: int in range(steps + 1):
		var along := span * index / steps
		var edge_fade := smoothstep(0.0, minf(13.0, span * .18), minf(along, span - along))
		var ripple := .5 + .5 * sin(clock * 3.8 + along * .23)
		var base := start + across * along
		var depths := Vector4(0.0, minf(4.0 + ripple * 2.8, depth * .29), depth * (.63 + .12 * ripple), depth)
		var shading := PackedColorArray([Color(STAIN, 0.0), Color(STAIN, .73), Color(INK, .58), Color(INK, .0)])
		for band: int in range(4):
			vertices.append(base - forward * depths[band])
			var color := shading[band]
			color.a *= opacity * edge_fade * (.89 + ripple * .11)
			colors.append(color)
		if index == steps:
			break
		for band: int in range(3):
			var cell := index * 4 + band
			indices.append_array(PackedInt32Array([cell, cell + 1, cell + 4, cell + 4, cell + 1, cell + 5]))
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, vertices, colors)


static func blot(canvas: CanvasItem, center: Vector2, radius: float, clock: float, opacity: float) -> void:
	var edge := PackedVector2Array()
	for index: int in range(26):
		var angle := TAU * index / 26.0
		var wobble := .89 + .08 * sin(angle * 5.0 + clock * 3.1) + .05 * sin(angle * 8.0 - clock * 4.2)
		edge.append(center + Vector2.from_angle(angle) * radius * wobble)
	canvas.draw_colored_polygon(edge, Color(INK, opacity * .82))
	_eddy_glints(canvas, center + Vector2(radius * .65, radius * .62), Vector2.DOWN,
		radius * 1.30, radius * 1.1, clock, opacity * .74)


static func _reaching_arms(canvas: CanvasItem, front: Vector2, forward: Vector2, depth: float,
		span: float, clock: float, opacity: float) -> void:
	var cross := forward.orthogonal()
	var count := clampi(roundi(span / 18.0), 2, 18)
	var spacing := span / count
	for index: int in range(count):
		var seed := index * 2.37 + front.dot(cross) * .014 + forward.x * 2.5
		var across := (index + .5 - count * .5) * spacing + sin(seed) * spacing * .19
		var front_at := front + cross * across
		var reach := minf(depth * .95, lerpf(18.0, 56.0, .5 + .5 * sin(seed + .6)))
		var roll := sin(clock * (4.8 + index % 4 * .42) + seed)
		var root := front_at - forward * reach + cross * sin(seed + clock * 2.0) * spacing * .31
		var tip := front_at - forward * minf(depth * .24, 1.8 + (1.0 - roll) * 3.5) + cross * roll * spacing * .26
		var width := minf(reach * .79, spacing * (.61 + .16 * sin(seed * 1.9)))
		if depth >= 18.0 and index % 2 == 0:
			var back := root - forward * minf(depth - reach, 13.0) - cross * spacing * .25
			Tentacle.draw(canvas, back, root.lerp(tip, .66) + cross * spacing * .34, width * .68,
				-spacing * (.39 + .32 * roll), minf(reach * .34, 8.0), opacity * .65)
		Tentacle.draw(canvas, root, tip, width, spacing * (.52 * sin(seed) + roll * .32),
			minf(reach * .41, 7.8 + roll * 4.5), opacity * (.90 + .10 * sin(seed)))


static func _eddy_glints(canvas: CanvasItem, origin: Vector2, forward: Vector2, span: float,
		depth: float, clock: float, opacity: float) -> void:
	var across := forward.orthogonal()
	var count := maxi(2, ceili(span / 7.7))
	for index: int in range(count):
		var fraction := (index + .5) / count
		var drift := fposmod(clock * .78 + index * .381, 1.0)
		var point := origin + across * span * fraction - forward * depth * (.25 + drift * .62)
		var length := 1.5 + float(index * 17 % 11) * .52
		var alpha := sin(drift * PI) * opacity
		canvas.draw_line(point, point + Vector2(length, -.4 * length), Color(SHEEN, alpha * .45), .7)
		if index % 3 == 0:
			canvas.draw_rect(Rect2((point - Vector2(1.8, 1)).round(), Vector2(.9, .9)), Color(SHEEN, alpha * .61))


static func _long_slam(canvas: CanvasItem, rect: Rect2, forward: Vector2, phase: float, windup: bool) -> void:
	var length := forward.abs().dot(rect.size)
	var breadth := forward.orthogonal().abs().dot(rect.size)
	var step_count := 3 if length > 280.0 else 2
	var segment := length / step_count
	var side := forward.orthogonal()
	var origin := rect.get_center() - forward * (length * .5 - 2.0)
	var opacity := smoothstep(.31, .76, phase) * .78 if windup else 1.0 - smoothstep(.78, 1.0, phase)
	for index: int in range(step_count):
		if windup and index > 0:
			break
		var stagger := float(index) * .06
		var retreat := smoothstep(.42 + stagger, 1.0, phase)
		var reach := smoothstep(.27, 1.0, phase) * .37 if windup else 1.0 - .73 * retreat
		var length_here := minf(length - index * segment - 3.0, segment * (1.31 if index == 0 else 1.10))
		var root := origin + forward * index * segment + side * breadth * (.15 if index % 2 == 0 else -.12)
		var curl := breadth * (.69 if windup else .48 + retreat * .38) * (1.0 if index % 2 == 0 else -1.0)
		var lift := breadth * (.25 + phase * .65 if windup else .12 + .25 * retreat)
		if not windup:
			var impact := root + forward * length_here * .79
			Water.splash(canvas, impact, forward, minf(breadth, 24.0), clampf(phase - stagger, 0.0, 1.0))
			Water.bubbles(canvas, root + forward * length_here * .33, breadth * .48, phase + index * .29, opacity * .67)
		Tentacle.draw(canvas, root, root + forward * reach * length_here - side * breadth * .16,
			breadth * (.68 if index == 0 else .53), curl, lift, opacity)


static func _aimed_slam(canvas: CanvasItem, center: Vector2, radius: float, phase: float, windup: bool) -> void:
	var axis := Vector2(.78, -.62).normalized()
	var reach := smoothstep(.38, 1.0, phase) * .52 if windup else 1.0 - smoothstep(.44, 1.0, phase) * .73
	var opacity := smoothstep(.29, .75, phase) * .80 if windup else 1.0 - smoothstep(.74, 1.0, phase)
	var lift := radius * (.94 if windup else .24 + phase * .39)
	var anchor := center - axis * radius * .87
	if not windup:
		Water.splash(canvas, center, axis, radius * .86, phase)
		Tentacle.draw(canvas, center + axis * radius * .70, center - axis * radius * .45 * reach,
			radius * .62, -radius * .52, lift * .67, opacity * .81)
	Tentacle.draw(canvas, anchor, anchor + axis * radius * reach * 1.61, radius * .87, radius * .74, lift, opacity)


static func _boil(canvas: CanvasItem, root: Vector2, direction: Vector2, reach: float,
		at: float, opacity: float, count: int) -> void:
	var spread := reach if count > 2 else reach * .53
	for index: int in range(count):
		var along := spread * ((index + .5) / count)
		var point := root + direction * along
		Water.bubbles(canvas, point, 10.0 + (index % 3) * 3.0, at + index * .19, opacity * (.93 - index * .031))


static func _direction(area: Dictionary) -> Vector2:
	if area["kind"] == "surge":
		return Vector2.UP if area.get("reverse", false) else Vector2.DOWN
	return BANK_DIRECTIONS.get(area.get("grow_from", "top"), Vector2.DOWN)


static func _slam_direction(area: Dictionary) -> Vector2:
	var forward := Vector2.DOWN if area["axis"] == "v" else Vector2.RIGHT
	return -forward if area.get("reverse", false) else forward
