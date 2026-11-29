@tool
extends Node2D

const REEDS := preload("res://assets/exploration/tikhiy_brod/river_reeds.webp")
const ROCKS := preload("res://assets/exploration/tikhiy_brod/moss_rocks.webp")

const ROAD := [
	Vector2(741, 2240), Vector2(744, 2030), Vector2(782, 1770), Vector2(810, 1680),
	Vector2(920, 1659), Vector2(1178, 1650), Vector2(1270, 1560), Vector2(1264, 1410),
	Vector2(1276, 1260), Vector2(1248, 1144), Vector2(1270, 1010), Vector2(1284, 885),
	Vector2(1265, 738), Vector2(1219, 689), Vector2(1112, 659), Vector2(920, 681),
]

const BRANCHES := [
	[Vector2(1269, 1509), Vector2(1430, 1514), Vector2(1578, 1511)],
	[Vector2(1255, 1162), Vector2(1451, 1176), Vector2(1682, 1163),
		Vector2(1760, 1090), Vector2(1736, 952), Vector2(1610, 944)],
]

const BANK := [
	Vector2(650, -40), Vector2(655, 350), Vector2(711, 475), Vector2(686, 603),
	Vector2(693, 751), Vector2(620, 890), Vector2(640, 995), Vector2(577, 1100),
	Vector2(569, 1260), Vector2(507, 1355), Vector2(530, 1513), Vector2(558, 1610),
	Vector2(504, 1715), Vector2(523, 1833), Vector2(466, 1940), Vector2(491, 2050),
	Vector2(458, 2151), Vector2(484, 2350),
]


func _draw() -> void:
	draw_rect(Rect2(-50, -50, 2900, 2390), Color("#41484a"))
	_draw_river()
	_draw_track(PackedVector2Array(ROAD), 86.0, 2)
	_draw_track(PackedVector2Array(BRANCHES[0]), 46.0, 1)
	_draw_track(PackedVector2Array(BRANCHES[1]), 56.0, 2)
	_draw_wayside()


func _draw_track(points: PackedVector2Array, width: float, lanes: int) -> void:
	var colors := [Color("#454746"), Color("#55514e"), Color("#635951")]
	for i: int in range(colors.size()):
		var layer_width := width - i * 11.0
		draw_polyline(points, colors[i], layer_width * 2.0, true)
		for point: Vector2 in points:
			draw_circle(point, layer_width, colors[i], true, -1.0, true)

	var random := RandomNumberGenerator.new()
	random.seed = int(points[0].x + points[0].y)
	for segment: int in range(points.size() - 1):
		var start := points[segment]
		var finish := points[segment + 1]
		var tangent := start.direction_to(finish)
		var normal := tangent.orthogonal()
		var length := start.distance_to(finish)
		if length < 1.0:
			continue
		for rut: float in [-0.70, 0.65]:
			var offset := normal * width * rut
			var cursor := 0.0
			while cursor < length - 8.0:
				var size := minf(length - cursor, random.randf_range(14.0, 56.0))
				var a := start + tangent * cursor + offset
				var b := a + tangent * size + normal * random.randf_range(-3.0, 3.0)
				var bend := a.lerp(b, 0.43) + normal * random.randf_range(-2.0, 2.0)
				var breadth := random.randf_range(2.5, 9.5)
				draw_colored_polygon(PackedVector2Array([
					a, a.lerp(bend, 0.44) - normal * breadth * 0.53, bend - normal * breadth,
					b.lerp(bend, 0.26) - normal * breadth * 0.37, b,
					b.lerp(bend, 0.15) + normal * breadth * 0.30,
					bend + normal * breadth * 0.31, a.lerp(bend, 0.47) + normal * breadth * 0.23
				]), Color("#3d3b3e9e"))
				if size > 21.0 and random.randf() < 0.70:
					var reflection := Color(0.60, 0.65, 0.72, random.randf_range(0.17, 0.35))
					var edge := normal * breadth * 0.21
					draw_line(bend + edge, bend.lerp(b, 0.64) + edge, reflection, 1.1, true)
				cursor += size + random.randf_range(1.0, 17.0)
		_draw_paving(start, tangent, length, width, lanes, random)


