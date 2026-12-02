extends Control

signal shield_contact
signal black_reached
signal finished

const KNIGHT := preload("res://assets/battle_lab/fighters/knight/intro.png")
const KNIGHT_TILE := Vector2(124, 98)
# Keep the original pose grid for staging and shield anchors.
const KNIGHT_FRAME := KNIGHT_TILE * 2.0
const KNIGHT_FEET := Vector2(118, 187)
const KNIGHT_FIRST_HIT := 7
const KNIGHT_SHIELD := [
	Vector2(193, 91), Vector2(235, 57), Vector2(234, 58), Vector2(234, 60), Vector2(232, 62),
	Vector2(228, 64), Vector2(217, 68), Vector2(204, 76), Vector2(199, 87),
]
const BLOT := preload("res://assets/battle_lab/fighters/blot/frames.tres")
const KLYAKSA := preload("res://assets/battle_lab/fighters/klaksa/frames.tres")
const TAVERN := preload("res://assets/battle_lab/backdrops/tavern.webp")
const LAKE := preload("res://assets/battle_lab/backdrops/black-lake.webp")
const CANVAS := Vector2(480, 270)
const IDLE_TIME := 3.0
const BRACE_TIME := IDLE_TIME + 0.32
const CONTACT_TIME := IDLE_TIME + 0.43
const FADE_START := IDLE_TIME + 1.08
const BLACK_TIME := FADE_START + 1.15
const REVEAL_START := BLACK_TIME + 0.12
const END_TIME := REVEAL_START + 0.60

var elapsed := 0.0
var _at_lake := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cancel()


func play(at_lake := false) -> void:
	_at_lake = at_lake
	elapsed = 0.0
	show()
	set_physics_process(true)
	queue_redraw()


func cancel() -> void:
	hide()
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	var before := elapsed
	elapsed += delta
	if before < CONTACT_TIME and elapsed >= CONTACT_TIME:
		shield_contact.emit()
	if before < BLACK_TIME and elapsed >= BLACK_TIME:
		black_reached.emit()
	if elapsed >= END_TIME:
		cancel()
		finished.emit()
	else:
		queue_redraw()


func _draw() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	if elapsed >= BLACK_TIME:
		draw_rect(bounds, Color(0, 0, 0, 1.0 - smoothstep(REVEAL_START, END_TIME, elapsed)))
		return
	draw_rect(bounds, Color("#080a13"))
	var zoom := minf(size.x / CANVAS.x, size.y / CANVAS.y)
	draw_set_transform(((size - CANVAS * zoom) * .5).round(), 0.0, Vector2.ONE * zoom)
	draw_texture_rect(LAKE if _at_lake else TAVERN, Rect2(Vector2.ZERO, CANVAS), false)
	draw_rect(Rect2(Vector2.ZERO, CANVAS), Color("#05091512"))

	var attack_age := elapsed - IDLE_TIME
	var hit_age := elapsed - CONTACT_TIME
	var distance := 24.0 if _at_lake else 49.0
	var lunge := distance * smoothstep(.225, .43, attack_age) * (1.0 - smoothstep(.57, 1.08, attack_age))
	lunge -= 9.0 * sin(smoothstep(0.0, .225, attack_age) * PI)
	var recoil := 4.0 * (1.0 - smoothstep(0.0, .22, hit_age)) if hit_age >= 0.0 else 0.0
	var floor_y := 225.0 if _at_lake else 222.0
	var hero_feet := Vector2((113.0 if _at_lake else 119.0) - recoil, floor_y)
	var enemy_feet := Vector2((345.0 if _at_lake else 359.0) - lunge, floor_y)
	var hero_scale := .49 if _at_lake else .58
	var hero_frame := _knight_frame()
	var shield_tip: Vector2 = KNIGHT_SHIELD[maxi(0, hero_frame - KNIGHT_FIRST_HIT)]
	var shield := hero_feet + (shield_tip - KNIGHT_FEET) * hero_scale
	var claw := enemy_feet + (Vector2(-98, -56) if _at_lake else Vector2(-73, -45))
	var enemy_frames := KLYAKSA if _at_lake else BLOT
	var attacking := attack_age >= 0.0
	var frame := _attack_frame(enemy_frames, attack_age) if attacking else 0
	var enemy := enemy_frames.get_frame_texture(&"attack" if attacking else &"idle", frame)
	var breath := sin(elapsed * 4.1)
	var enemy_scale := Vector2(1.0 - breath * .012, 1.0 + breath * .014)
	_draw_fighter(enemy, enemy_feet, enemy_scale, .64 if attacking and frame == 1 else .50, Color.WHITE)
	_draw_lash(claw, shield, attack_age)
	_draw_knight(hero_feet, hero_scale, hero_frame)
	_draw_sparks(shield, hit_age)
	draw_set_transform(Vector2.ZERO)
	draw_rect(bounds, Color(0, 0, 0, smoothstep(FADE_START, BLACK_TIME, elapsed)))


