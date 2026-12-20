extends Control

const COUNT := 105

var _drops := PackedVector3Array()
var _clock := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 93453
	for index: int in range(COUNT):
		_drops.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(.68, 1.32)))


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	var gust := .90 + .34 * sin(_clock * .79)
	for drop: Vector3 in _drops:
		var point := Vector2(fposmod(drop.x - _clock * .038, 1.0), fposmod(drop.y + _clock * .62 * drop.z, 1.0)) * size
		var streak := Vector2(-size.y * .0041 * gust, size.y * .014) * drop.z
		var opacity := lerpf(.035, .12, clampf((drop.z - .68) / .64, 0.0, 1.0))
		draw_line(point, point + streak, Color(.57, .73, .84, opacity), 1.0, true)
