extends "res://scripts/battle_lab/webweaver_arena.gd"

const Hall := preload("res://scripts/experiments/library_diorama/library_hall.gd")
const Frames := preload("res://scripts/experiments/diorama/knight_frames.gd")
const KnightMaterial := preload("res://scripts/experiments/knight_lighting/knight_material.gd")
const SPIDER_IDLE := preload("res://assets/battle_lab/fighters/spider/library_idle.png")
const SPIDER_ATTACK := preload("res://assets/battle_lab/fighters/spider/library_attack.png")
const Stage := preload("res://scripts/experiments/library_diorama/library_view.gd")
const KNIGHT_PIXEL := Stage.KNIGHT_PIXEL
const SPIDER_PIXEL := .049
const SPIDER_TILE := 128
const SPIDER_COLUMNS := 5
const SPIDER_FRAMES := 25
const SPIDER_IDLE_FPS := 12.0
const SPIDER_IDLE_FEET := 115.0
const ATTACK_RELEASE_FRAME := 5
# The attack sheet has smaller poses and a slightly different baseline in each frame.
const ATTACK_PIXEL := SPIDER_PIXEL * 1.16
const ATTACK_FEET := [108, 108, 108, 108, 107, 105, 105, 105, 105, 104, 105, 105, 105,
	105, 104, 105, 105, 105, 105, 106, 108, 108, 108, 108, 108]
const DEMO_RELEASE := .73

var _stage := Stage.new()
var camera := _stage.camera
var hall := Hall.new()
var opening_time := INF
var _ground := _stage._ground
var _air := _stage._air
var _spider := Sprite3D.new()
var _spider_frame := AtlasTexture.new()
var _spider_foot_offset := SPIDER_IDLE_FEET - SPIDER_TILE * .5
var _spider_contact: MeshInstance3D


func _ready() -> void:
	_stage.attach(self, hall, _paint_ground, _paint_air)
	_spider_frame.atlas = SPIDER_IDLE
	_spider_frame.region = _spider_region(0)
	_spider_frame.filter_clip = true
	_stage.setup_sprite(_spider, _spider_frame, SPIDER_PIXEL)
	_spider.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_spider_contact = _stage.make_contact_shadow(Vector2(4.6, 2.8), .47)


func reset_view(config: Dictionary) -> void:
	super.reset_view(config)
	_stage.reset(bounds)
	opening_time = INF


func render_opening_frame() -> void:
	_sync_visuals(0.0)
	_stage.set_opening_render(true)


func finish_opening_render() -> void:
	_stage.set_opening_render(false)


func face_enemy() -> void:
	walk = Vector2.ZERO
	_stage.face_enemy()


func apply_view_settings(values: Dictionary) -> float:
	_stage.apply_view(values)
	return apply_camera_pose(values)


func apply_camera_pose(values: Dictionary) -> float:
	return _stage.apply_camera_pose(values, knight.radius, _enemy_feet())


func _world_at(point: Vector2) -> Vector3:
	return _stage.to_world(point)


func _process(delta: float) -> void:
	super._process(delta)
	scale = Vector2.ONE
	if is_visible_in_tree() and not settings.is_empty():
		_sync_visuals(delta)


func _draw() -> void:
	pass


func _visual_age() -> float:
	return opening_time - DEMO_RELEASE if is_finite(opening_time) else _visual_cast(_next_attack())[0]


func _sync_visuals(delta: float) -> void:
	var enemy := _world_at(_enemy_feet())
	var age := _visual_age()
	var alpha := 1.0 - smoothstep(.52, .96, defeat_progress)
	_animate_spider(enemy, age, alpha)
	_stage.animate_knight(delta, _world_at(knight.position), enemy, walk, spell_progress, hurt, knight.invulnerability)
	var release_light := 1.0 - smoothstep(.0, .35, age) if age >= 0.0 else 0.0
	hall.animate(_clock, enemy, alpha, release_light)
	_ground.queue_redraw()
	_air.queue_redraw()


func _animate_spider(enemy: Vector3, age: float, alpha: float) -> void:
	# Keep the last rendered pose through the collapse, including its atlas and foot anchor.
	if defeat_progress <= 0.0:
		_set_spider_pose(age)
	var collapse := smoothstep(.09, .79, defeat_progress)
	var buckle := smoothstep(.0, .13, defeat_progress) * (1.0 - smoothstep(.13, .32, defeat_progress))
	var proportions := Vector2(1.0 + collapse * .13, 1.0 - collapse * .87 - buckle * .08)
	var pixel := _spider.pixel_size
	_spider.scale = Vector3(proportions.x, proportions.y, 1.0)
	_spider.position = enemy + Vector3.UP * _spider_foot_offset * pixel * proportions.y
	var shade := Color.WHITE.lerp(Color("#ffd8ad"), flare * .60).lerp(Color("#796091"), collapse * .59)
	_spider.modulate = Color(shade, alpha)
	var floor := hall.floor_material
	var frame_size := _spider_frame.region.size
	floor.set_shader_parameter("spider_art", _spider_frame.atlas)
	floor.set_shader_parameter("spider_cell", KnightMaterial.frame_rect(_spider_frame))
	floor.set_shader_parameter("spider_feet", enemy)
	floor.set_shader_parameter("spider_extent", frame_size * pixel * proportions)
	floor.set_shader_parameter("spider_anchor", Vector2(.5, .5 + _spider_foot_offset / frame_size.y))
	floor.set_shader_parameter("spider_shadow_strength", alpha * .90)
	_spider_contact.position = enemy + Vector3.UP * .014
	_spider_contact.visible = alpha > .075


