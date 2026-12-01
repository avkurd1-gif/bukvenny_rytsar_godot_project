extends RefCounted

const Patterns := preload("res://scripts/battle_lab/lab_patterns.gd")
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


static func draw(canvas: CanvasItem, area: Dictionary, bounds: Rect2, at: float, warning: bool, debug: bool) -> void:
	var edge := WARNING if warning else Color("#bc68d7")
	var tint := Color(edge, .20) if warning else Color(INK, .74)
	if area.has("area_radius"):
		var center: Vector2 = area["center"]
		var radius := float(area["area_radius"])
		canvas.draw_circle(center, radius, tint)
		canvas.draw_arc(center, radius, 0, TAU, 28, edge, 2)
		if not warning and area["kind"] == "slam":
			var age := clampf((at - float(area["start"])) / .38, 0.0, 1.0)
			canvas.draw_circle(center, radius * (1.0 - age * .72), Color("#1b0e2b"))
			canvas.draw_arc(center, radius * (1.0 - age * .72), .3, TAU - .4, 25, edge, 3)
		return
	for rect: Rect2 in rectangles(area, bounds, at, warning):
		canvas.draw_rect(rect, tint)
		canvas.draw_rect(rect, edge, false, 1 if debug else 2)
		if area["kind"] == "slam" and not warning:
			_draw_arm(canvas, rect, area, at)
		elif not warning:
			var padding := minf(4.0, rect.size.x * .25)
			for y: int in range(8, int(rect.size.y), 13):
				var ripple := 3.0 * sin(at * 9.0 + y * .2)
				canvas.draw_line(rect.position + Vector2(padding, y), rect.position + Vector2(rect.size.x - padding, y + ripple),
					Color("#a968bb", .42), 1)
	if warning and area["kind"] == "surge":
		var gap: Array = area["gap"]
		var safe := box([gap[0], 0, float(gap[1]) - float(gap[0]), 1], bounds)
		canvas.draw_dashed_line(safe.position, safe.position + Vector2(0, safe.size.y), Color("#91c1bb"), 1, 5)
		canvas.draw_dashed_line(Vector2(safe.end.x, safe.position.y), safe.end, Color("#91c1bb"), 1, 5)


static func _draw_arm(canvas: CanvasItem, rect: Rect2, area: Dictionary, at: float) -> void:
	var vertical: bool = area["axis"] == "v"
	var axial := Vector2.DOWN if vertical else Vector2.RIGHT
	var cross := Vector2.RIGHT if vertical else Vector2.DOWN
	var length := rect.size.y if vertical else rect.size.x
	var width := rect.size.x if vertical else rect.size.y
	var age := clampf((at - float(area["start"])) / .38, 0.0, 1.0)
	var direction := -1.0 if area.get("reverse", false) else 1.0
	var root := rect.get_center() - axial * length * .5 * direction
	var reach := length * (1.0 - smoothstep(.10, 1.0, age))
	if reach < 1.0:
		return
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for step: int in range(9):
		var fraction := step / 8.0
		var center := root + axial * reach * fraction * direction + cross * sin(fraction * 7.0) * width * .12
		var thickness := width * (.38 - .35 * fraction)
		upper.append(center - cross * thickness)
		lower.append(center + cross * thickness)
	lower.reverse()
	var silhouette := upper.duplicate()
	silhouette.append_array(lower)
	canvas.draw_colored_polygon(silhouette, Color("#25112f"))
	canvas.draw_polyline(upper, Color("#dfa0ee"), 3)
