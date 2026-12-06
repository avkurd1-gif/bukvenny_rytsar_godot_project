extends Node3D

const Player := preload("res://scripts/exploration_walk/brod_walk_player.gd")
const HUD := preload("res://scripts/exploration_3d/brod_3d_hud.gd")
const WATER := preload("res://scripts/exploration_walk/brod_walk_water.gdshader")
const LAYOUT := "res://assets/exploration/brod_walk_v12/layout.json"
const START := Vector3(0, 0, 13.7)
const FORK_RETURN := Vector3(0, 0, 1.1)
const TAVERN_RETURN := Vector3(-1.75, 0, -5.5)
const TAVERN_PROMPT := "К таверне   [E]"
const INTRO_HINT := "WASD / стрелки или экранные кнопки · E у таверны · Esc — пауза"

@export_range(18.0, 45.0) var camera_pitch := 27.0
@export_range(65.0, 105.0) var camera_yaw := 90.0
@export_range(16.0, 38.0) var camera_fov := 19.0
@export_range(23.0, 46.0) var camera_distance := 31.0

@onready var hero: Player = $Knight
@onready var camera: Camera3D = $Camera
@onready var hud: HUD = $Interface
@onready var lantern: OmniLight3D = $TavernLantern
@onready var atmosphere: ShaderMaterial = $Camera/DepthAtmosphere.material_override
@onready var reflection_view: SubViewport = $Reflection
@onready var reflection_camera: Camera3D = $Reflection/Camera
var _action: Control

var near_tavern := false
var transitioning := false
var _target := Vector3.ZERO
var _waters: Array[Dictionary] = []
var _clock := 0.0


func _ready() -> void:
	_prepare_village()
	_prepare_reflection()
	atmosphere.set_shader_parameter("lantern_position", lantern.global_position)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	for wall: Array in layout["obstacles"]:
		_wall(Vector2(wall[0], wall[1]), Vector2(wall[2], wall[3]), $Collisions)
	_wall(Vector2(-5.60, -2.5), Vector2(.5, 44.0), $Collisions)
	_wall(Vector2(5.60, -2.5), Vector2(.5, 44.0), $Collisions)
	_wall(Vector2(0.0, -24.50), Vector2(11.0, .5), $Collisions)
	_wall(Vector2(0.0, 19.50), Vector2(11.0, .5), $Collisions)
	for entry: Array in layout["puddles"]:
		_make_puddle(entry)
	hero.stepped.connect(_footstep)
	hud.action_pressed.connect(_open_tavern)
	hud.pause_pressed.connect(_toggle_pause)
	hud.restart_pressed.connect(_restart_walk)
	_action = hud.targets[&"action"]
	_action.hide()
	hud.show_notice(INTRO_HINT, 6.0)
	$TavernDoor.body_entered.connect(_entered_door)
	$TavernDoor.body_exited.connect(_left_door)
	if GameState.get_brod_checkpoint() > GameState.BrodCheckpoint.TAVERN:
		GameState.start_brod_replay(GameState.BrodCheckpoint.ENTRANCE)
	GameState.save_brod_checkpoint(GameState.BrodCheckpoint.ENTRANCE)
	match GameState.get_brod_checkpoint():
		GameState.BrodCheckpoint.FORK:
			hero.position = FORK_RETURN
		GameState.BrodCheckpoint.TAVERN:
			hero.position = TAVERN_RETURN
		_:
			hero.position = START
	_size_cameras()
	get_viewport().size_changed.connect(_size_cameras)
	_follow(1.0)


func _physics_process(delta: float) -> void:
	if transitioning:
		return
	hero.walk(hud.axis(), camera, delta)


func _process(delta: float) -> void:
	_follow(1.0 - exp(-delta * 4.0))
	_clock += delta
	var flicker := 1.0 + .035 * sin(_clock * 7.4) + .018 * sin(_clock * 13.2)
	lantern.light_energy = 2.85 * flicker
	atmosphere.set_shader_parameter("lantern_strength", flicker)
	for puddle: Dictionary in _waters:
		var age: float = puddle["age"]
		if age < 1.0:
			age = minf(age + delta / .85, 1.0)
			puddle["age"] = age
			puddle["material"].set_shader_parameter("step_age", age)


func _follow(weight: float) -> void:
	var pos := hero.global_position
	_target = _target.lerp(Vector3(clampf(pos.x - 1.9, -6.8, 3.3), 1.2, clampf(pos.z, -23.4, 17.9)), weight)
	var yaw := deg_to_rad(camera_yaw)
	var pitch := deg_to_rad(camera_pitch)
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * camera_distance
	camera.look_at_from_position(_target + offset, _target)
	atmosphere.set_shader_parameter("focus_position", hero.global_position)
	var mirror := Vector3(1, -1, 1)
	reflection_camera.look_at_from_position(camera.global_position * mirror, _target * mirror, -camera.global_basis.y * mirror)


