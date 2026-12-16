extends RefCounted

const CURRENTS := preload("res://assets/battle_lab/fighters/slovozhor/energy-currents.png")
const STRIKE := preload("res://assets/battle_lab/fighters/slovozhor/palm-energy.png")
const THREAD_UV := Rect2(200.0 / 384.0, 266.0 / 384.0, 176.0 / 384.0, 44.0 / 384.0)
const PLASMA := Color("#d83241")
const CINDER := Color("#ffab88")

# Both atlases use 192-pixel cells in reading order.
enum Current { LEFT, RIGHT, WAKE }
enum Palm { CHARGE, HAND, FLASH, AFTERMATH }


static func aura(canvas: CanvasItem, feet: Vector2, scale: Vector2, clock: float,
		energy: float, opacity: float) -> void:
	if opacity <= .01:
		return
	var breath := sin(clock * 2.85)
	var drift := sin(clock * 1.8)
	var extent := Vector2(168.0 + energy * 16.0, 160.0 + energy * 13.0) * scale
	var center := feet - Vector2(0, 69.0) * scale
	var roll := .10 + drift * .15
	_flow_stamp(canvas, Current.RIGHT, center + Vector2(10.0, 5.0 * breath), extent * (1.05 - .044 * breath),
		-roll, Color(1.0, .63, .67, opacity * (.29 + energy * .29)), -clock * 2.73)
	_flow_stamp(canvas, Current.LEFT, center + Vector2(drift * 7.0 - 4.0, -6.0 * breath), extent * (1.0 + .042 * breath),
		roll * .59, Color(1.0, .86, .81, opacity * (.67 + .15 * breath + energy * .18)), clock * 3.31)


static func aura_foreground(canvas: CanvasItem, feet: Vector2, scale: Vector2, clock: float,
		energy: float, opacity: float) -> void:
	if opacity <= .02:
		return
	var beat := .5 + .5 * sin(clock * 5.1)
	var drift := sin(clock * 2.3)
	var base := feet - Vector2(0, 16.0) * scale
	_stamp(canvas, CURRENTS, Current.WAKE, base + Vector2(drift * 13.0, 3.0), Vector2(177.0, 102.0) * scale,
		-.13 * drift, Color(1.0, .78, .68, opacity * (.40 + .18 * beat + energy * .21)))
	_stamp(canvas, CURRENTS, Current.WAKE, base + Vector2(-drift * 9.0, -8.0), Vector2(-138.0, 82.0) * scale,
		.11 * drift, Color(1.0, .58, .54, opacity * (.20 + energy * .19)))
	for index: int in range(13):
		var lift := fposmod(clock * (.29 + (index % 4) * .049) + index * .171, 1.0)
		var phase := index * 2.399 + lift * TAU
		var sway := cos(phase) * (37.0 + (index % 5) * 5.0)
		var point := (feet + Vector2(sway, -12.0 - lift * 122.0 + sin(phase) * 13.0) * scale).round()
		var strength := opacity * sin(lift * PI) * (.44 + energy * .49)
		_mote(canvas, point, Vector2(drift * 3.0, -3.0 - index % 4), strength, index)


static func letter_thread(canvas: CanvasItem, start: Vector2, hand: Vector2, clock: float, opacity: float) -> void:
	if opacity <= .01:
		return
	var path := PackedVector2Array()
	var normal := start.direction_to(hand).orthogonal()
	for index: int in range(15):
		var t := index / 14.0
		var wave := (sin(t * 9.2 - clock * 7.1) * 6.0 + sin(t * 17.0 - clock * 12.0) * 2.4) * sin(t * PI)
		path.append(start.lerp(hand, t) + normal * wave)
	canvas.draw_polyline(path, Color("#760e28", opacity * .54), 15.0, true)
	_thread_texture(canvas, path, clock, opacity)
	for index: int in range(3):
		var travel := fposmod(clock * 2.36 + index / 3.0, 1.0) * (path.size() - 1)
		var segment := floori(travel)
		var point := path[segment].lerp(path[segment + 1], travel - segment)
		var size := 12.0 + (2 - index) * 3.0
		_stamp(canvas, STRIKE, Palm.CHARGE, point, Vector2(size, size), clock * 3.0, Color(1.0, .97, .87, opacity * .84))


