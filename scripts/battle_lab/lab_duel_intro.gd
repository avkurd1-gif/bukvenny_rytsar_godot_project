extends Control

signal shield_contact
signal black_reached
signal finished

enum Place { TAVERN, LAKE, LIBRARY, CELLAR, RUINS }

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const SpiderMotion := preload("res://scripts/battle_lab/webweaver_motion.gd")
const Silk := preload("res://scripts/battle_lab/webweaver_silk.gd")
const Magic := preload("res://scripts/battle_lab/putanik_magic.gd")
const Slovozhor := preload("res://scripts/battle_lab/slovozhor_art.gd")
const AttackShadows := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
const Tentacle := preload("res://scripts/battle_lab/lab_ink_tentacle.gd")
const KNIGHT := preload("res://assets/battle_lab/fighters/knight/profile.png")
const KNIGHT_SHIELD := [
	Vector2(104, 84), Vector2(134, 82), Vector2(153, 76), Vector2(103, 87),
]
const BLOT := preload("res://assets/battle_lab/fighters/blot/frames.tres")
const KLYAKSA := preload("res://assets/battle_lab/fighters/klaksa/frames.tres")
const SPIDER := preload("res://assets/battle_lab/fighters/spider/profile.tres")
const PUTANIK := [
	preload("res://assets/battle_lab/fighters/putanik/idle.png"),
	preload("res://assets/battle_lab/fighters/putanik/windup.png"),
	preload("res://assets/battle_lab/fighters/putanik/attack.png"),
	preload("res://assets/battle_lab/fighters/putanik/recover.png"),
]
const PUTANIK_ANCHORS := [.46, .50, .64, .53]
const PUTANIK_STAFF := [Vector2(16, 20), Vector2(52, 12), Vector2(23, 25), Vector2(13, 22)]
const TAVERN := preload("res://assets/battle_lab/backdrops/tavern.webp")
const LAKE := preload("res://assets/battle_lab/backdrops/black-lake.webp")
const LIBRARY := preload("res://assets/battle_lab/backdrops/library.webp")
const CELLAR := preload("res://assets/battle_lab/backdrops/putanik-cellar.webp")
const RUINS := preload("res://assets/battle_lab/backdrops/ruins-profile.webp")
const STAGES := [
	{"backdrop": TAVERN, "enemy": BLOT, "floor": 222.0, "knight_x": 119.0, "enemy_x": 359.0,
		"knight_scale": 1.0, "lunge": 49.0, "strike_origin": Vector2(-73, -45)},
	{"backdrop": LAKE, "enemy": KLYAKSA, "floor": 225.0, "knight_x": 113.0, "enemy_x": 345.0,
		"knight_scale": .83, "lunge": 24.0, "strike_origin": Vector2(-98, -56)},
	{"backdrop": LIBRARY, "enemy": SPIDER, "floor": 226.0, "knight_x": 114.0, "enemy_x": 345.0,
		"knight_scale": .83, "lunge": 7.0},
	{"backdrop": CELLAR, "floor": 226.0, "knight_x": 114.0, "enemy_x": 351.0,
		"knight_scale": .83, "lunge": 6.0},
	{"backdrop": RUINS, "floor": 230.0, "knight_x": 126.0, "enemy_x": 343.0,
		"knight_scale": .85, "lunge": 5.0},
]
const CANVAS := Vector2(480, 270)
const IDLE_TIME := 3.0
const BRACE_LEAD := .11
const CONTACT_TIME := IDLE_TIME + 0.43
const PUTANIK_FLIGHT := .24
const PUTANIK_CONTACT := IDLE_TIME + .29 + PUTANIK_FLIGHT
const SLOVOZHOR_FLIGHT := .26
const SLOVOZHOR_CONTACT := IDLE_TIME + .27 + SLOVOZHOR_FLIGHT
const FADE_START := IDLE_TIME + 1.08
const BLACK_TIME := FADE_START + 1.15
const REVEAL_START := BLACK_TIME + 0.12
const END_TIME := REVEAL_START + 0.60

var elapsed := 0.0
var place: Place = Place.TAVERN


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cancel()


