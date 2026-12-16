extends Control

const Art := preload("res://scripts/battle_lab/lab_boss_art.gd")
const InkMaterial := preload("res://scripts/experiments/klyaksa_diorama/ink_material.gd")
const FEET := Vector2(128.0, 172.0)
const HEIGHT := 159.0
const IDLE_TILE := Vector2(128.0, 128.0)
const IDLE_BASE_Y := 109.0
const IDLE_ANCHOR := Vector2(64.0, 111.0)
const IDLE_HEIGHT := 95.0
const IDLE_BASE_GAP := (IDLE_ANCHOR.y - IDLE_BASE_Y) * HEIGHT * .91 / IDLE_HEIGHT
const IDLE_COLUMNS := 8
const IDLE_FRAME_COUNT := 64
const IDLE_FPS := 28.0
const ATTACK_TILE := Vector2(156.0, 114.0)
const ATTACK_CENTER_X := 78.0
## Bottom of the central body in each frame, excluding the side splashes.
const ATTACK_BASE_Y := [108, 108, 108, 108, 108, 109, 108, 108, 110, 110, 110, 110, 112, 112, 112, 112]
const ATTACK_COLUMNS := 4
const ATTACK_FRAME_COUNT := 16
const ATTACK_IMPACT_FRAME := 6
const ATTACK_HEIGHT := 100.0
const OPENING_WINDUP := .75
const OPENING_RECOVERY := .90
const OPENING_ATTACK_TIME := OPENING_WINDUP + OPENING_RECOVERY
const ATTACK_BLEND_TIME := .12

var flare := 0.0
var defeat := 0.0
var clock := 0.0
var attack_age := INF
var idle_pulse := true
var animated_idle := false
var animated_attack := false
var attack_lead := Art.WINDUP_TIME
var attack_duration := Art.RECOVERY_TIME
var opening_attack_time := INF
var _idle_time := 0.0
var _last_idle_frame := 0


func advance_idle(delta: float) -> void:
	if _plays_idle():
		_idle_time = fposmod(_idle_time + delta, IDLE_FRAME_COUNT / IDLE_FPS)
		_last_idle_frame = _idle_frame()
	else:
		_idle_time = 0.0


func _plays_idle() -> bool:
	var timing := _attack_timing()
	return animated_idle and defeat <= 0.0 and flare <= 0.0 and (timing.x < -timing.y or timing.x >= timing.z)


func _idle_frame() -> int:
	return mini(floori(_idle_time * IDLE_FPS), IDLE_FRAME_COUNT - 1)


func _attack_timing() -> Vector3:
	if is_finite(opening_attack_time):
		return Vector3(opening_attack_time - OPENING_WINDUP, OPENING_WINDUP, OPENING_RECOVERY)
	return Vector3(attack_age, attack_lead, attack_duration)


func _attack_position(timing: Vector3) -> float:
	if not animated_attack or defeat > 0.0 or flare > 0.0:
		return -1.0
	var age := timing.x
	if age < -timing.y or age >= timing.z:
		return -1.0
	if age < 0.0:
		return inverse_lerp(-timing.y, 0.0, age) * ATTACK_IMPACT_FRAME
	return minf(ATTACK_IMPACT_FRAME + age / timing.z * (ATTACK_FRAME_COUNT - ATTACK_IMPACT_FRAME),
		ATTACK_FRAME_COUNT - 1.0)


func _draw() -> void:
	var timing := _attack_timing()
	var attack := _attack_position(timing)
	if attack >= 0.0:
		_draw_attack(attack, timing)
	elif _plays_idle():
		draw_texture_rect_region(InkMaterial.IDLE_ATLAS, _destination(IDLE_TILE, IDLE_ANCHOR, IDLE_HEIGHT),
			_frame_region(_idle_frame(), IDLE_COLUMNS, IDLE_TILE))
	else:
		var feet := FEET
		# The legacy reaction pose already anchors its base to the supplied feet.
		if animated_idle and flare > 0.0 and defeat <= 0.0:
			feet.y -= IDLE_BASE_GAP
		Art.draw_actor(self, feet, HEIGHT, flare, defeat, clock, attack_age, idle_pulse)


func _draw_attack(position: float, timing: Vector3) -> void:
	var frame := floori(position)
	var next_frame := mini(frame + 1, ATTACK_FRAME_COUNT - 1)
	var paint := material as ShaderMaterial
	var phase := position - frame if paint != null else 0.0
	var base_gap := IDLE_BASE_GAP * ATTACK_HEIGHT / (HEIGHT * .91)
	var anchor := Vector2(ATTACK_CENTER_X, ATTACK_BASE_Y[frame] + base_gap)
	var next_anchor := Vector2(ATTACK_CENTER_X, ATTACK_BASE_Y[next_frame] + base_gap)
	var destination := _destination(ATTACK_TILE, anchor, ATTACK_HEIGHT)
	destination.position.y = lerpf(destination.position.y, _destination(ATTACK_TILE, next_anchor, ATTACK_HEIGHT).position.y, phase)
	var source := _frame_region(frame, ATTACK_COLUMNS, ATTACK_TILE)
	if paint != null:
		var atlas_size := InkMaterial.ATTACK_ATLAS.get_size()
		paint.set_shader_parameter("attack_phase", phase)
		paint.set_shader_parameter("attack_cell", source.position / atlas_size)
		paint.set_shader_parameter("attack_next_cell", _frame_region(next_frame, ATTACK_COLUMNS, ATTACK_TILE).position / atlas_size)
		_blend_attack_idle(paint, destination, timing)
	draw_texture_rect_region(InkMaterial.ATTACK_ATLAS, destination, source)


func _blend_attack_idle(paint: ShaderMaterial, destination: Rect2, timing: Vector3) -> void:
	var blend_in := 1.0 - smoothstep(0.0, minf(ATTACK_BLEND_TIME, timing.y * .25), timing.x + timing.y)
	var blend_out := 1.0 - smoothstep(0.0, minf(ATTACK_BLEND_TIME, timing.z * .25), timing.z - timing.x)
	var blend := maxf(blend_in, blend_out) if animated_idle else 0.0
	paint.set_shader_parameter("attack_idle_weight", blend)
	if blend <= 0.0:
		return
	var frame := _last_idle_frame if blend_in > blend_out else 0
	var idle_cell := _frame_region(frame, IDLE_COLUMNS, IDLE_TILE).position / InkMaterial.IDLE_ATLAS.get_size()
	var idle_dest := _destination(IDLE_TILE, IDLE_ANCHOR, IDLE_HEIGHT)
	var idle_scale := IDLE_TILE / idle_dest.size / InkMaterial.IDLE_ATLAS.get_size()
	var offset := idle_cell + (destination.position - idle_dest.position) * idle_scale
	var extent := destination.size * idle_scale
	paint.set_shader_parameter("attack_idle_cell", idle_cell)
	paint.set_shader_parameter("attack_idle_uv", Vector4(offset.x, offset.y, extent.x, extent.y))


func _frame_region(frame: int, columns: int, tile: Vector2) -> Rect2:
	@warning_ignore("integer_division")
	var cell := Vector2(frame % columns, frame / columns)
	return Rect2(cell * tile, tile)


func _destination(tile: Vector2, anchor: Vector2, height: float) -> Rect2:
	var sprite_scale := HEIGHT * .91 / height
	return Rect2((FEET - anchor * sprite_scale).round(), (tile * sprite_scale).round())
