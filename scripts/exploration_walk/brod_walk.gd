extends Node3D

signal tavern_reached
signal exit_reached
signal lab_requested
signal fullscreen_requested

const VillageKit := preload("res://scripts/exploration_walk/brod_village_kit.gd")
const FixedCamera := preload("res://scripts/exploration_walk/brod_walk_camera.gd")
const Player := preload("res://scripts/exploration_walk/brod_walk_player.gd")
const WalkArt := preload("res://scripts/experiments/forest/story_walk_art.gd")
const MiraFollower := preload("res://scripts/experiments/forest/mira_follow.gd")
const MiraMaterial := preload("res://scripts/experiments/forest/mira_material.gd")
const KnightMaterial := preload("res://scripts/experiments/knight_lighting/knight_material.gd")
const HUD := preload("res://scripts/exploration_3d/brod_3d_hud.gd")
const CameraLab := preload("res://scripts/experiments/klyaksa_diorama/camera_lab.gd")
const KNIGHT_SHADOW := preload("res://scripts/exploration_walk/brod_knight_shadow.gdshader")
const COLD_KNIGHT := Color(.96, .91, .79)
const WARM_KNIGHT := Color(1.0, .68, .63)
const WATER := preload("res://scripts/exploration_walk/brod_walk_water.gdshader")
const LAYOUT := "res://assets/exploration/brod_walk_v12/layout.json"
const START := Vector3(11.9, 0, 13.7)
const ENTRANCE_Z := 13.7
const STREET_EDGE := 5.6
const ENTRANCE_WIDTH := 3.9
const ENTRANCE_END := 14.0
const TAVERN := Vector3(-2.68, 0, -5.3)
const EXIT_Z := -20.5
const MIRA_OFFSET := Vector3(.72, 0, .91)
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
@onready var _lantern_energy: float = lantern.light_energy
@onready var atmosphere: ShaderMaterial = $Camera/DepthAtmosphere.material_override
@onready var grade: ShaderMaterial = $Weather/Grade.material
@onready var reflection_view: SubViewport = $Reflection
@onready var reflection_camera: Camera3D = $Reflection/Camera
var _camera_lab: CameraLab
var _hero_shadow: ShaderMaterial
var _mira: MiraFollower
var _mira_shade: ShaderMaterial
var _mira_exit_point := Vector3.INF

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
		if is_equal_approx(float(wall[0]), 6.7) and is_equal_approx(float(wall[1]), 12.8):
			continue
		_wall(Vector2(wall[0], wall[1]), Vector2(wall[2], wall[3]), $Collisions)
	_build_entrance()
	_add_street_lantern(Vector3(10.2, 0.0, ENTRANCE_Z + 1.77))
	_add_street_lantern(Vector3(-3.75, 0.0, 2.45))
	_add_entrance_tower()
	_wall(Vector2(0.0, -24.50), Vector2(11.0, .5), $Collisions)
	_wall(Vector2(0.0, 19.50), Vector2(11.0, .5), $Collisions)
	hero.stepped.connect(_footstep)
	hud.action_pressed.connect(_open_tavern)
	hud.pause_pressed.connect(_toggle_pause)
	hud.restart_pressed.connect(_restart_walk)
	if not after_tavern:
		hud.show_notice(INTRO_HINT, 6.0)
	$TavernDoor.body_entered.connect(_entered_door)
	$TavernDoor.body_exited.connect(_left_door)
	_spawn_knight()
	if after_tavern:
		_make_exit_trigger()
		hud.set_goal("Иди с Мирой к выходу из Тихого Брода")
	else:
		hud.set_goal("Иди вверх до улицы")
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
	camera_settings.text = "Настройки изображения"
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
	_camera_lab.walk_camera_defaults = {"pitch": FixedCamera.PITCH, "yaw": FixedCamera.YAW,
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
	camera_distance = settings["distance"]
	camera_fov = settings["fov"]
	atmosphere.set_shader_parameter("fog_density", settings["fog"] * .01)
	grade.set_shader_parameter("brightness", settings["brightness"] * .01)
	grade.set_shader_parameter("saturation", settings["saturation"] * .01)
	_size_cameras()
	_follow(0.0)


func _physics_process(delta: float) -> void:
	if transitioning:
		if _mira_exit_point != Vector3.INF:
			_mira.follow(hero.position, delta, _mira_exit_point)
			if _mira.is_at(_mira_exit_point):
				_mira_exit_point = Vector3.INF
				exit_reached.emit()
		return
	var was_at_entrance := hero.position.x > STREET_EDGE
	hero.walk(hud.axis(), camera, delta)
	if _mira != null:
		_mira.follow(hero.position, delta)
	if was_at_entrance and hero.position.x <= STREET_EDGE and not after_tavern:
		hud.set_goal("Направо к фонарю таверны")
	_update_destination_prompt()


func _update_destination_prompt() -> void:
	if after_tavern:
		if near_exit:
			hud.set_action("К бою с Кляксёнышем   [E]", true)
		elif hero.position.z < EXIT_Z + 4.5:
			hud.set_action("Выход впереди · иди направо")
		else:
			hud.set_action("")
	elif near_tavern:
		hud.set_action("Войти в таверну   [E]", true)
	elif hero.position.distance_squared_to(TAVERN) < 24.0:
		hud.set_action("Таверна · подойди к вывеске с фонарём")
	else:
		hud.set_action("")


func _process(delta: float) -> void:
	_follow(1.0 - exp(-delta * 4.0))
	_clock += delta
	var flicker := 1.0 + .035 * sin(_clock * 7.4) + .018 * sin(_clock * 13.2)
	lantern.light_energy = _lantern_energy * flicker
	atmosphere.set_shader_parameter("lantern_strength", flicker)
	for puddle: Dictionary in _waters:
		var age: float = puddle["age"]
		if age < 1.0:
			age = minf(age + delta / .85, 1.0)
			puddle["age"] = age
			puddle["material"].set_shader_parameter("step_age", age)


func _follow(weight: float) -> void:
	var pos := hero.global_position
	var focus_limit := 3.3 if arena_preview else maxf(3.3, pos.x - STREET_EDGE + 3.3)
	var focus_x := clampf(pos.x - 1.9, -6.8, focus_limit)
	_target = _target.lerp(Vector3(focus_x, 1.2, clampf(pos.z, -23.4, 17.9)), weight)
	if arena_preview:
		var yaw := deg_to_rad(camera_yaw)
		var pitch := deg_to_rad(camera_pitch)
		var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * camera_distance
		camera.look_at_from_position(_target + offset, _target)
	else:
		FixedCamera.follow(camera, _target, camera_distance)
	atmosphere.set_shader_parameter("focus_position", hero.global_position)
	align_water_reflection(_target)
	if _hero_shadow != null:
		_update_knight_lighting(pos)
	elif hero.painted_material != null:
		_update_painted_knight(pos)
	if _mira != null:
		_update_mira_lighting()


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


func _update_mira_lighting() -> void:
	var material := _mira.material_override as ShaderMaterial
	if material == null:
		return
	var to_lantern := lantern.global_position - _mira.global_position
	var warmth := 1.0 - smoothstep(1.8, 6.8, to_lantern.length())
	var lantern_key := camera.global_basis.inverse() * to_lantern.normalized()
	lantern_key.z = absf(lantern_key.z) + .38
	var direction := MiraMaterial.DEFAULT_DIRECTION.lerp(lantern_key.normalized(), warmth * .72).normalized()
	material.set_shader_parameter("key_direction", direction)
	material.set_shader_parameter("lantern_warmth", warmth)
	if _mira_shade != null:
		var moon_ray := -moon.global_basis.z
		var moon_ground := Vector2(moon_ray.x, moon_ray.z).normalized()
		var away := Vector2(-to_lantern.x, -to_lantern.z).normalized()
		_mira_shade.set_shader_parameter("direction", moon_ground.lerp(away, warmth * .85).normalized())


func align_water_reflection(target: Vector3) -> void:
	var mirror := Vector3(1, -1, 1)
	reflection_camera.fov = camera.fov
	reflection_camera.look_at_from_position(camera.global_position * mirror, target * mirror, -camera.global_basis.y * mirror)


func _size_cameras() -> void:
	if not is_inside_tree():
		return
	var size := get_viewport().get_visible_rect().size
	var ratio := size.x / maxf(size.y, 1.0)
	var fov := FixedCamera.fitted_fov(ratio, camera_fov)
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
	var buildings := $Village/Buildings as MeshInstance3D
	buildings.layers = 3
	if not arena_preview:
		buildings.mesh = VillageKit.open_entrance(buildings.mesh as ArrayMesh)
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


func _spawn_knight() -> void:
	hero.position = TAVERN if after_tavern else START
	hero.facing = 3 if after_tavern else 2
	hero.stop()
	if after_tavern:
		if _mira == null:
			_mira = WalkArt.mira(self, TAVERN + MIRA_OFFSET, true)
			_mira.layers = 3
			var shadow := PlaneMesh.new()
			shadow.size = Vector2.ONE * .92
			var shade := ShaderMaterial.new()
			shade.shader = KNIGHT_SHADOW
			shade.set_shader_parameter("direction", Vector2(.71, -.71))
			var shadow_node := MeshInstance3D.new()
			shadow_node.mesh = shadow
			shadow_node.material_override = shade
			shadow_node.position.y = -(MiraFollower.CENTER_Y - .023)
			shadow_node.rotation.y = -PI / 2.0
			shadow_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_mira.add_child(shadow_node)
			_mira_shade = shade
		_mira.position = TAVERN + MIRA_OFFSET + Vector3.UP * MiraFollower.CENTER_Y
		_mira.begin(hero.position)
		_mira.frame_coords = Vector2i.ZERO
		_mira.sync_material()


func _build_entrance() -> void:
	var left := ENTRANCE_Z - ENTRANCE_WIDTH / 2.0
	var right := ENTRANCE_Z + ENTRANCE_WIDTH / 2.0
	_wall(Vector2(-STREET_EDGE, -2.5), Vector2(.5, 44.0), $Collisions)
	_wall(Vector2(STREET_EDGE, (left - 24.5) * .5), Vector2(.5, left + 24.5), $Collisions)
	_wall(Vector2(STREET_EDGE, (right + 19.5) * .5), Vector2(.5, 19.5 - right), $Collisions)
	var length := ENTRANCE_END - STREET_EDGE
	for edge: float in [left, right]:
		_wall(Vector2(STREET_EDGE + length / 2.0, edge), Vector2(length, .4), $Collisions)
	_wall(Vector2(ENTRANCE_END, ENTRANCE_Z), Vector2(.45, ENTRANCE_WIDTH + .4), $Collisions)

	# Reuse the existing cobble tiles. All faces of the junction are on the world grid.
	var entrance_materials := VillageKit.street_materials([35, 38, 36])
	for index in range(3):
		var paving := PlaneMesh.new()
		paving.size = Vector2(3.35, ENTRANCE_WIDTH)
		paving.material = entrance_materials[index]
		var tile := MeshInstance3D.new()
		tile.mesh = paving
		tile.position = Vector3(4.1 + (index + .5) * 3.3, .011, ENTRANCE_Z)
		tile.layers = 3
		$Village.add_child(tile)
	_make_puddle([8.35, ENTRANCE_Z + .46, 2.0, .85, false])
	_make_puddle([11.7, ENTRANCE_Z - .44, 1.7, .8, false])


func _add_street_lantern(at: Vector3) -> void:
	var post := Node3D.new()
	post.position = at
	add_child(post)

	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#40372c")
	wood.roughness = .95
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("#22232a")
	iron.roughness = .8
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#b17a44")
	glass.emission_enabled = true
	glass.emission = Color("#ffbd67")
	glass.emission_energy_multiplier = .75

	_box_detail(post, Vector3(0, 1.26, 0), Vector3(.20, 2.52, .22), wood)
	_box_detail(post, Vector3(.27, 2.43, 0), Vector3(.72, .12, .13), wood)
	_box_detail(post, Vector3(.56, 2.09, 0), Vector3(.19, .29, .19), glass)
	for y: float in [1.92, 2.26]:
		_box_detail(post, Vector3(.56, y, 0), Vector3(.24, .065, .24), iron)
	for x: float in [.458, .662]:
		for z: float in [-.102, .102]:
			_box_detail(post, Vector3(x, 2.09, z), Vector3(.035, .32, .035), iron)

	var light := OmniLight3D.new()
	light.position = Vector3(.65, 2.04, 0)
	light.light_color = Color("#ffc183")
	light.light_energy = .95
	light.omni_range = 4.1
	light.omni_attenuation = 1.6
	post.add_child(light)
	_wall(Vector2(post.position.x, post.position.z), Vector2(.26, .26), $Collisions)


func _add_entrance_tower() -> void:
	var tower := Node3D.new()
	tower.position = Vector3(-18.5, 0.0, 9.0)
	add_child(tower)

	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("#515762")
	stone.roughness = 1.0
	var slate := StandardMaterial3D.new()
	slate.albedo_color = Color("#303744")
	slate.roughness = .95
	_box_detail(tower, Vector3(0, 3.32, 0), Vector3(1.75, 6.64, 1.72), stone)
	_box_detail(tower, Vector3(0, 6.65, 0), Vector3(2.03, .18, 2.03), stone)
	for z: float in [-.42, .42]:
		_box_detail(tower, Vector3(.88, 5.73, z), Vector3(.03, .74, .19), slate)
	var spire := CylinderMesh.new()
	spire.radial_segments = 4
	spire.rings = 0
	spire.bottom_radius = 1.46
	spire.top_radius = 0.0
	spire.height = 2.55
	var roof := MeshInstance3D.new()
	roof.mesh = spire
	roof.position.y = 7.98
	roof.rotation_degrees.y = 45.0
	roof.material_override = slate
	tower.add_child(roof)


func _box_detail(post: Node3D, at: Vector3, size: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.position = at
	part.material_override = material
	post.add_child(part)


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
	_update_destination_prompt()
	hud.set_goal("Войди в таверну")


func _left_door(body: Node3D) -> void:
	if body != hero or after_tavern:
		return
	near_tavern = false
	_update_destination_prompt()
	hud.set_goal("Иди по улице к фонарю таверны")


func _open_tavern() -> void:
	if transitioning or get_tree().paused or not (near_tavern or near_exit):
		return
	transitioning = true
	hero.stop()
	if after_tavern:
		var side := .78 if hero.position.x < 0.0 else -.78
		_mira_exit_point = Vector3(hero.position.x + side, 0, clampf(hero.position.z + .42, EXIT_Z - 1.25, EXIT_Z + 1.25))
		hud.set_action("Мира подходит к выходу…")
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
	if body != hero or transitioning:
		return
	near_exit = nearby
	_update_destination_prompt()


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
	_spawn_knight()
	hero.stop()
	near_tavern = false
	near_exit = false
	_mira_exit_point = Vector3.INF
	hud.set_action("")
	hud.set_goal("Иди с Мирой к выходу из Тихого Брода" if after_tavern else "Иди вверх до улицы")
	_follow(1.0)