static func _thread_texture(canvas: CanvasItem, path: PackedVector2Array, clock: float, opacity: float) -> void:
	var left_edge := PackedVector2Array()
	var right_edge := PackedVector2Array()
	var coordinates := PackedFloat32Array()
	var last := path.size() - 1
	for index: int in path.size():
		var t := float(index) / last
		var axis := path[maxi(index - 1, 0)].direction_to(path[mini(index + 1, last)])
		var bulk := .65 + .35 * sin(t * PI)
		var surge := 5.67 + sin(t * 11.0 - clock * 11.0) * 1.34
		var edge := axis.orthogonal() * bulk * surge
		left_edge.append(path[index] - edge)
		right_edge.append(path[index] + edge)
		var flow := t + sin(t * TAU) * .09 * sin(clock * 7.0 + t)
		coordinates.append(lerpf(THREAD_UV.position.x, THREAD_UV.end.x, flow))
	var colors := PackedColorArray([Color(1.0, .94, .86, opacity)])
	for index: int in last:
		var a := coordinates[index]
		var b := coordinates[index + 1]
		var vertices := PackedVector2Array([left_edge[index], left_edge[index + 1], right_edge[index + 1], right_edge[index]])
		var uv := PackedVector2Array([Vector2(a, THREAD_UV.position.y), Vector2(b, THREAD_UV.position.y),
			Vector2(b, THREAD_UV.end.y), Vector2(a, THREAD_UV.end.y)])
		canvas.draw_polygon(vertices, colors, uv, CURRENTS)


static func charge(canvas: CanvasItem, hand: Vector2, charge: float, clock: float) -> void:
	if charge < .02:
		return
	var extent := lerpf(23.0, 63.0, charge) + sin(clock * 18.0) * 2.4
	_stamp(canvas, STRIKE, Palm.CHARGE, hand, Vector2.ONE * extent, clock * 2.4,
		Color(1.0, .86, .73, charge * .98))
	for index: int in range(8):
		var phase := fposmod(clock * 2.72 + index / 8.0, 1.0)
		var direction := Vector2.from_angle(index * 2.399 - clock * 1.75)
		var point := hand + direction * lerpf(33.0, 4.0, phase)
		_mote(canvas, point, direction * 5.0, charge * sin(phase * PI), index)


static func palm_flight(canvas: CanvasItem, hand: Vector2, center: Vector2, wake: Vector2,
		radius: float, angle: float, flight: float, clock: float) -> void:
	var extent := Vector2(2.07, 2.25) * radius * lerpf(.45, 1.0, smoothstep(0.0, .70, flight))
	var ignition := 1.0 - smoothstep(.0, .29, flight)
	_stamp(canvas, STRIKE, Palm.CHARGE, hand, Vector2(63, 52), clock * 2.2, Color(1.0, .94, .82, ignition * .86))
	var direction := wake.direction_to(center)
	if not direction.is_zero_approx():
		var up := direction.orthogonal()
		var smear := lerpf(10.0, 37.0, flight)
		var fade := smoothstep(.0, .31, flight)
		_stamp(canvas, STRIKE, Palm.HAND, wake, extent * Vector2(.76, 1.22), angle,
			Color(.72, .50, .48, .24 * fade))
		_stamp(canvas, STRIKE, Palm.HAND, wake.lerp(center, .55), extent * Vector2(.87, 1.12), angle,
			Color(1.0, .63, .53, .43 * fade))
		for index: int in range(11):
			var trail := fposmod(clock * 4.3 + index * .171, 1.0)
			var lateral := sin(index * 2.37 + flight * 7.2) * (7.5 + trail * 7.0)
			var point := center - direction * trail * smear * 1.75 + up * lateral
			_mote(canvas, point, -direction * (3.0 + trail * 9.0), fade * sin(trail * PI), index)
	_stamp(canvas, STRIKE, Palm.HAND, center, extent, angle + sin(clock * 26.0) * .038, Color(1.0, .97, .9, .98))


