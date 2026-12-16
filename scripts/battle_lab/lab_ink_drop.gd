extends RefCounted

const OUTLINE := [
	Vector2(.98, 0), Vector2(.73, .47), Vector2(.32, .76), Vector2(-.16, .79),
	Vector2(-.66, .53), Vector2(-1.65, .04), Vector2(-.74, -.51),
	Vector2(-.25, -.78), Vector2(.28, -.75), Vector2(.74, -.43),
]
const CORE := Color("#241833")
const REFLECTION := Color("#5d3178")
const EDGE := Color("#b17ed3")
const GLINT := Color("#e8c6f4")


static func draw(canvas: CanvasItem, point: Vector2, direction: Vector2, radius: float,
		flex := 0.0, opacity := 1.0) -> void:
	if opacity <= .01:
		return
	var axis := direction.normalized() if not direction.is_zero_approx() else Vector2.DOWN
	var side := axis.orthogonal()
	var lattice := Vector2.ONE if radius >= 5.0 else Vector2.ONE * .25
	var vertices := PackedVector2Array()
	var sheen := PackedVector2Array()
	for vertex: Vector2 in OUTLINE:
		var slip := maxf(-vertex.x, 0.0) * flex
		var pixel := (point + radius * (vertex.x * axis + (vertex.y + slip) * side)).snapped(lattice)
		vertices.append(pixel)
		sheen.append(point.lerp(pixel, .68).snapped(lattice) - side * radius * .10)
	canvas.draw_colored_polygon(vertices, Color(CORE, opacity))
	canvas.draw_colored_polygon(sheen, Color(REFLECTION, opacity))
	var ridge := PackedVector2Array([vertices[6], vertices[7], vertices[8], vertices[9]])
	canvas.draw_polyline(ridge, Color(EDGE, opacity), minf(1.8, radius * .34))
	var gleam := (point + axis * radius * .31 - side * radius * .36).snapped(lattice)
	var gleam_size := Vector2(minf(3.0, radius * .41), minf(2.0, radius * .32))
	canvas.draw_rect(Rect2(gleam, gleam_size), Color(GLINT, opacity))