func _draw_paving(start: Vector2, tangent: Vector2, length: float, width: float, lanes: int,
		random: RandomNumberGenerator) -> void:
	var normal := tangent.orthogonal()
	var row_count := maxi(1, roundi(length / 27.0))
	var row_length := length / row_count
	for row: int in range(row_count):
		for column: int in range(lanes):
			if random.randf() < 0.19:
				continue
			var lane := (column - (lanes - 1) * 0.5) * width * 0.48
			var base := start + tangent * row_length * (row + 0.5) + normal * lane
			base += normal * random.randf_range(-5.0, 5.0)
			var stone := Vector2(width * random.randf_range(0.35, 0.47), row_length * random.randf_range(0.74, 1.02))
			var orientation := normal.angle() + random.randf_range(-0.13, 0.13)
			_flagstone(base, stone, orientation, random)


func _flagstone(center: Vector2, size: Vector2, angle: float, random: RandomNumberGenerator) -> void:
	var corners := PackedVector2Array()
	for point: Vector2 in [Vector2(-0.50, -0.26), Vector2(-0.33, -0.49), Vector2(0.37, -0.48),
			Vector2(0.49, -0.16), Vector2(0.49, 0.29), Vector2(0.28, 0.49),
			Vector2(-0.39, 0.45), Vector2(-0.49, 0.19)]:
		point += Vector2(random.randf_range(-0.07, 0.07), random.randf_range(-0.06, 0.06))
		corners.append((point * size).rotated(angle) + center)
	var shadow := corners.duplicate()
	for i: int in range(shadow.size()):
		shadow[i] += Vector2(0.8, 1.7)
	draw_colored_polygon(shadow, Color("#3c383cba"))
	var stone := Color("#6b6667").lerp(Color("#898586"), random.randf_range(0.12, 0.83))
	draw_colored_polygon(corners, stone)
	draw_polyline(PackedVector2Array([corners[0], corners[1], corners[2], corners[3]]),
		stone.lightened(0.19), 0.90, true)
	draw_polyline(PackedVector2Array([corners[4], corners[5], corners[6], corners[7]]),
		stone.darkened(0.28), 1.2, true)


func _draw_river() -> void:
	var water := PackedVector2Array([Vector2(-80, -40)])
	water.append_array(PackedVector2Array(BANK))
	water.append(Vector2(-80, 2350))
	draw_colored_polygon(water, Color("#3d515c"))
	draw_polyline(PackedVector2Array(BANK), Color("#2d393d"), 18, true)
	var inner_bank := PackedVector2Array()
	for point: Vector2 in BANK:
		inner_bank.append(point + Vector2(11, 0))
	draw_polyline(inner_bank, Color("#54594e"), 21, true)

	var random := RandomNumberGenerator.new()
	random.seed = 40103
	for i: int in range(200):
		var y := random.randf_range(310.0, 2240.0)
		var edge := _bank_at(y)
		var x := random.randf_range(140.0, edge - 16.0)
		var line_length := random.randf_range(10.0, 74.0)
		var points := PackedVector2Array([Vector2(x, y), Vector2(x + line_length * 0.55, y + 1.0),
			Vector2(minf(edge - 6.0, x + line_length), y - 0.2)])
		var color := Color(0.66, 0.73, 0.79, random.randf_range(0.09, 0.26))
		draw_polyline(points, color, random.randf_range(0.65, 1.4), true)
	for i: int in range(81):
		var y := 360.0 + i * 23.7 + random.randf_range(-9.0, 9.0)
		var point := Vector2(_bank_at(y) + random.randf_range(-12.0, 15.0), y)
		var width := random.randf_range(17.0, 46.0)
		_draw_ground_prop(ROCKS if i % 3 else REEDS, point, width, random)
	_draw_bridge(Vector2(235, 2026), Vector2(543, 1985))


