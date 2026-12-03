extends Control

const SCENE := preload("res://assets/battle_lab/backdrops/tavern.webp")
const KNIGHT := preload("res://assets/battle_lab/fighters/knight/frames.tres")
const BLOT := preload("res://assets/battle_lab/fighters/blot/frames.tres")
const BossArt := preload("res://scripts/battle_lab/lab_boss_art.gd")
const AttackShadows := preload("res://scripts/battle_lab/lab_attack_shadows.gd")
const GOLD := Color("#ffd487")
const RELEASE_POSE_SECONDS := .20
const RECOVERY_POSE_SECONDS := .44

var enemy_tint := Color.WHITE
var clock := 0.0
var animation := ""
var progress := 0.0
var powered := false
var defense_time := 0.0
var boss_art: BossArt
var _warning_deadline := -1.0
var _release_time := -1.0
var _impact_at := .60


func _process(delta: float) -> void:
	if is_visible_in_tree():
		clock += delta
		queue_redraw()


func set_animation(kind: String, fraction: float, is_powered := false, impact_at := .60) -> void:
	if animation != kind:
		defense_time = 0.0
		_warning_deadline = -1.0
		_release_time = -1.0
	animation = kind
	progress = clampf(fraction, 0.0, 1.0)
	powered = is_powered
	_impact_at = clampf(impact_at, .01, .99)
	queue_redraw()


func warn_volley(fire_at: float) -> void:
	_warning_deadline = maxf(_warning_deadline, fire_at)


func fire_volley(at: float) -> void:
	_release_time = at


func impact_fraction() -> float:
	return _impact_at


func defense_motion() -> Vector2:
	if animation != "defense":
		return Vector2.ZERO
	var lead := _warning_deadline - defense_time
	var charge := 1.0 - smoothstep(.0, .66, lead) if lead > 0.0 else 0.0
	var age := defense_time - _release_time
	var lunge := sin(clampf(age / RELEASE_POSE_SECONDS, 0.0, 1.0) * PI) if _release_time >= 0.0 else 0.0
	return Vector2(charge * (1.0 - lunge), lunge)


func enemy_pose() -> StringName:
	match animation:
		"notice":
			return &"windup"
		"defense":
			var age := defense_time - _release_time
			if _release_time >= 0.0 and age < RELEASE_POSE_SECONDS:
				return &"swing"
			if defense_time < _warning_deadline:
				return &"windup"
			if _release_time >= 0.0 and age < RECOVERY_POSE_SECONDS:
				return &"recovery"
		"strike":
			if progress >= _impact_at:
				return &"hit"
		"victory":
			return &"down"
	return &"idle"


func _draw() -> void:
	draw_texture_rect_region(SCENE, Rect2(Vector2.ZERO, size), Rect2(0, 39, 480, 128))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.06, 0.13, .22))
	var enemy_at := Vector2(size.x * .50, size.y - 5)
	var pose := enemy_pose()
	var tint := enemy_tint
	var breath := 1.0 + .035 * sin(clock * 5.2)
	if animation == "victory":
		tint.a = 1.0 - progress
	_draw_pose(BLOT.get_frame_texture(pose, 0), enemy_at, size.y * .76 * breath, tint)
	if animation == "strike":
		_draw_strike(enemy_at)
	elif animation == "defense" and pose == &"swing":
		_draw_ink_spray(enemy_at)
	elif animation == "victory":
		_sparks(enemy_at + Vector2(0, -40.0), progress, GOLD)
	if animation == "notice":
		var wipe := sin(progress * PI) * size.x * .64
		draw_rect(Rect2(0, 0, wipe, size.y), Color("#100c1e"))
		draw_rect(Rect2(size.x - wipe, 0, wipe, size.y), Color("#100c1e"))


func _draw_ink_spray(feet: Vector2) -> void:
	var phase := clampf((defense_time - _release_time) / RELEASE_POSE_SECONDS, 0.0, 1.0)
	var mouth := feet + Vector2(-size.y * .22, -size.y * .35)
	for index: int in range(7):
		var fan := (index - 3) * .19
		var point := mouth + Vector2(fan * 78, 64.0) * phase + Vector2(index % 3 * 3, 0)
		var pigment := Color("#c38bf1") if index % 2 == 0 else Color("#642b98")
		pigment.a = 1.0 - phase
		AttackShadows.shadow(self, Vector2(point.x + 2, feet.y + 2), 3.0, pigment.a * .43)
		draw_rect(Rect2(point.round(), Vector2.ONE * (4 if index % 3 else 6)), pigment)


func _draw_strike(enemy_at: Vector2) -> void:
	var knight_at := Vector2(size.x * (.13 + smoothstep(.16, .60, progress) * .19), size.y - 5)
	var pose := &"windup" if progress < .39 else (&"swing" if progress < .74 else &"recovery")
	_draw_pose(KNIGHT.get_frame_texture(pose, 0), knight_at, size.y * .78, Color.WHITE)
	var blade := knight_at + Vector2(size.y * .20, -size.y * .35)
	if progress < .46:
		var start := Vector2(size.x * .50, size.y)
		var end := blade
		for particle: int in range(9):
			var t := fposmod(progress * 2.4 + particle * .08, 1.0)
			var point := start.lerp(end, t) + Vector2(0, -10 * sin(t * PI))
			draw_rect(Rect2(point.round(), Vector2(3, 3)), GOLD)
	if progress >= .34 and progress <= .79:
		var pace := smoothstep(.34, .71, progress)
		var arc := blade.lerp(enemy_at + Vector2(0, -size.y * .35), pace)
		AttackShadows.shadow(self, Vector2(arc.x + 2, enemy_at.y + 2), 9.0 if powered else 6.0)
		draw_arc(arc, 13 if powered else 9, -1.32, 1.4, 17, GOLD, 5 if powered else 3)
	if progress >= _impact_at:
		_sparks(enemy_at + Vector2(0, -size.y * .38), (progress - _impact_at) / (1.0 - _impact_at), GOLD)


func _draw_pose(texture: Texture2D, feet: Vector2, height: float, tint: Color) -> void:
	var dimensions := texture.get_size() * height / BLOT.get_frame_texture(&"idle", 0).get_height()
	draw_texture_rect(texture, Rect2((feet - Vector2(dimensions.x * .5, dimensions.y)).round(), dimensions.round()), false, tint)


func _sparks(origin: Vector2, phase: float, tint: Color) -> void:
	for index: int in range(17):
		var radius := phase * (18 + index * 2.4)
		var point := origin + Vector2.from_angle(index * 2.4) * radius
		var color := tint if index % 2 == 0 else Color("#a659e1")
		color.a = 1.0 - phase
		draw_rect(Rect2(point.round(), Vector2.ONE * (2 if index % 3 else 4)), color)
