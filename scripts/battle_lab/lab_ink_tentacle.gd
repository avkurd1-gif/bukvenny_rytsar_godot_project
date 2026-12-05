extends RefCounted

const OUTLINE := Color("#13091c")
const BODY := Color("#251031")
const LIT_INK := Color("#552064")
const REFLECTION := Color("#a254b9")
const GLINT := Color("#e9b5fc")
const JOINTS := 14
static var _triangles := _strip_indices()


static func draw(canvas: CanvasItem, root: Vector2, tip: Vector2, width: float,
		curl: float, lift: float, opacity: float, tip_lift := 0.0, gloss := 0.0) -> void:
	var reach := tip - root
	if reach.length_squared() < 4.0 or width < .5 or opacity <= .01:
		return
	var bend := reach.normalized().orthogonal() * curl
	var tilt := -1.0 if reach.orthogonal().dot(Vector2(-.35, 1)) < 0.0 else 1.0
	var first := root + reach * .22 - bend * .63
	var second := root + reach * 1.22 + bend * 1.62
	var shadow := PackedVector2Array()
	var centers := PackedVector2Array()
	for joint: int in range(JOINTS + 1):
		var t := float(joint) / JOINTS
		var ground := root.bezier_interpolate(first, second, tip, t)
		var height := lift * sin(t * PI) + tip_lift * t * t
		shadow.append(ground + Vector2(1.4 + height * .32, 1.5 + height * .18))
		centers.append(ground - Vector2(0, height))
	_ribbon(canvas, shadow, width * .91, Vector2(-.52, .52) * tilt, Color(OUTLINE, opacity * .67))
	_ribbon(canvas, centers, width, Vector2(-.53, .53) * tilt, Color(OUTLINE, opacity))
	_ribbon(canvas, centers, width, Vector2(-.43, .43) * tilt, Color(BODY, opacity))
	_ribbon(canvas, centers, width, Vector2(-.37, .07) * tilt, Color(LIT_INK.lerp(Color("#942aaa"), gloss), opacity))
	_shine(canvas, centers, width, tilt, opacity, REFLECTION.lerp(Color("#ee70f5"), gloss))


static func _ribbon(canvas: CanvasItem, spine: PackedVector2Array, width: float,
		edges: Vector2, tint: Color) -> void:
	var vertices := PackedVector2Array()
	for joint: int in range(spine.size()):
		var normal := _normal(spine, joint) * _thickness(width, joint)
		vertices.append(spine[joint] + normal * edges.x)
		vertices.append(spine[joint] + normal * edges.y)
	# A tight curl can fold over itself. Draw its segments as a strip instead of triangulating its outline.
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), _triangles, vertices, PackedColorArray([tint]))


static func _strip_indices() -> PackedInt32Array:
	var indices := PackedInt32Array()
	for joint: int in range(JOINTS):
		var index := joint * 2
		indices.append_array(PackedInt32Array([index, index + 1, index + 2, index + 2, index + 1, index + 3]))
	return indices


static func _shine(canvas: CanvasItem, spine: PackedVector2Array, width: float, tilt: float,
		opacity: float, reflection: Color) -> void:
	var points := PackedVector2Array()
	for joint: int in range(2, 13):
		var offset := _normal(spine, joint) * _thickness(width, joint) * .22 * tilt
		points.append((spine[joint] - offset).snapped(Vector2.ONE * .5))
	canvas.draw_polyline(points.slice(0, 5), Color(reflection, opacity * .88), maxf(.72, width * .075))
	canvas.draw_polyline(points.slice(6, 10), Color(reflection, opacity * .67), maxf(.68, width * .05))
	if width >= 8.0:
		canvas.draw_polyline(points.slice(1, 3), Color(GLINT, opacity * .72), 1.1)
		canvas.draw_rect(Rect2(points[8], Vector2(1.2, .8)), Color(GLINT, opacity * .53))
		for joint: int in [4, 6, 9]:
			var offset := _normal(spine, joint) * _thickness(width, joint) * .10 * tilt
			canvas.draw_rect(Rect2((spine[joint] + offset).snapped(Vector2.ONE * .5), Vector2(1.0, .8)),
				Color(reflection, opacity * .47))


static func _normal(spine: PackedVector2Array, joint: int) -> Vector2:
	var tangent := spine[mini(JOINTS, joint + 1)] - spine[maxi(0, joint - 1)]
	return tangent.normalized().orthogonal()


static func _thickness(width: float, joint: int) -> float:
	var t := float(joint) / JOINTS
	return width * lerpf(.30, 1.0, smoothstep(0.0, .18, t)) * pow(1.0 - t, .89) + .32