func _draw_bridge(start: Vector2, finish: Vector2) -> void:
	var direction := start.direction_to(finish)
	var normal := direction.orthogonal()
	var span := start.distance_to(finish)
	var rows := maxi(1, ceili(span / 17.0))
	for i: int in range(rows):
		var a := start.lerp(finish, float(i) / rows)
		var b := start.lerp(finish, (i + 0.94) / rows)
		var side := normal * (27.0 + 1.7 * sin(i * 0.93))
		var plank := PackedVector2Array([a - side, b - side, b + side, a + side])
		draw_colored_polygon(plank, Color("#695952").lightened(0.13 + 0.12 * sin(i * 1.91)))
		draw_line(plank[2], plank[3], Color("#3c3840"), 2.0, true)
	for side: float in [-1.0, 1.0]:
		var from := start + normal * 28.0 * side
		var to := finish + normal * 28.0 * side
		var rail := Vector2(0, -25)
		draw_line(from + rail, to + rail, Color("#665750"), 5.0, true)
		draw_line(from + rail - Vector2(0, 2), to + rail - Vector2(0, 2), Color("#988474"), 1.35, true)
		for i: int in range(8):
			var point := from.lerp(to, i / 7.0)
			draw_line(point + Vector2(0, 16), point + Vector2(0, -31), Color("#534945"), 6.0, true)
			draw_line(point + Vector2(-1, 14), point + Vector2(-1, -30), Color("#887567"), 1.6, true)


func _bank_at(y: float) -> float:
	for i: int in range(BANK.size() - 1):
		var a: Vector2 = BANK[i]
		var b: Vector2 = BANK[i + 1]
		if y <= b.y:
			return lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
	return BANK.back().x


func _draw_wayside() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 18731
	var road := PackedVector2Array(ROAD)
	var barrel_lane := PackedVector2Array(BRANCHES[0])
	var court_lane := PackedVector2Array(BRANCHES[1])
	for i: int in range(198):
		var point := Vector2(random.randf_range(495.0, 2130.0), random.randf_range(330.0, 2180.0))
		if point.x < _bank_at(point.y) + 28.0 or _distance_to_track(point, road) < 94.0:
			continue
		if _distance_to_track(point, barrel_lane) < 54.0 or _distance_to_track(point, court_lane) < 67.0:
			continue
		_draw_ground_prop(REEDS if i % 3 else ROCKS, point, random.randf_range(19.0, 46.0), random)

	for i: int in range(980):
		var point := Vector2(random.randf_range(490.0, 2110.0), random.randf_range(340.0, 2220.0))
		if point.x < _bank_at(point.y):
			continue
		var dim := random.randf_range(0.6, 3.5)
		var color := Color(0.62, 0.61, 0.64, 0.31) if i % 3 == 0 else Color(0.17, 0.17, 0.19, 0.28)
		draw_line(point, point + Vector2(dim, -dim * 0.25), color, dim * 0.32, true)


func _draw_ground_prop(texture: Texture2D, point: Vector2, width: float, random: RandomNumberGenerator) -> void:
	var height := texture.get_height() * width / texture.get_width()
	var tint := Color.WHITE.lerp(Color("#929aa9"), random.randf_range(0.08, 0.44))
	draw_texture_rect(texture, Rect2(point - Vector2(width * 0.5, height), Vector2(width, height)), false, tint)


func _distance_to_track(point: Vector2, points: PackedVector2Array) -> float:
	var nearest := INF
	for i: int in range(points.size() - 1):
		var edge := Geometry2D.get_closest_point_to_segment(point, points[i], points[i + 1])
		nearest = minf(nearest, edge.distance_to(point))
	return nearest
