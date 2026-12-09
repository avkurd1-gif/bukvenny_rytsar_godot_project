extends Node3D

signal tavern_reached
signal exit_reached
signal lab_requested
signal fullscreen_requested

const Player := preload("res://scripts/exploration_walk/brod_walk_player.gd")
const KnightMaterial := preload("res://scripts/experiments/knight_lighting/knight_material.gd")
const HUD := preload("res://scripts/exploration_3d/brod_3d_hud.gd")
const CameraLab := preload("res://scripts/experiments/klyaksa_diorama/camera_lab.gd")
const KNIGHT_SHADOW := preload("res://scripts/exploration_walk/brod_knight_shadow.gdshader")
const COLD_KNIGHT := Color(.96, .91, .79)
const WARM_KNIGHT := Color(1.0, .68, .63)
const WATER := preload("res://scripts/exploration_walk/brod_walk_water.gdshader")
const LAYOUT := "res://assets/exploration/brod_walk_v12/layout.json"
const START := Vector3(0, 0, 13.7)
const TAVERN := Vector3(-2.68, 0, -5.3)
const EXIT_Z := -20.5
const TAVERN_PROMPT := "К таверне   [E]"
const INTRO_HINT := "WASD / стрелки или экранные кнопки · E у таверны · Esc — пауза"

@export_range(18.0, 45.0) var camera_pitch := 27.0
@export_range(65.0, 105.0) var camera_yaw := 90.0
@export_range(16.0, 38.0) var camera_fov := 19.0
@export_range(23.0, 46.0) var camera_distance := 31.0
var open_camera_first := false
var after_tavern := false
var arena_preview := false

@onready var hero: Player = $Knight
@onready var camera: Camera3D = $Camera
@onready var hud: HUD = $Interface
@onready var moon: DirectionalLight3D = $Moon
@onready var lantern: OmniLight3D = $TavernLantern
@onready var atmosphere: ShaderMaterial = $Camera/DepthAtmosphere.material_override
@onready var grade: ShaderMaterial = $Weather/Grade.material
@onready var reflection_view: SubViewport = $Reflection
@onready var reflection_camera: Camera3D = $Reflection/Camera
var _action: Control
var _camera_lab: CameraLab
var _hero_shadow: ShaderMaterial

var near_tavern := false
var near_exit := false
var transitioning := false
var _target := Vector3.ZERO
var _waters: Array[Dictionary] = []
var _clock := 0.0


func _ready() -> void:
	_prepare_village()
	_prepare_reflection()
	atmosphere.set_shader_parameter("lantern_position", lantern.global_position)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	for entry: Array in layout["puddles"]:
		_make_puddle(entry)
	if arena_preview:
		hud.hide()
		hud.process_mode = Node.PROCESS_MODE_DISABLED
		set_process(false)
		set_physics_process(false)
		reflection_view.size = Vector2i(448, 252)
		return
	if hero.uses_simplified_art:
		_prepare_knight_lighting()
	else:
		hero.enable_painted_material()
	for wall: Array in layout["obstacles"]:
		_wall(Vector2(wall[0], wall[1]), Vector2(wall[2], wall[3]), $Collisions)
	_wall(Vector2(-5.60, -2.5), Vector2(.5, 44.0), $Collisions)
	_wall(Vector2(5.60, -2.5), Vector2(.5, 44.0), $Collisions)
	_wall(Vector2(0.0, -24.50), Vector2(11.0, .5), $Collisions)
	_wall(Vector2(0.0, 19.50), Vector2(11.0, .5), $Collisions)
	hero.stepped.connect(_footstep)
	hud.action_pressed.connect(_open_tavern)
	hud.pause_pressed.connect(_toggle_pause)
	hud.restart_pressed.connect(_restart_walk)
	_action = hud.targets[&"action"]
	_action.hide()
	hud.show_notice(INTRO_HINT, 6.0)
	$TavernDoor.body_entered.connect(_entered_door)
	$TavernDoor.body_exited.connect(_left_door)
	hero.position = TAVERN if after_tavern else START
	if after_tavern:
		_make_exit_trigger()
		hud.set_goal("Пройди к выходу из Тихого Брода")
	var back := Button.new()
	back.text = "В лабораторию"
	back.custom_minimum_size.y = 44
	back.pressed.connect(lab_requested.emit)
	hud.retry_button.get_parent().add_child(back)
	var fullscreen := Button.new()
	fullscreen.text = "Полный экран"
	fullscreen.custom_minimum_size.y = 44
	fullscreen.pressed.connect(fullscreen_requested.emit)
	hud.retry_button.get_parent().add_child(fullscreen)
	var camera_settings := Button.new()
	camera_settings.text = "Камера и изображение"
	camera_settings.custom_minimum_size.y = 44
	camera_settings.pressed.connect(_open_camera)
	hud.retry_button.get_parent().add_child(camera_settings)
	_build_camera_lab()
	_size_cameras()
	get_viewport().size_changed.connect(_size_cameras)
	_follow(1.0)
	if open_camera_first:
		_open_camera()


func _build_camera_lab() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 3
	add_child(overlay)
	_camera_lab = CameraLab.new()
	_camera_lab.is_walk = true
	_camera_lab.walk_camera_defaults = {"pitch": camera_pitch, "yaw": camera_yaw,
		"distance": camera_distance, "fov": camera_fov}
	_camera_lab.changed.connect(_apply_view_settings)
	_camera_lab.accepted.connect(_close_camera)
	_camera_lab.cancelled.connect(_cancel_camera)
	_camera_lab.left_lab.connect(_leave_camera)
	overlay.add_child(_camera_lab)
	_camera_lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _open_camera() -> void:
	hero.stop()
	get_tree().paused = true
	hud.show_menu(false, false)
	hud.hide()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	_camera_lab.open("Начать прогулку" if open_camera_first else "Продолжить прогулку", true)


