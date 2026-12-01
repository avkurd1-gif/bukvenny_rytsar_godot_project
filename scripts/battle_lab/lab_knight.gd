extends RefCounted

enum Contact { IGNORED, HIT, BLOCK }

var position := Vector2.ZERO
var guarding := false
var invulnerability := 0.0
var radius := 0.0
var _speed := 0.0
var _guard_speed := 0.0
var _immunity_time := 0.0


func setup(hero: Dictionary, shield: Dictionary, spawn: Vector2) -> void:
	position = spawn
	guarding = false
	invulnerability = 0.0
	radius = float(hero["hit_radius"])
	_speed = float(hero["speed"])
	_guard_speed = _speed * float(shield["slowdown"])
	_immunity_time = float(hero["invulnerability"])


func move(delta: float, axis: Vector2, shield_held: bool, bounds: Rect2) -> void:
	guarding = shield_held
	invulnerability = maxf(0.0, invulnerability - delta)
	position += axis.limit_length() * ( _guard_speed if guarding else _speed) * delta
	position = position.clamp(bounds.position + Vector2.ONE * radius, bounds.end - Vector2.ONE * radius)


func contact(blockable: bool) -> Contact:
	if guarding and blockable:
		return Contact.BLOCK
	if invulnerability > 0.0:
		return Contact.IGNORED
	invulnerability = _immunity_time
	return Contact.HIT
