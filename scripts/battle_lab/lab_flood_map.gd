extends Control

const Hazards := preload("res://scripts/battle_lab/lab_hazards.gd")
const LIGHT := Color("#ffd487")

var flooded: Array[Array] = []
var cleansed: Array = []
var wave := 0.0
var arena_size := Vector2(440, 184)


func _draw() -> void:
	var available := size - Vector2(24, 4)
	if available.x <= 0.0 or available.y <= 0.0:
		return
	var dimensions := available
	if not cleansed.is_empty():
		dimensions = arena_size * minf(available.x / arena_size.x, available.y / arena_size.y)
	var frame := Rect2((size - dimensions) * .5, dimensions)
	draw_rect(frame, Color("#1b2b3c"))
	if not cleansed.is_empty():
		_draw_arena_floor(frame)
	for tile: Array in flooded:
		_water(Hazards.box(tile, frame))
	if not cleansed.is_empty():
		_draw_cleansing_wave(frame, Hazards.box(cleansed, frame))
	draw_rect(frame, Color("#9ea7ca"), false, 1)


func _draw_arena_floor(frame: Rect2) -> void:
	var tint := Color("#465c69", .45)
	for x: int in range(18, int(frame.size.x), 18):
		draw_line(frame.position + Vector2(x, 0), frame.position + Vector2(x, frame.size.y), tint, 1)
	for y: int in range(18, int(frame.size.y), 18):
		draw_line(frame.position + Vector2(0, y), frame.position + Vector2(frame.size.x, y), tint, 1)


func _water(region: Rect2) -> void:
	if region.size.x <= 1.0:
		return
	draw_rect(region, Color("#633379"))
	draw_rect(region, Color("#cf83dc"), false, 1)
	for y: int in range(7, int(region.size.y), 9):
		var end := minf(3.0, region.size.x * .25)
		draw_line(region.position + Vector2(end, y), region.position + Vector2(region.size.x - end, y + 2.0),
			Color("#c382d6", .39), 1)


func _draw_cleansing_wave(frame: Rect2, region: Rect2) -> void:
	var left := region.get_center().x < frame.get_center().x
	var far := region.position.x if left else region.end.x
	var near_edge := region.end.x if left else region.position.x
	var front := lerpf(frame.get_center().x, far, smoothstep(0.0, .92, wave))
	var border := clampf(front, region.position.x, region.end.x)
	var remains := Rect2(Vector2(minf(far, border), region.position.y), Vector2(absf(border - far), region.size.y))
	_water(remains)
	var freed := Rect2(Vector2(minf(border, near_edge), region.position.y), Vector2(absf(near_edge - border), region.size.y))
	if freed.size.x > 0.0:
		draw_rect(freed, Color(LIGHT, .22 + (1.0 - wave) * .26))
		draw_rect(freed, Color(LIGHT, .82), false, 1.5)
	var points := PackedVector2Array()
	for step: int in range(16):
		var y := frame.size.y * step / 15.0
		var shimmer := sin(step * .71 - wave * 13.0) * 2.6
		points.append(Vector2(clampf(front + shimmer, frame.position.x, frame.end.x), frame.position.y + y))
	draw_polyline(points, Color(LIGHT, (1.0 - wave) * .58), 6.0)
	draw_polyline(points, Color("#fff1c1", (1.0 - wave) * .97), 2.0)