func play(location: Place = Place.TAVERN) -> void:
	place = location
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
	var contact := _contact_time()
	if before < contact and elapsed >= contact:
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
	var scene: Dictionary = STAGES[place]
	draw_texture_rect(scene["backdrop"], Rect2(Vector2.ZERO, CANVAS), false)
	draw_rect(Rect2(Vector2.ZERO, CANVAS), Color("#05091512"))

	var attack_age := elapsed - IDLE_TIME
	var hit_age := elapsed - _contact_time()
	var distance: float = scene["lunge"]
	var lunge := distance * smoothstep(.225, .43, attack_age) * (1.0 - smoothstep(.57, 1.08, attack_age))
	lunge -= 9.0 * sin(smoothstep(0.0, .225, attack_age) * PI)
	var recoil := 4.0 * (1.0 - smoothstep(0.0, .22, hit_age)) if hit_age >= 0.0 else 0.0
	var floor_y: float = scene["floor"]
	var hero_feet := Vector2(float(scene["knight_x"]) - recoil, floor_y)
	var enemy_feet := Vector2(float(scene["enemy_x"]) - lunge, floor_y)
	var hero_scale: float = scene["knight_scale"]
	if place == Place.LIBRARY:
		var descent := smoothstep(.10, 1.10, elapsed)
		enemy_feet.y -= 162.0 * (1.0 - descent)
		if elapsed < 1.25:
			var strand := enemy_feet + Vector2(14, -92)
			draw_line(Vector2(strand.x, 0), strand, Color("#c791ef"), 1.0)
			draw_circle(strand, 2.0, Color("#eed9fa"))
	var hero_frame := _knight_frame()
	var shield_tip: Vector2 = KNIGHT_SHIELD[hero_frame]
	var shield := hero_feet + (shield_tip - Sprites.FEET) * hero_scale
	var impact := shield
	match place:
		Place.LAKE:
			var lake_feet := Vector2(float(scene["enemy_x"]), floor_y)
			_draw_fighter(KLYAKSA.get_frame_texture(&"idle", 0), lake_feet, Vector2.ONE, .50, Color.WHITE)
			var reach := smoothstep(.16, .43, attack_age) * (1.0 - smoothstep(.48, .85, attack_age))
			var anchor := lake_feet + Vector2(-33, -1)
			var end := Vector2(shield.x, floor_y)
			Tentacle.draw(self, anchor, anchor.lerp(end, reach), 17.0 * reach,
				-21.0, 24.0 * reach, reach, (end.y - shield.y) * reach)
		Place.LIBRARY:
			_draw_spider(enemy_feet, shield, hit_age)
		Place.CELLAR:
			var guard_tip: Vector2 = KNIGHT_SHIELD[Sprites.Pose.SWING]
			impact = Vector2(float(scene["knight_x"]) - 4.0, floor_y) + (guard_tip - Sprites.FEET) * hero_scale
			_draw_putanik(enemy_feet, impact, hit_age)
		Place.RUINS:
			var guard_tip: Vector2 = KNIGHT_SHIELD[Sprites.Pose.SWING]
			impact = Vector2(float(scene["knight_x"]) - 4.0, floor_y) + (guard_tip - Sprites.FEET) * hero_scale
			_draw_slovozhor(enemy_feet, impact, hit_age)
		_:
			var enemy_frames: SpriteFrames = scene["enemy"]
			var attacking := attack_age >= 0.0
			var frame := _attack_frame(enemy_frames, attack_age) if attacking else 0
			var enemy := enemy_frames.get_frame_texture(&"attack" if attacking else &"idle", frame)
			var breath := sin(elapsed * 4.1)
			var enemy_scale := Vector2(1.0 - breath * .012, 1.0 + breath * .014)
			_draw_fighter(enemy, enemy_feet, enemy_scale, .64 if attacking and frame == 1 else .50, Color.WHITE)
			_draw_lash(enemy_feet + Vector2(scene["strike_origin"]), shield, floor_y, attack_age)
	_draw_knight(hero_feet, hero_scale, hero_frame)
	if place == Place.CELLAR:
		if hit_age >= 0.0 and hit_age < .32:
			Magic.shield_impact(self, impact, hit_age)
	else:
		_draw_sparks(shield, hit_age, Slovozhor.ENERGY if place == Place.RUINS else Color("#bc6fe6"))
	draw_set_transform(Vector2.ZERO)
	draw_rect(bounds, Color(0, 0, 0, smoothstep(FADE_START, BLACK_TIME, elapsed)))