func _set_spider_pose(age: float) -> void:
	var atlas: Texture2D = SPIDER_IDLE
	var frame := int(_clock * SPIDER_IDLE_FPS) % SPIDER_FRAMES
	_spider_foot_offset = SPIDER_IDLE_FEET - SPIDER_TILE * .5
	var pixel := SPIDER_PIXEL
	if age >= -Motion.WINDUP and age < Motion.RECOVERY:
		atlas = SPIDER_ATTACK
		if age < 0.0:
			frame = int(inverse_lerp(-Motion.WINDUP, 0.0, age) * ATTACK_RELEASE_FRAME)
		else:
			frame = ATTACK_RELEASE_FRAME + int(age / Motion.RECOVERY * (SPIDER_FRAMES - ATTACK_RELEASE_FRAME))
		frame = mini(frame, SPIDER_FRAMES - 1)
		_spider_foot_offset = ATTACK_FEET[frame] - SPIDER_TILE * .5
		pixel = ATTACK_PIXEL
	if _spider_frame.atlas != atlas:
		_spider_frame.atlas = atlas
	var region := _spider_region(frame)
	if _spider_frame.region != region:
		_spider_frame.region = region
	_spider.pixel_size = pixel


func _spider_region(frame: int) -> Rect2:
	@warning_ignore("integer_division")
	return Rect2(frame % SPIDER_COLUMNS * SPIDER_TILE, frame / SPIDER_COLUMNS * SPIDER_TILE,
		SPIDER_TILE, SPIDER_TILE)


func _paint_ground() -> void:
	if settings.is_empty():
		return
	_paint_floor_hazards(_ground)
	for cue: Dictionary in cues:
		if cue.get("announced", false):
			_paint_web_cue(_ground, cue)
	if defeat_progress > .25:
		InkCollapse.pool(_ground, _enemy_feet(), 182.0, smoothstep(.30, .95, defeat_progress), Color("#9066bc"))


func _paint_air() -> void:
	if settings.is_empty():
		return
	for bullet: Dictionary in bullets:
		var point: Vector2 = bullet["position"]
		var velocity: Vector2 = bullet["velocity"]
		var screen := _project(point, .27)
		var heading := screen.direction_to(_project(point + velocity.normalized() * 12.0, .27))
		Silk.strand(_air, screen - heading * 24.0, screen, _clock, .84, 1.1)
		Silk.net(_air, screen, heading, float(bullet["radius"]) * .86, _clock, .95)
	var cast := _visual_cast(_next_attack())
	if is_finite(opening_time):
		cast = [opening_time - DEMO_RELEASE, .30, knight.position]
	_paint_web_cast(cast[0], cast[1], cast[2])
	if spell_progress >= 0.0:
		var foot := _world_at(knight.position)
		var tip := _project_world(Frames.blade_tip(camera, foot, KNIGHT_PIXEL, spell_progress))
		var from := _project_world(Frames.blade_tip(camera, foot, KNIGHT_PIXEL, Frames.RELEASE))
		_paint_spell(_air, from, _project(_enemy_feet(), 1.16), tip,
			_project(knight.position, 0.0), _project(_enemy_feet(), 0.0))


func _paint_web_cast(age: float, flight: float, target: Vector2) -> void:
	if age < -.14 or age >= maxf(.30, flight + .10):
		return
	var feet := _enemy_feet()
	var mouth := _project(feet, .95)
	var strength := smoothstep(-.14, 0.0, age) * (1.0 - smoothstep(.11, .30, age))
	Silk.net(_air, mouth, Vector2.DOWN, 7.0 + strength * 9.0, _clock, strength)
	if age < 0.0 or flight <= 0.0:
		return
	var progress := clampf(age / flight, 0.0, 1.0)
	var height := lerpf(.95, .10, progress) + .62 * sin(progress * PI)
	var head := _project(feet.lerp(target, progress), height)
	var fade := 1.0 - smoothstep(flight, flight + .10, age)
	Silk.strand(_air, mouth, head, age, fade, 1.4)
	Silk.net(_air, head, mouth.direction_to(_project(target, .10)), 9.0 + progress * 8.0, _clock, fade)


func _project(point: Vector2, height: float) -> Vector2:
	return _stage._project(point, height)


func _project_world(point: Vector3) -> Vector2:
	return _stage._project_world(point)