static func palm_impact(canvas: CanvasItem, at: Vector2, radius: float, age: float, angle: float) -> void:
	var flash := 1.0 - smoothstep(.035, .26, age)
	var swell := smoothstep(.0, .43, age)
	var fallout := smoothstep(.025, .15, age) * (1.0 - smoothstep(.24, .64, age))
	var wake_extent := Vector2(3.35, 3.05) * radius * lerpf(.72, 1.27, swell)
	_stamp(canvas, STRIKE, Palm.AFTERMATH, at, wake_extent, angle * .09,
		Color(1.0, .81, .70, fallout * .91))
	var burst_extent := Vector2(3.52, 3.32) * radius * lerpf(.77, 1.22, smoothstep(0.0, .22, age))
	_stamp(canvas, STRIKE, Palm.FLASH, at, burst_extent, angle * .16,
		Color(1.0, .93, .78, flash * .98))
	if flash > .01:
		_stamp(canvas, STRIKE, Palm.CHARGE, at - Vector2(0, 3.0), Vector2(65, 48) * flash,
			-angle, Color(1.0, .92, .8, flash * .73))
	for index: int in range(16):
		var t := clampf(age * (1.39 + index % 4 * .20), 0.0, 1.0)
		var ray := Vector2.from_angle(index * 2.399 + angle)
		var ground := ray * Vector2(1.0, .49) * radius * (1.04 + index % 4 * .26) * ease(t, .59)
		var loft := sin(t * PI) * (12.0 + index % 6 * 5.0)
		var point := at + ground - Vector2(0, loft)
		_mote(canvas, point, -ray * (9.0 - t * 7.0) + Vector2(0, -2.0), (1.0 - t) * (1.0 - t), index)


static func _mote(canvas: CanvasItem, at: Vector2, tail: Vector2, opacity: float, index: int) -> void:
	if opacity < .01:
		return
	var point := at.round()
	var tint := CINDER if index % 3 == 0 else PLASMA
	canvas.draw_line((at + tail).round(), point, Color(PLASMA, opacity * .48), 2.0)
	canvas.draw_rect(Rect2(point, Vector2(2.0 + index % 3, 1.5 + index % 2)), Color(tint, opacity))


static func _flow_stamp(canvas: CanvasItem, cell: int, center: Vector2, extent: Vector2,
		angle: float, tint: Color, phase: float) -> void:
	const ROWS := 8
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var light := PackedColorArray()
	for row: int in range(ROWS + 1):
		var t := float(row) / ROWS
		var drift := sin(t * 8.6 - phase) * sin(t * PI) * .064
		var y := (t - .5) * extent.y
		left.append(center + Vector2((-.5 + drift) * extent.x, y).rotated(angle))
		right.append(center + Vector2((.5 + drift) * extent.x, y).rotated(angle))
		var flash := pow(.5 + .5 * sin(t * 9.3 - phase), 2.0)
		light.append(Color(tint * Color(1.0, .85 + flash * .15, .81 + flash * .19), tint.a * (.75 + flash * .25)))
	for row: int in ROWS:
		var top := float(row) / (ROWS * 2.0)
		var bottom := (row + 1.0) / (ROWS * 2.0)
		var u := cell * .5
		var vertices := PackedVector2Array([left[row], right[row], right[row + 1], left[row + 1]])
		var uv := PackedVector2Array([Vector2(u, top), Vector2(u + .5, top),
			Vector2(u + .5, bottom), Vector2(u, bottom)])
		canvas.draw_polygon(vertices, PackedColorArray([light[row], light[row], light[row + 1], light[row + 1]]), uv, CURRENTS)


static func _stamp(canvas: CanvasItem, atlas: Texture2D, cell: int, center: Vector2,
		extent: Vector2, angle: float, tint: Color) -> void:
	if tint.a < .01:
		return
	var uv_start := Vector2(cell % 2, floori(cell / 2.0)) * .5
	var uv := PackedVector2Array([uv_start, uv_start + Vector2(.5, 0), uv_start + Vector2(.5, .5), uv_start + Vector2(0, .5)])
	var vertices := PackedVector2Array()
	for corner: Vector2 in [Vector2(-.5, -.5), Vector2(.5, -.5), Vector2(.5, .5), Vector2(-.5, .5)]:
		vertices.append(center + (corner * extent).rotated(angle))
	canvas.draw_polygon(vertices, PackedColorArray([tint]), uv, atlas)
