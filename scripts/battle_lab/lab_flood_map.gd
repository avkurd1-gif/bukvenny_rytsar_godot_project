extends RefCounted

const Hazards := preload("res://scripts/battle_lab/lab_hazards.gd")
const LIGHT := Color("#ffd487")


static func draw(canvas: CanvasItem, frame: Rect2, flooded: Array[Array], cleansed: Array, wave: float) -> void:
	for tile: Array in flooded:
		_water(canvas, Hazards.box(tile, frame))
	if not cleansed.is_empty():
		_draw_cleansing_wave(canvas, frame, Hazards.box(cleansed, frame), wave)


static func _water(canvas: CanvasItem, region: Rect2) -> void:
	if region.size.x <= 1.0:
		return
	canvas.draw_rect(region, Color("#633379ba"))
	canvas.draw_rect(region, Color("#cf83dc"), false, 1)
	for y: int in range(7, int(region.size.y), 9):
		var end := minf(3.0, region.size.x * .25)
		canvas.draw_line(region.position + Vector2(end, y), region.position + Vector2(region.size.x - end, y + 2.0),
			Color("#c382d6", .39), 1)


static func _draw_cleansing_wave(canvas: CanvasItem, frame: Rect2, region: Rect2, wave: float) -> void:
	var left := region.get_center().x < frame.get_center().x
	var far := region.position.x if left else region.end.x
	var near_edge := region.end.x if left else region.position.x
	var front := lerpf(frame.get_center().x, far, smoothstep(0.0, .92, wave))
	var border := clampf(front, region.position.x, region.end.x)
	var remains := Rect2(Vector2(minf(far, border), region.position.y), Vector2(absf(border - far), region.size.y))
	_water(canvas, remains)
	var freed := Rect2(Vector2(minf(border, near_edge), region.position.y), Vector2(absf(near_edge - border), region.size.y))
	if freed.size.x > 0.0:
		canvas.draw_rect(freed, Color(LIGHT, .12 + (1.0 - wave) * .28))
		canvas.draw_rect(freed, Color(LIGHT, .70), false, 1)
	var points := PackedVector2Array()
	for step: int in range(16):
		var y := frame.size.y * step / 15.0
		var shimmer := sin(step * .71 - wave * 13.0) * 2.6
		points.append(Vector2(clampf(front + shimmer, frame.position.x, frame.end.x), frame.position.y + y))
	canvas.draw_polyline(points, Color(LIGHT, (1.0 - wave) * .46), 5.0)
	canvas.draw_polyline(points, Color("#fff1c1", (1.0 - wave) * .94), 1.8)
