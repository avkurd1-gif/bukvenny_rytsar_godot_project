extends RefCounted

const Hazards := preload("res://scripts/battle_lab/lab_hazards.gd")
const Lake := preload("res://scripts/battle_lab/lab_lake_attacks.gd")
const LIGHT := Color("#ffd487")


static func draw(canvas: CanvasItem, frame: Rect2, flooded: Array[Array], cleansed: Array,
		wave: float, clock: float) -> void:
	var regions: Array[Rect2] = []
	for tile: Array in flooded:
		regions.append(Hazards.box(tile, frame))
	if cleansed.is_empty():
		draw_banks(canvas, frame, regions, clock)
		return
	var region := Hazards.box(cleansed, frame)
	var far := region.position.x if region.get_center().x < frame.get_center().x else region.end.x
	var front := lerpf(frame.get_center().x, far, smoothstep(0.0, .92, wave))
	var border := clampf(front, region.position.x, region.end.x)
	regions.append(Rect2(Vector2(minf(far, border), region.position.y), Vector2(absf(border - far), region.size.y)))
	draw_banks(canvas, frame, regions, clock)
	_draw_cleansing_wave(canvas, region, front, wave, clock)


static func draw_banks(canvas: CanvasItem, frame: Rect2, regions: Array[Rect2], clock: float) -> void:
	var left := Rect2()
	var right := Rect2()
	for region: Rect2 in regions:
		if not region.has_area():
			continue
		if region.get_center().x < frame.get_center().x:
			left = left.merge(region) if left.has_area() else region
		else:
			right = right.merge(region) if right.has_area() else region
	Lake.ink_front(canvas, left, Vector2.RIGHT, clock)
	Lake.ink_front(canvas, right, Vector2.LEFT, clock)


static func _draw_cleansing_wave(canvas: CanvasItem, region: Rect2, front: float, wave: float, clock: float) -> void:
	var alpha := sin(clampf(wave, 0.0, 1.0) * PI)
	for step: int in range(15):
		var drift := sin(step * .84 - clock * 9.0)
		var center := Vector2(front + drift * 5.0, region.position.y + region.size.y * (step + .5) / 15.0)
		canvas.draw_line(center + Vector2(-4, 3), center + Vector2(6, -2), Color(LIGHT, alpha * .79), 1.4)
		canvas.draw_rect(Rect2(center + Vector2(-9.0 * drift, -2), Vector2(1.7, 1.2)), Color(LIGHT, alpha * .62))