func _close_camera() -> void:
	_camera_lab.persist()
	_camera_lab.hide()
	open_camera_first = false
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	hud.show()
	get_tree().paused = false


func _cancel_camera() -> void:
	if open_camera_first:
		_leave_camera()
	else:
		_close_camera()


func _leave_camera() -> void:
	_camera_lab.persist()
	lab_requested.emit()


func _apply_view_settings(settings: Dictionary) -> void:
	camera_pitch = settings["pitch"]
	camera_yaw = settings["yaw"]
	camera_distance = settings["distance"]
	camera_fov = settings["fov"]
	atmosphere.set_shader_parameter("fog_density", settings["fog"] * .01)
	grade.set_shader_parameter("brightness", settings["brightness"] * .01)
	grade.set_shader_parameter("saturation", settings["saturation"] * .01)
	_size_cameras()
	_follow(0.0)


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
	align_water_reflection(_target)
	if _hero_shadow != null:
		_update_knight_lighting(pos)
	elif hero.painted_material != null:
		_update_painted_knight(pos)


func _prepare_knight_lighting() -> void:
	# Keep the sole line on the billboard origin even when the camera tilts.
	hero.visual.position.y = .028
	hero.visual.offset.y = 28.0
	hero.visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ground := PlaneMesh.new()
	ground.size = Vector2(2.0, 2.0)
	_hero_shadow = ShaderMaterial.new()
	_hero_shadow.shader = KNIGHT_SHADOW
	_hero_shadow.render_priority = 2
	var shadow := MeshInstance3D.new()
	shadow.mesh = ground
	shadow.position.y = .037
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.material_override = _hero_shadow
	hero.add_child(shadow)


func _update_knight_lighting(feet: Vector3) -> void:
	var from_lantern := feet + Vector3.UP * .72 - lantern.global_position
	var warmth := 1.0 - smoothstep(1.8, 6.8, from_lantern.length())
	hero.visual.modulate = COLD_KNIGHT.lerp(WARM_KNIGHT, warmth)
	var moon_ray := -moon.global_basis.z
	var moon_ground := Vector2(moon_ray.x, moon_ray.z).normalized()
	var lantern_ground := Vector2(from_lantern.x, from_lantern.z).normalized()
	var away := moon_ground.lerp(lantern_ground, warmth * .85)
	_hero_shadow.set_shader_parameter("direction", away.normalized())


func _update_painted_knight(feet: Vector3) -> void:
	var to_lantern := lantern.global_position - feet - Vector3.UP * .72
	var warmth := 1.0 - smoothstep(1.8, 6.8, to_lantern.length())
	var lantern_key := camera.global_basis.inverse() * to_lantern.normalized()
	lantern_key.z = absf(lantern_key.z) + .38
	var direction := KnightMaterial.DEFAULT_DIRECTION.lerp(lantern_key.normalized(), warmth * .72).normalized()
	hero.painted_material.set_shader_parameter("key_direction", direction)
	hero.painted_material.set_shader_parameter("lantern_warmth", warmth)


func align_water_reflection(target: Vector3) -> void:
	var mirror := Vector3(1, -1, 1)
	reflection_camera.fov = camera.fov
	reflection_camera.look_at_from_position(camera.global_position * mirror, target * mirror, -camera.global_basis.y * mirror)


func _size_cameras() -> void:
	if not is_inside_tree():
		return
	var size := get_viewport().get_visible_rect().size
	var ratio := size.x / maxf(size.y, 1.0)
	var fov := maxf(camera_fov, rad_to_deg(2.0 * atan(tan(deg_to_rad(camera_fov * .5)) * .62 / ratio)))
	camera.fov = fov
	reflection_camera.fov = fov
	_camera_lab.show_fitted_fov(fov)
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
	if body != hero or after_tavern:
		return
	near_tavern = true
	_action.show()
	hud.set_action(TAVERN_PROMPT)
	hud.set_goal("Подойди к вывеске «Т_ВЕРНА»")


func _left_door(body: Node3D) -> void:
	if body != hero or after_tavern:
		return
	near_tavern = false
	_action.hide()
	hud.set_goal("Иди по улице к фонарю таверны")


func _open_tavern() -> void:
	if transitioning or get_tree().paused or not (near_tavern or near_exit):
		return
	transitioning = true
	hero.stop()
	if after_tavern:
		exit_reached.emit()
	else:
		tavern_reached.emit()


func _make_exit_trigger() -> void:
	var zone := Area3D.new()
	zone.position = Vector3(0, .85, EXIT_Z)
	zone.collision_layer = 0
	zone.collision_mask = 2
	var box := BoxShape3D.new()
	box.size = Vector3(10.0, 2.0, 3.0)
	var trigger_shape := CollisionShape3D.new()
	trigger_shape.shape = box
	zone.add_child(trigger_shape)
	add_child(zone)
	zone.body_entered.connect(_mark_exit.bind(true))
	zone.body_exited.connect(_mark_exit.bind(false))


func _mark_exit(body: Node3D, nearby: bool) -> void:
	if body != hero:
		return
	near_exit = nearby
	_action.visible = nearby
	hud.set_action("Выйти из деревни   [E]" if nearby else "")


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
	hero.position = TAVERN if after_tavern else START
	hero.stop()
	near_tavern = false
	near_exit = false
	_action.hide()
	hud.set_goal("Пройди к выходу из Тихого Брода" if after_tavern else "Иди по улице к фонарю таверны")
	_follow(1.0)