func _attack_frame(frames: SpriteFrames, age: float) -> int:
	var last := frames.get_frame_count(&"attack") - 1
	for index: int in range(last):
		age -= frames.get_frame_duration(&"attack", index) / frames.get_animation_speed(&"attack")
		if age < 0.0:
			return index
	return last


func _knight_frame() -> int:
	var age := elapsed - BRACE_TIME
	if age < 0.0:
		return floori(elapsed * 7.0 / 4.0) % KNIGHT_FIRST_HIT
	# Knight.tscn holds the first raised-shield pose for 2.3 frames at 15 fps.
	if age < 1.0 / 15.0:
		return KNIGHT_FIRST_HIT
	if age < 3.3 / 15.0:
		return KNIGHT_FIRST_HIT + 1
	return mini(15, KNIGHT_FIRST_HIT + 2 + floori(age * 15.0 - 3.3))


func _draw_knight(feet: Vector2, visual_scale: float, frame: int) -> void:
	var source := Rect2(Vector2(frame % 8, floori(frame / 8.0)) * KNIGHT_TILE, KNIGHT_TILE)
	var destination := Rect2((feet - KNIGHT_FEET * visual_scale).round(), KNIGHT_FRAME * visual_scale)
	var reflection := destination
	reflection.position.y = feet.y + 1.0 + (KNIGHT_FRAME.y - KNIGHT_FEET.y) * visual_scale * .24
	reflection.size.y *= -.24
	draw_texture_rect_region(KNIGHT, reflection, source, Color(.56, .69, .92, .23 if _at_lake else .12))
	draw_texture_rect_region(KNIGHT, destination, source)


func _draw_fighter(texture: Texture2D, feet: Vector2, visual_scale: Vector2, anchor: float, tint: Color) -> void:
	var extent := (texture.get_size() * visual_scale).round()
	var top := (feet - Vector2(extent.x * anchor, extent.y)).round()
	var reflection := Rect2(Vector2(top.x, feet.y + 1.0), Vector2(extent.x, -extent.y * .24))
	draw_texture_rect(texture, reflection, false, Color(0.56, 0.69, 0.92, .23 if _at_lake else .12))
	draw_texture_rect(texture, Rect2(top, extent), false, tint)


func _draw_lash(claw: Vector2, shield: Vector2, attack_age: float) -> void:
	if attack_age < .24 or attack_age >= .66:
		return
	var extent := smoothstep(.24, .43, attack_age) * (1.0 - smoothstep(.49, .66, attack_age))
	var tip := claw.lerp(shield, extent)
	var curve := PackedVector2Array()
	var ridge := PackedVector2Array()
	for index: int in range(13):
		var fraction := index / 12.0
		var point := (claw.lerp(tip, fraction) - Vector2(0, sin(fraction * PI) * 13.0)).round()
		curve.append(point)
		ridge.append(point - Vector2(0, 3))
	draw_polyline(curve, Color("#21122f"), 10)
	draw_polyline(curve, Color("#532569"), 6)
	draw_polyline(ridge, Color("#bc6fe6"), 2)


func _draw_sparks(shield: Vector2, hit_age: float) -> void:
	if hit_age < 0.0 or hit_age >= .32:
		return
	var progress := hit_age / .32
	for index: int in range(12):
		var direction := Vector2.from_angle(index * 2.4)
		var tip := (shield + direction * progress * (17.0 + index * 2.0) + Vector2(0, 12.0 * progress * progress)).round()
		var spark := Color("#ffe4a8") if index % 3 != 0 else Color("#bc6fe6")
		spark.a = 1.0 - progress
		draw_line(tip - direction * (5.0 - progress * 3.0), tip, spark, 2.0)