func _attack_frame(frames: SpriteFrames, age: float) -> int:
	var last := frames.get_frame_count(&"attack") - 1
	for index: int in range(last):
		age -= frames.get_frame_duration(&"attack", index) / frames.get_animation_speed(&"attack")
		if age < 0.0:
			return index
	return last


func _contact_time() -> float:
	match place:
		Place.CELLAR:
			return PUTANIK_CONTACT
		Place.RUINS:
			return SLOVOZHOR_CONTACT
	return CONTACT_TIME


func _knight_frame() -> int:
	var contact := _contact_time()
	if elapsed < contact - BRACE_LEAD:
		return Sprites.Pose.IDLE
	if elapsed < contact - .03:
		return Sprites.Pose.WINDUP
	if elapsed < contact + .24:
		return Sprites.Pose.SWING
	return Sprites.Pose.RECOVERY


func _draw_knight(feet: Vector2, visual_scale: float, frame: int) -> void:
	var source := Sprites.region(frame)
	var destination := Sprites.destination(feet, Vector2.ONE * visual_scale)
	var reflection := destination
	reflection.position.y = feet.y + 1.0 + (Sprites.TILE.y - Sprites.FEET.y) * visual_scale * .24
	reflection.size.y *= -.24
	draw_texture_rect_region(KNIGHT, reflection, source, Color(.56, .69, .92, .23 if place == Place.LAKE else .12))
	draw_texture_rect_region(KNIGHT, destination, source)


func _draw_spider(feet: Vector2, shield: Vector2, age: float) -> void:
	var frame := SpiderMotion.attack_index(age)
	var pose := SpiderMotion.pose(frame)
	var animation := &"idle" if pose == Sprites.Pose.IDLE else &"attack"
	var texture := SPIDER.get_frame_texture(animation, maxi(0, pose - 1))
	var mouth := SpiderMotion.draw_profile(self, texture, feet, frame, elapsed)
	if age < -.14 or age > .29:
		return
	var t := smoothstep(-.12, 0.0, age)
	var dissipate := 1.0 - smoothstep(.07, .29, age)
	var point := mouth.lerp(shield, t)
	if t > 0.0:
		var ground := Vector2(point.x + 3, feet.y + 7)
		AttackShadows.trail(self, PackedVector2Array([Vector2(mouth.x, feet.y + 7), ground]), Vector2.ZERO, 2.4, dissipate * .38)
		AttackShadows.shadow(self, ground, lerpf(5.0, 17.0, t), dissipate * .58)
	Silk.strand(self, mouth, point, elapsed, dissipate)
	Silk.net(self, point, mouth.direction_to(shield), lerpf(7.0, 24.0, t), elapsed, dissipate)


func _draw_putanik(feet: Vector2, shield: Vector2, age: float) -> void:
	var pose := Sprites.Pose.IDLE
	if elapsed >= IDLE_TIME and age < -PUTANIK_FLIGHT:
		pose = Sprites.Pose.WINDUP
	elif age >= -PUTANIK_FLIGHT and age < .29:
		pose = Sprites.Pose.SWING
	elif age >= .29:
		pose = Sprites.Pose.RECOVERY
	var texture: Texture2D = PUTANIK[pose]
	var breath := 1.0 + sin(elapsed * 4.1) * .016
	var visual_scale := Vector2(.96, breath * .96)
	var staff_tip: Vector2 = PUTANIK_STAFF[pose]
	var sprite_size := (texture.get_size() * visual_scale).round()
	var anchor: float = PUTANIK_ANCHORS[pose]
	var top := (feet - Vector2(sprite_size.x * anchor, sprite_size.y)).round()
	var staff := top + staff_tip * sprite_size / texture.get_size()
	_draw_fighter(texture, feet, visual_scale, anchor, Color.WHITE)
	if pose == Sprites.Pose.WINDUP:
		Magic.charge(self, staff, elapsed, smoothstep(IDLE_TIME, PUTANIK_CONTACT - PUTANIK_FLIGHT, elapsed))
	elif pose == Sprites.Pose.SWING and age < 0.0:
		var flight := inverse_lerp(-PUTANIK_FLIGHT, 0.0, age)
		var axis := staff.direction_to(shield)
		var point := staff.lerp(shield - axis * 9.0, flight)
		AttackShadows.shadow(self, Vector2(point.x + 3, feet.y + 7), 10.0)
		if flight < .63:
			Magic.release(self, staff, axis, 8.0, flight / .63)
		Magic.bolt(self, point, axis, 9.0, elapsed, lerpf(17.0, 48.0, smoothstep(0.0, .48, flight)))


