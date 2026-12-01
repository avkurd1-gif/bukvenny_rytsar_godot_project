extends Control

const Hazards := preload("res://scripts/battle_lab/lab_hazards.gd")

var flooded: Array[Array] = []
var cleansed: Array = []
var wave := 0.0


func _draw() -> void:
	var frame := Rect2(Vector2(28, 2), size - Vector2(56, 4))
	draw_rect(frame, Color("#1b2b3c"))
	for tile: Array in flooded:
		var region := Hazards.box(tile, frame)
		draw_rect(region, Color("#633379"))
		draw_rect(region, Color("#cf83dc"), false, 1)
	if not cleansed.is_empty():
		var region := Hazards.box(cleansed, frame)
		draw_rect(region, Color("#efc57f", .27 + .50 * (1.0 - wave)))
		draw_rect(region, Color("#ffd487"), false, 2)
		var pulse_x := lerpf(frame.get_center().x, region.get_center().x, wave)
		draw_line(Vector2(pulse_x, frame.position.y), Vector2(pulse_x, frame.end.y), Color("#ffd487"), 2)
	draw_rect(frame, Color("#9ea7ca"), false, 1)
