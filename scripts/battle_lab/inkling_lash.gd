extends RefCounted

const EDGE := Color("#a970cd")
const BODY := Color("#251835")
const CREST := Color("#553269")


static func draw(canvas: CanvasItem, root: Vector2, axis: Vector2, windup: float, release: float) -> Vector2:
	var side := -1.0 if axis.x > .10 else 1.0
	var curled := Vector2(40.0 * side, -47.0) * windup
	var tip := root + curled
	var first := root + Vector2(25.0 * side, -9.0)
	var second := tip + Vector2(14.0 * side, 22.0)
	if release > 0.0:
		var uncoil := smoothstep(0.0, .17, 1.0 - release)
		var reach := lerpf(15.0, 94.0, smoothstep(.10, .65, release))
		var extended := root + axis * reach
		tip = tip.lerp(extended, uncoil)
		first = first.lerp(root - axis * 9.0 + Vector2(14.0 * side, -5.0), uncoil)
		second = second.lerp(extended - axis * 24.0 + Vector2(-24.0 * side, -26.0), uncoil)
	draw_ribbon(canvas, root, first, second, tip, clampf(windup * 1.5 + release, 0.0, 1.0))
	return tip


static func draw_ribbon(canvas: CanvasItem, root: Vector2, first: Vector2, second: Vector2,
		tip: Vector2, opacity: float, thickness := 17.0) -> void:
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	var inner := PackedVector2Array()
	for step: int in range(13):
		var fraction := step / 12.0
		var point := root.bezier_interpolate(first, second, tip, fraction)
		var tangent := root.bezier_derivative(first, second, tip, fraction).normalized()
		var radius := lerpf(thickness, 1.3, pow(fraction, .82))
		if step > 8:
			radius += sin((step - 8) * PI / 5.0) * 2.0
		var normal := tangent.orthogonal()
		upper.append(point + normal * radius)
		lower.append(point - normal * radius)
		inner.append(point + normal * radius * .53)
	for index: int in range(upper.size() - 1):
		var patch := PackedVector2Array([upper[index], upper[index + 1], lower[index + 1], lower[index]])
		canvas.draw_primitive(patch, PackedColorArray([Color(BODY, opacity)]), PackedVector2Array())
	canvas.draw_polyline(inner, Color(CREST, opacity * .92), 4.0, true)
	canvas.draw_polyline(upper, Color(EDGE, opacity * .47), 2.0, true)
	canvas.draw_polyline(upper.slice(5, 11), Color(EDGE, opacity * .75), 2.0, true)
