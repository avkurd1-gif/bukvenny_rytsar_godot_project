@tool
extends Node2D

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


func _draw() -> void:
	draw_rect(Rect2(-50, -50, 2900, 2390), Color("#303b3a"))
	_draw_track(PackedVector2Array(ROAD), 84.0)
	_draw_track(PackedVector2Array(BRANCHES[0]), 36.0)
	_draw_track(PackedVector2Array(BRANCHES[1]), 48.0)
	var random := RandomNumberGenerator.new()
	random.seed = 18731
	for i: int in range(1750):
		var point := Vector2(random.randf_range(420.0, 2090.0), random.randf_range(340.0, 2220.0))
		var dim := random.randf_range(0.8, 4.5)
		var color := Color("#809090") if i % 3 == 0 else Color("#222a2a")
		color.a = random.randf_range(0.14, 0.33)
		draw_line(point, point + Vector2(dim, -dim * 0.25), color, dim * 0.31, true)
	for i: int in range(140):
		var point := Vector2(random.randf_range(560.0, 1890.0), random.randf_range(430.0, 2180.0))
		if _distance_to_track(point, PackedVector2Array(ROAD)) > 101.0:
			_draw_reeds(point, random)


func _draw_track(points: PackedVector2Array, width: float) -> void:
	var colors := [Color("#383b37"), Color("#44433b"), Color("#4b473f")]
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
		for rut: float in [-0.44, 0.40]:
			var offset := normal * width * rut
			var cursor := 0.0
			while cursor < length - 6.0:
				var size := minf(length - cursor, random.randf_range(11.0, 66.0))
				var a := start + tangent * cursor + offset
				var b := a + tangent * size + normal * random.randf_range(-3.0, 3.0)
				var center := a.lerp(b, 0.46) + normal * random.randf_range(-2.0, 2.0)
				var breadth := random.randf_range(2.0, 8.0)
				var damp := PackedVector2Array([
					a, a.lerp(center, 0.45) - normal * breadth * 0.45, center - normal * breadth,
					b.lerp(center, 0.26) - normal * breadth * 0.43, b,
					b.lerp(center, 0.15) + normal * breadth * 0.33,
					center + normal * breadth * 0.39, a.lerp(center, 0.47) + normal * breadth * 0.21
				])
				draw_colored_polygon(damp, Color("#303532ae"))
				if size > 19.0 and random.randf() < 0.68:
					var sheen := Color(0.48, 0.55, 0.54, random.randf_range(0.15, 0.4))
					var edge := normal * breadth * 0.25
					draw_line(center + edge, center.lerp(b, 0.54) + edge, sheen, 0.8, true)
				cursor += size + random.randf_range(1.0, 27.0)
		for i: int in range(int(length / 5.0)):
			var point := start.lerp(finish, random.randf()) + normal * random.randf_range(-width, width)
			var size := random.randf_range(1.0, 4.3)
			draw_line(point, point + Vector2(size, 0.3), Color("#77706988"), 1.2, true)


func _distance_to_track(point: Vector2, points: PackedVector2Array) -> float:
	var nearest := INF
	for i: int in range(points.size() - 1):
		var edge := Geometry2D.get_closest_point_to_segment(point, points[i], points[i + 1])
		nearest = minf(nearest, edge.distance_to(point))
	return nearest


func _draw_reeds(point: Vector2, random: RandomNumberGenerator) -> void:
	for i: int in range(random.randi_range(2, 6)):
		var start := point + Vector2(random.randf_range(-6.0, 6.0), random.randf_range(-4.0, 4.0))
		var tip := start + Vector2(random.randf_range(-6.0, 6.0), random.randf_range(-12.0, -4.0))
		draw_line(start, tip, Color("#586056"), 0.8, true)
