extends RefCounted

const Patterns := preload("res://scripts/battle_lab/lab_patterns.gd")
const Water := preload("res://scripts/battle_lab/lab_water_fx.gd")
const AttackShadows := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
const WARNING := Color("#e696e5")
const INK := Color("#633379")

var areas: Array[Dictionary] = []


static func accepts(kind: String) -> bool:
	return kind in ["slam", "flood", "area", "surge"]


static func lock(cue: Dictionary, bounds: Rect2, target: Vector2) -> void:
	if cue.get("target", false):
		cue["center"] = target
	elif cue.has("origin"):
		cue["center"] = Patterns.point(cue["origin"], bounds)


func add(cue: Dictionary, bounds: Rect2, at: float) -> Vector2:
	cue["start"] = at
	cue["end"] = at + float(cue.get("duration", 0.38))
	areas.append(cue)
	return cue["center"] if cue.has("center") else box(cue["box"], bounds).get_center() if cue.has("box") else bounds.get_center()


func expired(at: float) -> void:
	for index: int in range(areas.size() - 1, -1, -1):
		if at >= float(areas[index]["end"]):
			areas.remove_at(index)


static func box(rect: Array, bounds: Rect2) -> Rect2:
	return Rect2(Patterns.point(rect, bounds), Vector2(float(rect[2]), float(rect[3])) * bounds.size)


static func rectangles(area: Dictionary, bounds: Rect2, at: float, warning: bool) -> Array[Rect2]:
	if area["kind"] != "surge":
		if not area.has("box"):
			return []
		var rect := box(area["box"], bounds)
		var expansion := float(area.get("expansion", 0.0))
		if warning or expansion <= 0.0:
			return [rect]
		var fraction := clampf((at - float(area["start"])) / expansion, 0.0, 1.0)
		return [_growing_edge(rect, area["grow_from"], fraction)] if fraction > 0.0 else []
	var depth := float(area["depth"])
	var gap: Array = area["gap"]
	var progress := 0.0 if warning else inverse_lerp(float(area["start"]), float(area["end"]), at)
	var y := (1.0 - depth) * (1.0 - progress if area.get("reverse", false) else progress)
	return [
		box([0.0, y, gap[0], depth], bounds),
		box([gap[1], y, 1.0 - float(gap[1]), depth], bounds),
	]


static func _growing_edge(rect: Rect2, side: String, fraction: float) -> Rect2:
	if side == "left" or side == "right":
		var width := rect.size.x * fraction
		var x := rect.position.x if side == "left" else rect.end.x - width
		return Rect2(x, rect.position.y, width, rect.size.y)
	var height := rect.size.y * fraction
	var y := rect.position.y if side == "top" else rect.end.y - height
	return Rect2(rect.position.x, y, rect.size.x, height)


static func contains(area: Dictionary, bounds: Rect2, at: float, point: Vector2, radius: float) -> bool:
	if area.has("area_radius"):
		return point.distance_squared_to(area["center"]) <= pow(float(area["area_radius"]) + radius, 2)
	for rect: Rect2 in rectangles(area, bounds, at, false):
		if point.clamp(rect.position, rect.end).distance_squared_to(point) <= radius * radius:
			return true
	return false


static func draw(canvas: CanvasItem, area: Dictionary, bounds: Rect2, at: float, warning: bool,
		debug: bool, warning_seconds := 0.9) -> void:
	var edge := WARNING if warning else Color("#bc68d7")
	var tint := Color(edge, .20) if warning else Color(INK, .74)
	var slam: bool = area["kind"] == "slam"
	if area.has("area_radius"):
		var center: Vector2 = area["center"]
		var radius := float(area["area_radius"])
		canvas.draw_circle(center, radius, tint)
		canvas.draw_arc(center, radius, 0, TAU, 28, edge, 2)
		if slam:
			if warning:
				Water.bubbles(canvas, center, radius, at, _warning_strength(area, at, warning_seconds))
			else:
				var axis := Vector2(.42, -.91).normalized()
				_draw_arm(canvas, center, axis, radius * 1.13, radius * 1.14, _arm_age(area, at))
		return
	for rect: Rect2 in rectangles(area, bounds, at, warning):
		canvas.draw_rect(rect, tint)
		canvas.draw_rect(rect, edge, false, 1 if debug else 2)
		if slam:
			var axis := _arm_axis(area)
			var root := rect.get_center() - axis * (rect.size * axis.abs()).length() * .5
			var width := (rect.size * axis.orthogonal().abs()).length()
			if warning:
				Water.bubbles(canvas, root + axis * 10.0, width * .74, at, _warning_strength(area, at, warning_seconds))
			else:
				_draw_arm(canvas, root, axis, (rect.size * axis.abs()).length(), width, _arm_age(area, at))
		elif not warning:
			var padding := minf(4.0, rect.size.x * .25)
			for y: int in range(8, int(rect.size.y), 13):
				var ripple := 3.0 * sin(at * 9.0 + y * .2)
				var start := rect.position + Vector2(padding, y)
				var end := rect.position + Vector2(rect.size.x - padding, y + ripple)
				canvas.draw_line(start + Vector2(0, 3), end + Vector2(0, 3), Color(AttackShadows.INK, .42), 3)
				canvas.draw_line(start, end, Color("#a968bb", .42), 1)
	if warning and area["kind"] == "surge":
		var gap: Array = area["gap"]
		var safe := box([gap[0], 0, float(gap[1]) - float(gap[0]), 1], bounds)
		canvas.draw_dashed_line(safe.position, safe.position + Vector2(0, safe.size.y), Color("#91c1bb"), 1, 5)
		canvas.draw_dashed_line(Vector2(safe.end.x, safe.position.y), safe.end, Color("#91c1bb"), 1, 5)


static func _arm_axis(area: Dictionary) -> Vector2:
	var forward := Vector2.DOWN if area["axis"] == "v" else Vector2.RIGHT
	return -forward if area.get("reverse", false) else forward


static func _warning_strength(area: Dictionary, at: float, seconds: float) -> float:
	var urgent := 1.0 - clampf((float(area["at"]) - at) / maxf(.01, seconds), 0.0, 1.0)
	return .50 + urgent * .50


static func _arm_age(area: Dictionary, at: float) -> float:
	return clampf(inverse_lerp(float(area["start"]), float(area["end"]), at), 0.0, 1.0)


static func _draw_arm(canvas: CanvasItem, root: Vector2, axis: Vector2, length: float, width: float, age: float) -> void:
	Water.splash(canvas, root + axis * 8.0, axis, minf(width, 31.0), age)
	var cross := axis.orthogonal()
	var extension := lerpf(.76, 1.0, smoothstep(0.0, .13, age))
	var reach := length * extension * (1.0 - smoothstep(.18, 1.0, age))
	if reach < 1.0:
		return
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for step: int in range(9):
		var fraction := step / 8.0
		var sway := sin(fraction * 7.0 - age * 4.0) * width * .12 * fraction
		var center := root + axis * reach * fraction + cross * sway
		var thickness := width * (.37 - .35 * fraction) * (1.0 - age * .43)
		upper.append(center - cross * thickness)
		lower.append(center + cross * thickness)
	lower.reverse()
	var silhouette := upper.duplicate()
	silhouette.append_array(lower)
	var lift := sin(smoothstep(0.0, .64, age) * PI)
	AttackShadows.silhouette(canvas, silhouette, Vector2(5.0 + lift * 4.0, 4.0 + lift * 5.0), .66)
	canvas.draw_colored_polygon(silhouette, Color("#25112f"))
	canvas.draw_polyline(upper, Color("#dfa0ee"), 3)