func _draw_slovozhor(feet: Vector2, shield: Vector2, age: float) -> void:
	var pose := Sprites.Pose.IDLE
	var energy := 0.0
	if elapsed >= IDLE_TIME and age < -SLOVOZHOR_FLIGHT:
		pose = Sprites.Pose.WINDUP
		energy = smoothstep(IDLE_TIME, SLOVOZHOR_CONTACT - SLOVOZHOR_FLIGHT, elapsed)
	elif age >= -SLOVOZHOR_FLIGHT and age < .16:
		pose = Sprites.Pose.SWING
		energy = 1.0 - smoothstep(-SLOVOZHOR_FLIGHT, .16, age)
	var chest := Slovozhor.profile(self, feet, pose, elapsed, energy)
	if pose == Sprites.Pose.SWING and age < 0.0:
		var axis := chest.direction_to(shield)
		var flight := inverse_lerp(-SLOVOZHOR_FLIGHT, 0.0, age)
		var projectile := chest.lerp(shield - axis * 7.0, flight)
		AttackShadows.shadow(self, Vector2(projectile.x + 4.0, feet.y + 9.0), 11.0)
		if flight < .70:
			Slovozhor.discharge(self, chest, axis, flight / .70)
		Slovozhor.bolt(self, projectile, axis, 11.0, elapsed)


func _draw_fighter(texture: Texture2D, feet: Vector2, visual_scale: Vector2, anchor: float, tint: Color) -> void:
	var extent := (texture.get_size() * visual_scale).round()
	var top := (feet - Vector2(extent.x * anchor, extent.y)).round()
	var reflection := Rect2(Vector2(top.x, feet.y + 1.0), Vector2(extent.x, -extent.y * .24))
	if place != Place.LIBRARY and place != Place.CELLAR:
		draw_texture_rect(texture, reflection, false, Color(0.56, 0.69, 0.92, .23 if place == Place.LAKE else .12))
	draw_texture_rect(texture, Rect2(top, extent), false, tint)


func _draw_lash(claw: Vector2, shield: Vector2, floor_y: float, attack_age: float) -> void:
	if attack_age < .24 or attack_age >= .66:
		return
	var extent := smoothstep(.24, .43, attack_age) * (1.0 - smoothstep(.49, .66, attack_age))
	var tip := claw.lerp(shield, extent)
	var curve := PackedVector2Array()
	var ridge := PackedVector2Array()
	var ground := PackedVector2Array()
	for index: int in range(13):
		var fraction := index / 12.0
		var point := (claw.lerp(tip, fraction) - Vector2(0, sin(fraction * PI) * 13.0)).round()
		curve.append(point)
		ridge.append(point - Vector2(0, 3))
		ground.append(Vector2(point.x + 3, floor_y + 3 + (point.y - tip.y) * .16))
	if extent > .03:
		AttackShadows.trail(self, ground, Vector2.ZERO, 5.0, .54 * extent)
	draw_polyline(curve, Color("#21122f"), 10)
	draw_polyline(curve, Color("#532569"), 6)
	draw_polyline(ridge, Color("#bc6fe6"), 2)


func _draw_sparks(shield: Vector2, hit_age: float, accent: Color) -> void:
	if hit_age < 0.0 or hit_age >= .32:
		return
	var progress := hit_age / .32
	for index: int in range(12):
		var direction := Vector2.from_angle(index * 2.4)
		var tip := (shield + direction * progress * (17.0 + index * 2.0) + Vector2(0, 12.0 * progress * progress)).round()
		var spark := Color("#ffe4a8") if index % 3 != 0 else accent
		spark.a = 1.0 - progress
		draw_line(tip - direction * (5.0 - progress * 3.0), tip, spark, 2.0)
