extends Control

const COUNT := 88
var lantern_uv := Vector2(.19, .52)
var warmth := 1.0
var _drops := PackedVector3Array()
var _clock := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var random := RandomNumberGenerator.new()
	random.seed = 34760
	for index: int in COUNT:
		_drops.append(Vector3(random.randf(), random.randf(), random.randf_range(.51, 1.18)))


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	for drop: Vector3 in _drops:
		var uv := Vector2(fposmod(drop.x - _clock * .024, 1.0), fposmod(drop.y + _clock * .56 * drop.z, 1.0))
		var distance_to_lamp := ((uv - lantern_uv) * Vector2(1.6, .84)).length()
		var glow := (1.0 - smoothstep(.026, .23, distance_to_lamp)) * minf(warmth, 1.4)
		var open_field := smoothstep(.12, .38, absf(uv.x - .50))
		var alpha := (.014 + open_field * .035 + glow * .102) * drop.z
		var tint := Color("#98aed0").lerp(Color("#ffd29c"), clampf(glow, 0.0, 1.0))
		tint.a = alpha
		var start := uv * size
		var tail := Vector2(-size.y * .0019, size.y * .0108) * drop.z
		draw_line(start, start + tail, tint, 1.0, true)