func _size_cameras() -> void:
	var size := get_viewport().get_visible_rect().size
	var ratio := size.x / maxf(size.y, 1.0)
	var fov := maxf(camera_fov, rad_to_deg(2.0 * atan(tan(deg_to_rad(camera_fov * .5)) * .62 / ratio)))
	camera.fov = fov
	reflection_camera.fov = fov
	atmosphere.set_shader_parameter("blur_scale", clampf(size.y / 720.0, .75, 1.25))
	var fitted := get_viewport().get_texture().get_size()
	var scale := minf(.5, 540.0 / maxf(fitted.x, fitted.y))
	reflection_view.size = (fitted * scale).max(Vector2.ONE * 64)


func _prepare_reflection() -> void:
	reflection_view.world_3d = get_world_3d()
	reflection_camera.current = true


func _prepare_village() -> void:
	($Village/Buildings as MeshInstance3D).layers = 3
	for node: Node in $Village.get_children():
		if node is MeshInstance3D:
			for surface: int in node.mesh.get_surface_count():
				var material := node.mesh.surface_get_material(surface) as StandardMaterial3D
				material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				material.vertex_color_is_srgb = true
	$StreetSign.rotation_degrees.y = 90.0


func _wall(at: Vector2, size: Vector2, parent: Node3D) -> void:
	var body := StaticBody3D.new()
	body.position = Vector3(at.x, .8, at.y)
	var geometry := BoxShape3D.new()
	geometry.size = Vector3(size.x, 1.6, size.y)
	var shape := CollisionShape3D.new()
	shape.shape = geometry
	body.add_child(shape)
	parent.add_child(body)


func _make_puddle(entry: Array) -> void:
	var center := Vector2(entry[0], entry[1])
	var size := Vector2(entry[2], entry[3])
	var puddle := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = size
	puddle.mesh = mesh
	puddle.position = Vector3(center.x, .026, center.y)
	puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = WATER
	material.set_shader_parameter("reflection_view", reflection_view.get_texture())
	material.set_shader_parameter("lantern_position", lantern.global_position)
	material.set_shader_parameter("ink", entry[4])
	material.set_shader_parameter("seed", _waters.size() * 2.39)
	puddle.material_override = material
	$Puddles.add_child(puddle)
	_waters.append({"center": center, "size": size, "material": material, "age": 1.0})


func _footstep(at: Vector3) -> void:
	var point := Vector2(at.x, at.z)
	for puddle: Dictionary in _waters:
		var uv: Vector2 = (point - puddle["center"]) / puddle["size"]
		var ellipse := uv * Vector2(128.0 / 56.0, 128.0 / 53.0)
		var angle := ellipse.angle()
		var boundary := 1.0 + .13 * sin(angle * 3.0) + .09 * cos(angle * 7.0) + .035 * sin(angle * 13.0)
		if ellipse.length() < boundary:
			puddle["age"] = 0.0
			puddle["material"].set_shader_parameter("step_age", 0.0)
			puddle["material"].set_shader_parameter("step_uv", uv + Vector2(.5, .5))
			return


func _entered_door(body: Node3D) -> void:
	if body != hero:
		return
	near_tavern = true
	_action.show()
	hud.set_action(TAVERN_PROMPT)
	hud.set_goal("Подойди к вывеске «Т_ВЕРНА»")
	GameState.save_brod_checkpoint(GameState.BrodCheckpoint.TAVERN)


func _left_door(body: Node3D) -> void:
	if body != hero:
		return
	near_tavern = false
	_action.hide()
	hud.set_goal("Иди по улице к фонарю таверны")


func _open_tavern() -> void:
	if not near_tavern or transitioning or get_tree().paused:
		return
	transitioning = true
	hero.stop()
	GameState.save_brod_checkpoint(GameState.BrodCheckpoint.TAVERN_COMIC)
	GameState.open_tikhiy_brod.call_deferred()


func _toggle_pause() -> void:
	if transitioning:
		return
	var paused := not get_tree().paused
	hero.stop()
	get_tree().paused = paused
	hud.show_menu(false, paused)


func _restart_walk() -> void:
	get_tree().paused = false
	hud.show_menu(false, false)
	hero.position = START
	hero.stop()
	near_tavern = false
	_action.hide()
	hud.set_goal("Иди по улице к фонарю таверны")
	_follow(1.0)
