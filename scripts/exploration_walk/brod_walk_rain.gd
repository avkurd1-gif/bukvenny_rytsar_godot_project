extends Control

const COUNT := 126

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
	for drop: Vector3 in _drops:
		var point := Vector2(fposmod(drop.x - _clock * .038, 1.0), fposmod(drop.y + _clock * .62 * drop.z, 1.0)) * size
		var streak := Vector2(-size.x * .0027, size.y * .015) * drop.z
		draw_line(point, point + streak, Color(.68, .76, .89, .17), 1.0, true)
