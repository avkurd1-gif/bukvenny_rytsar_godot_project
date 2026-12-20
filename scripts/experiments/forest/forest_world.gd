extends Node3D

signal shore_reached
signal trail_left

const Knight := preload("res://scenes/exploration/BrodWalkKnight.tscn")
const KnightPlayer := preload("res://scripts/exploration_walk/brod_walk_player.gd")
const FixedCamera := preload("res://scripts/exploration_walk/brod_walk_camera.gd")
const Art := preload("res://scripts/experiments/forest/story_walk_art.gd")
const VillageKit := preload("res://scripts/exploration_walk/brod_village_kit.gd")
const MiraFollower := preload("res://scripts/experiments/forest/mira_follow.gd")
const TownFountain := preload("res://scripts/experiments/forest/town_fountain.gd")
const SURFACE := preload("res://scripts/experiments/forest/forest_surface.gdshader")
const MIST := preload("res://scripts/experiments/forest/forest_mist.gdshader")
const CHARACTER_SHADOW := preload("res://scripts/exploration_walk/brod_knight_shadow.gdshader")
const OPTICS := preload("res://scripts/experiments/diorama/tilt_shift.gdshader")
const SHORE := -78.0
const EXIT := -89.0
const CLEARING := -39.0
const CAMP_SEAT := Vector3(1.43, 0, -38.42)
const FATHER_DOOR := -28.0

var story_location := ""
var hero: KnightPlayer
var _story_air: Environment
var _story_sun: DirectionalLight3D
var _town_walkers: Array[Sprite3D] = []
var _town_speech: Array[Label3D] = []
var _active_town_speech: Label3D
var _mira: MiraFollower
var _fire_sprite: Sprite3D
var _shadow_material := ShaderMaterial.new()
var _town_optics: ShaderMaterial
var _camp_arriving := false
var _camera_target := Vector3.ZERO
var direction := Vector2.ZERO
var walking := true
var returning := false
var camera: Camera3D
var _rng := RandomNumberGenerator.new()
var _flames: Array[OmniLight3D] = []
var _clock := 0.0


func _ready() -> void:
	_rng.seed = 187040
	_build_atmosphere()
	_shadow_material.shader = CHARACTER_SHADOW
	_shadow_material.set_shader_parameter("direction", Vector2(.71, -.71))
	_build_ground()
	if story_location == "town":
		_build_town()
	else:
		_build_props()
		if story_location == "forest":
			_build_forest_path_end()
	_build_hero()
	if not story_location.is_empty():
		_mira = Art.mira(self, Vector3(.65, 0, 2.65))
		_mira.begin(hero.position)
		_contact_shadow(_mira, -MiraFollower.CENTER_Y, .85)
	camera = Camera3D.new()
	camera.fov = FixedCamera.fitted_fov(get_viewport().get_visible_rect().size.aspect())
	camera.near = .1
	camera.far = 140.0
	add_child(camera)
	if story_location == "town":
		_build_town_optics()
	snap_camera()
	camera.current = true


func _physics_process(delta: float) -> void:
	_clock += delta
	for index: int in range(_flames.size()):
		_flames[index].light_energy = .95 + sin(_clock * 8.0 + index * 6.0) * .15 + sin(_clock * 13.0) * .06
	if is_instance_valid(_fire_sprite):
		_fire_sprite.frame = int(_clock * 11.0) % _fire_sprite.hframes
	var movement := direction if walking else Vector2.ZERO
	hero.walk(movement, camera, delta)
	var point := hero.position
	var destination := EXIT if returning else SHORE
	if story_location == "forest":
		destination = CLEARING
	elif story_location == "town":
		destination = FATHER_DOOR
	point.z = clampf(point.z, destination, 4.0)
	var center := _path_x(point.z)
	var edge := 4.3 if story_location == "town" else (2.5 if point.z > -69.0 else 3.0)
	var west := center - edge if point.z > -66.0 else _lake_bank(point.z) + .28
	point.x = clampf(point.x, west, center + edge)
	hero.position = point
	_camera_target = _camera_target.lerp(_focus_point(), 1.0 - exp(-delta * 4.0))
	FixedCamera.follow(camera, _camera_target)
	if is_instance_valid(_mira):
		_mira.follow(point, delta, CAMP_SEAT if _camp_arriving else Vector3.INF)
	if story_location == "forest":
		_update_forest_light(point.z)
	elif story_location == "town":
		_update_town_life()
		_town_optics.set_shader_parameter("focus_center", point + Vector3.UP * .72)
	var at_destination := point.z <= destination
	if walking and not returning and at_destination:
		if story_location == "forest":
			_camp_arriving = true
			walking = false
		elif story_location.is_empty():
			walking = false
			shore_reached.emit()
	elif walking and returning and point.z <= EXIT:
		walking = false
		trail_left.emit()
	if _camp_arriving and _mira.is_at(CAMP_SEAT):
		_camp_arriving = false
		shore_reached.emit()


func snap_camera() -> void:
	_camera_target = _focus_point()
	FixedCamera.follow(camera, _camera_target)


func _focus_point() -> Vector3:
	return Vector3(hero.position.x - 1.9, 1.2, hero.position.z - 1.65)

func _path_x(z: float) -> float:
	return 0.0 if not story_location.is_empty() else sin(-z * .103) * 1.8 + sin(-z * .047) * 1.28


func at_father_door() -> bool:
	return hero.position.z < FATHER_DOOR + 1.35 and hero.position.x < -1.65


func _lake_bank(z: float) -> float:
	return _path_x(z) - 1.97 - .48 * sin(z * .87)


func _build_atmosphere() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#192734")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#748fa5")
	environment.ambient_light_energy = .64
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_depth_begin = 23.0
	environment.fog_depth_end = 55.0
	environment.fog_depth_curve = 1.32
	environment.fog_density = .76
	environment.fog_light_color = Color("#394d62")
	var air := WorldEnvironment.new()
	air.environment = environment
	add_child(air)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-42, -39, 0)
	moon.light_color = Color("#a9c5eb")
	moon.light_energy = 1.1
	add_child(moon)
	_story_air = environment
	_story_sun = moon
	if story_location == "town":
		_story_air.background_color = Color("#879cb0")
		_story_air.ambient_light_color = Color("#c7cde0")
		_story_air.ambient_light_energy = .64
		_story_air.fog_light_color = Color("#8494a2")
		_story_air.fog_depth_begin = 32.0
		_story_air.fog_density = .23
		_story_sun.light_color = Color("#ffe1a3")
		_story_sun.light_energy = 1.24
		_story_sun.shadow_enabled = true
		_story_sun.directional_shadow_max_distance = 43.0


func _build_town_optics() -> void:
	_town_optics = ShaderMaterial.new()
	_town_optics.shader = OPTICS
	_town_optics.render_priority = -20
	_town_optics.set_shader_parameter("auto_focus", false)
	_town_optics.set_shader_parameter("focus_width", 3.0)
	_town_optics.set_shader_parameter("focus_tilt", .14)
	_town_optics.set_shader_parameter("falloff", 4.0)
	_town_optics.set_shader_parameter("strength", .43)
	_town_optics.set_shader_parameter("near_blur", 1.05)
	_town_optics.set_shader_parameter("far_blur", .74)
	_town_optics.set_shader_parameter("taps", 4)
	_town_optics.set_shader_parameter("fog_density", .13)
	_town_optics.set_shader_parameter("lantern_strength", 0.0)
	_town_optics.set_shader_parameter("ao", .36)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var optics := _mesh(quad, _town_optics, Vector3(0, 0, -1), camera)
	optics.extra_cull_margin = 50.0
	optics.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_ground() -> void:
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(90, .5, 116)
	var terrain := StaticBody3D.new()
	terrain.position = Vector3(0, -.255, -47)
	var shape := CollisionShape3D.new()
	shape.shape = ground_shape
	terrain.add_child(shape)
	add_child(terrain)
	var field := PlaneMesh.new()
	field.size = Vector2(90, 151)
	var field_surface := _surface(Color("#111e25"), Color("#3d534b"))
	if story_location == "town":
		field_surface = _surface(Color("#526044"), Color("#89936a"))
	_mesh(field, field_surface, Vector3(0, -.04, -43))
	if story_location == "town":
		_build_town_paving()
		return
	_mesh(_path_mesh(), _surface(Color("#252b32"), Color("#5e645b")), Vector3(0, -.016, 0))
	if story_location.is_empty():
		_mesh(_shoreline(), _surface(Color("#0b1625"), Color("#334e64"), true), Vector3(0, -.025, 0))
	for index: int in range(6 if story_location == "forest" else 13):
		var z := 5.0 - index * 7.5
		var plane := QuadMesh.new()
		plane.size = Vector2(_rng.randf_range(14.0, 27.0), _rng.randf_range(1.0, 2.9))
		var fog := ShaderMaterial.new()
		fog.shader = MIST
		var mist := _mesh(plane, fog, Vector3(_path_x(z) + _rng.randf_range(-6.0, 6.0), 1.1, z))
		mist.rotation_degrees.y = _rng.randf_range(-28, 12)
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if story_location == "forest" and z < -15.0:
			mist.visible = false


func _path_mesh() -> ArrayMesh:
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index: int in range(129):
		var z := 26.0 - index
		var middle := _path_x(z)
		var width := 1.91 + sin(z * .34) * .18 + cos(z * .77) * .13
		strip.set_normal(Vector3.UP)
		strip.add_vertex(Vector3(middle - width, 0, z))
		strip.set_normal(Vector3.UP)
		strip.add_vertex(Vector3(middle + width, 0, z))
	return strip.commit()


func _shoreline() -> ArrayMesh:
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index: int in range(42):
		var z := -64.0 - float(index)
		var reach := smoothstep(0.0, 11.0, -64.0 - z)
		var bank := _lake_bank(z)
		var left := bank - 37.0 * reach
		strip.set_normal(Vector3.UP)
		strip.add_vertex(Vector3(left, 0, z))
		strip.set_normal(Vector3.UP)
		strip.add_vertex(Vector3(bank, 0, z))
	return strip.commit()


func _build_props() -> void:
	_build_tree_rows()
	if story_location == "forest":
		_build_undergrowth()
	var stone: Array[Transform3D] = []
	var moss: Array[Transform3D] = []
	var grass: Array[Transform3D] = []
	for index: int in range(690):
		var z := _rng.randf_range(-96, 7)
		var side := -1.0 if index % 2 == 0 else 1.0
		var x := _path_x(z) + side * _rng.randf_range(1.4, 10.0)
		if z < -69 and side < 0 and x < _path_x(z) - 2.4:
			continue
		var size := _rng.randf_range(.09, .66)
		var point := Vector3(x, size * .14, z)
		var angle := _rng.randf_range(0, TAU)
		if index % 3 == 0:
			stone.append(_transform(point, Vector3(size, size * .64, size * .77), angle))
		elif index % 3 == 1:
			moss.append(_transform(point, Vector3(size, size * .23, size * .76), angle))
		else:
			grass.append(_transform(point + Vector3.UP * .22, Vector3(size, .61, size), angle))
	var rock := SphereMesh.new()
	rock.radial_segments = 6
	rock.rings = 3
	_instances(rock, _material(Color("#546269")), stone)
	_instances(rock, _material(Color("#303f35")), moss)
	_instances(_grass_mesh(), _material(Color("#536047")), grass)
	if story_location.is_empty():
		_add_landmarks()


func _grass_mesh() -> ArrayMesh:
	var blades := SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(7):
		var angle := TAU * index / 7.0
		var sway := Vector3(cos(angle), 0.0, sin(angle))
		var across := Vector3(-sway.z, 0.0, sway.x)
		var base := sway * .07 - Vector3.UP * .30
		blades.add_vertex(base - across * .054)
		blades.add_vertex(base + across * .054)
		blades.add_vertex(base + sway * (.17 + .026 * (index % 3)) + Vector3.UP * (.45 + .035 * (index % 4)))
	blades.generate_normals()
	return blades.commit()


func _build_tree_rows() -> void:
	var groups: Array[Array] = []
	for _texture in Art.TREES:
		groups.append([])
	var last_z := -48.0 if story_location == "forest" else -100.0
	var front_rows := 2 if story_location == "forest" else 0
	for row in range(3 + front_rows):
		var near_side := row >= 3
		var z := 8.0
		while z > last_z:
			z -= _rng.randf_range(5.2, 8.6) if near_side else _rng.randf_range(2.95, 4.85)
			var offset := 6.9 + (row - 3) * 3.9 if near_side else -4.8 - 3.8 * row
			var x := _path_x(z) + offset + _rng.randf_range(-.8, .8)
			if story_location == "forest" and absf(z - CLEARING) < 5.7 and (row == 0 or near_side):
				continue
			if story_location.is_empty() and z < -68.0:
				continue
			var height := _rng.randf_range(2.4, 3.95) if near_side else _rng.randf_range(3.6, 6.65)
			var group := _rng.randi_range(0, 1)
			if story_location == "forest":
				var family := Art.GREEN_TREES if -z > _rng.randf_range(11.0, 23.0) else Art.DARK_TREES
				group = family[_rng.randi_range(0, family.size() - 1)]
			var width := height * _rng.randf_range(.78, 1.15)
			var angle := PI / 2.0 + _rng.randf_range(-.19, .19)
			if _rng.randf() > .5:
				angle += PI
			var transform := _transform(Vector3(x, height / 2.0, z), Vector3(width, height, height), angle)
			groups[group].append(transform)
	for index in range(groups.size()):
		var transforms: Array[Transform3D] = []
		transforms.assign(groups[index])
		Art.plant_batch(self, Art.TREES[index], transforms, index >= 4)


func _build_undergrowth() -> void:
	for index in range(Art.UNDERGROWTH.size()):
		var plants: Array[Transform3D] = []
		for side: float in [-1, 1]:
			for patch in range(27):
				var z := 7.0 - patch * 2.1 + _rng.randf_range(-.9, .9)
				var x := side * _rng.randf_range(2.35, 7.5)
				if absf(z - CLEARING) < 4.7 and absf(x) < 5.4:
					continue
				var height := _rng.randf_range(.27, .73) * (1.45 if absf(x) > 4.5 else 1.0)
				if z > -14.0 and index == 1:
					continue
				plants.append(_transform(Vector3(x, height / 2.0, z), Vector3.ONE * height,
					PI / 2.0 + _rng.randf_range(-.22, .22)))
		Art.plant_batch(self, Art.UNDERGROWTH[index], plants)


func _add_landmarks() -> void:
	for z: float in [-5.0, -31.0, -57.0, -74.0, -87.0]:
		var base := Vector3(_path_x(z) + 2.1, 0.0, z)
		var post := BoxMesh.new()
		post.size = Vector3(.145, 1.45, .145)
		_mesh(post, _material(Color("#4b493c")), base + Vector3.UP * .725).rotation_degrees.z = -5
		var iron := BoxMesh.new()
		iron.size = Vector3(.37, .075, .37)
		_mesh(iron, _material(Color("#34251f")), base + Vector3.UP * 1.67)
		_mesh(iron, _material(Color("#34251f")), base + Vector3.UP * 1.38)
		var wick := BoxMesh.new()
		wick.size = Vector3(.21, .22, .21)
		_mesh(wick, _glowing(Color("#ffb85b"), 1.25), base + Vector3.UP * 1.49)
		var lamp := OmniLight3D.new()
		lamp.position = base + Vector3(-.25, 1.22, .1)
		lamp.light_color = Color("#eaa769")
		lamp.omni_range = 4.1
		lamp.omni_attenuation = 1.6
		add_child(lamp)
		_flames.append(lamp)
	var ink := PlaneMesh.new()
	ink.size = Vector2(1.25, .75)
	var ink_mat := _surface(Color("#100f22"), Color("#423454"), true)
	ink_mat.set_shader_parameter("puddle", true)
	for z: float in [-50.0, -59.0, -64.0, -69.0, -74.0]:
		var puddle := _mesh(ink, ink_mat, Vector3(_path_x(z) - 1.4, -.011, z))
		puddle.rotation_degrees.y = _rng.randf_range(0.0, 180.0)


func _build_hero() -> void:
	hero = Knight.instantiate()
	hero.position = Vector3(_path_x(1.0), 0.0, 1.0)
	add_child(hero)
	if not hero.uses_simplified_art:
		hero.enable_painted_material()
	if hero.painted_material != null:
		hero.painted_material.set_shader_parameter("tint", Color("#f3e8cd") if story_location == "town" else Color("#cddbe7"))

	_contact_shadow(hero, 0, 1.4)


func _contact_shadow(actor: Node3D, floor_height: float, width: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * width
	var shadow := _mesh(plane, _shadow_material, Vector3(0, floor_height + .015, 0), actor)
	shadow.rotation.y = -actor.rotation.y
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _surface(deep: Color, light: Color, water := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter("deep", deep)
	material.set_shader_parameter("light", light)
	material.set_shader_parameter("water", water)
	return material


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .89
	return material


func _glowing(color: Color, energy: float) -> StandardMaterial3D:
	var material := _material(color)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = energy > 0.0
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


func _mesh(mesh: Mesh, material: Material, point: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = point
	(parent if parent != null else self).add_child(node)
	return node


func _instances(mesh: Mesh, material: Material, transforms: Array[Transform3D]) -> void:
	var node := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for index: int in range(transforms.size()):
		batch.set_instance_transform(index, transforms[index])
	node.multimesh = batch
	node.material_override = material
	add_child(node)


func _transform(where: Vector3, stretch: Vector3, angle: float) -> Transform3D:
	return Transform3D(Basis.from_scale(stretch).rotated(Vector3.UP, angle), where)


func _update_forest_light(z: float) -> void:
	var calm := smoothstep(13.0, 34.0, -z)
	_story_air.background_color = Color("#192734").lerp(Color("#91b4ba"), calm)
	_story_air.ambient_light_color = Color("#748fa5").lerp(Color("#e1e3be"), calm)
	_story_air.fog_light_color = Color("#394d62").lerp(Color("#829e87"), calm)
	_story_air.fog_density = lerpf(.76, .27, calm)
	_story_sun.light_color = Color("#a9c5eb").lerp(Color("#fff0b7"), calm)


func _build_forest_path_end() -> void:
	var tavern := MeshInstance3D.new()
	tavern.mesh = VillageKit.tavern()
	tavern.position = Vector3(-5.65, 0, 5.85)
	tavern.scale = Vector3(.83, .82, .83)
	add_child(tavern)
	var porch_light := OmniLight3D.new()
	porch_light.position = Vector3(-2.01, 2.1, 4.85)
	porch_light.light_color = Color("#ecad68")
	porch_light.omni_range = 4.1
	porch_light.light_energy = .8
	add_child(porch_light)
	_sign("Таверна", Vector3(-2.65, 2.3, 5.15), 29, Color("#efd39a"))

	var center := Vector3(_path_x(CLEARING) + 2.1, 0, CLEARING)
	var clearing := PlaneMesh.new()
	clearing.size = Vector2(8.7, 8.1)
	var dirt := _surface(Color("#33372c"), Color("#666951"))
	dirt.set_shader_parameter("soft_patch", true)
	_mesh(clearing, dirt, center + Vector3.UP * .006)
	var light := OmniLight3D.new()
	light.position = center + Vector3.UP * .72
	light.light_color = Color("#ffb965")
	light.omni_range = 4.3
	add_child(light)
	_flames.append(light)
	_fire_sprite = Art.sprite(self, center + Vector3.UP * .025, Art.FIRE, 1.07, 6)
	_fire_sprite.shaded = false


func _build_town() -> void:
	_build_town_houses()
	_sign("Дом отца Миры", Vector3(-4.7, 2.2, -28.15), 33, Color("#fff1c4"))
	var fountain := TownFountain.new()
	fountain.name = "MarketFountain"
	fountain.position.z = -15.0
	add_child(fountain)

	var market_stalls := [
		[Vector3(-3.86, 0, -3.1), 0, 2.15], [Vector3(-4.05, 0, -7.3), 2, 2.06],
		[Vector3(-3.96, 0, -11.2), 3, 2.26], [Vector3(-3.91, 0, -19.15), 1, 2.24],
		[Vector3(4.48, 0, -4.8), 3, 1.91], [Vector3(4.56, 0, -9.05), 1, 2.10],
		[Vector3(4.46, 0, -13.6), 0, 1.95], [Vector3(4.54, 0, -20.6), 2, 1.98],
	]
	for stall: Array in market_stalls:
		var booth := Art.sprite(self, stall[0], Art.STALLS[stall[1]], stall[2])
		booth.flip_h = booth.position.x > 0.0
		_contact_shadow(booth, -booth.position.y, 2.4)
	var wood := _material(Color("#705538"))
	for crate: Vector3 in [Vector3(-3.8, .23, -3.3), Vector3(3.7, .23, -8.7), Vector3(4.0, .23, -8.35)]:
		_box(crate, Vector3(.55, .46, .52), wood)
	var residents := [
		[Vector3(-2.9, 0, -5.5), 0, 1.59, .25, "«Продай это… А что это? Не помню»."],
		[Vector3(2.6, 0, -12.4), 1, 1.59, .25, "«Я что-то хотел сделать, но забыл»."],
		[Vector3(-2.2, 0, -20.6), 2, 1.59, .25, "«Почему я не могу прочитать любимую книгу?»"],
		[Vector3(-2.2, 0, 1.0), 5, 1.72, 1.22, "«Дорогу знаю, а название улицы забыл»."],
		[Vector3(2.0, 0, 1.95), 6, 1.20, 1.6, "«Из письма маме исчезло слово „домой“»."],
		[Vector3(-2.7, 0, -2.4), 9, 1.57, .22, "«На ящике пропала надпись. Как узнать, что внутри?»"],
		[Vector3(3.1, 0, -4.9), 8, 1.50, .41, "«Я за этой… глиняной штукой. Как она называется?»"],
		[Vector3(-3.1, 0, -7.1), 4, 1.65, .38, "«На вывеске теперь „Х_ЕБ“. Кто забрал букву?»"],
		[Vector3(1.7, 0, -7.6), 3, 1.52, .78, "«На ярлыках от трав остались первые буквы»."],
		[Vector3(-2.5, 0, -10.6), 7, 1.60, .51, "«Открыл книгу заказов. Имена есть, а заказов нет»."],
		[Vector3(2.92, 0, -9.4), 10, 1.62, .48, "«Вчера читал эту главу. Сегодня в ней одни пробелы»."],
		[Vector3(3.0, 0, -13.4), 0, 1.62, .28, "«Каждое утро заново подписываю корзины»."],
		[Vector3(-1.75, 0, -14.5), 6, 1.23, .95, "«В моей азбуке после „А“ пустая страница»."],
		[Vector3(-2.2, 0, -17.1), 8, 1.57, .64, "«Рецепт остался, только названия продуктов пропали»."],
		[Vector3(2.3, 0, -18.3), 7, 1.63, 1.15, ""],
		[Vector3(3.1, 0, -21.2), 4, 1.68, .43, "«В тетради остались числа. Столько чего — не помню»."],
		[Vector3(-2.3, 0, -23.8), 3, 1.55, .91, ""],
		[Vector3(2.0, 0, -25.7), 5, 1.71, 1.33, "«Дочитал сказку до последней строки. Она исчезла»."],
	]
	for person: Array in residents:
		var resident := _market_resident(person[0], person[1], person[2], person[3])
		if not person[4].is_empty():
			_add_town_speech(resident, person[4])


func _add_town_speech(resident: Sprite3D, line: String) -> void:
	var transcript := Label3D.new()
	transcript.text = line
	transcript.modulate = Color("#fff0cd")
	transcript.outline_modulate = Color("#181c24")
	transcript.font_size = 35
	transcript.outline_size = 7
	transcript.pixel_size = .011
	transcript.width = 345
	transcript.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	transcript.position.y = 1.47
	transcript.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	transcript.no_depth_test = true
	transcript.visible = false
	resident.add_child(transcript)
	_town_speech.append(transcript)


func _market_resident(at: Vector3, design: int, height: float, route: float) -> Sprite3D:
	var resident := Art.sprite(self, at, Art.PEOPLE[design], height)
	_contact_shadow(resident, -resident.position.y, 1.1)
	resident.set_meta("home", resident.position)
	resident.set_meta("route", route)
	_town_walkers.append(resident)
	return resident


func _build_town_houses() -> void:
	var houses := VillageKit.houses()
	for side: float in [-1, 1]:
		var near_side := side > 0
		for lot in range(12):
			var z := 9.9 - lot * 4.27
			var home := MeshInstance3D.new()
			home.mesh = houses[(lot + int(near_side)) % houses.size()]
			home.position = Vector3(11.25 if near_side else -7.65, 0, z)
			home.rotation.y = PI if near_side else 0.0
			home.scale = Vector3(.72, .68 if near_side else .81, 5.48 / home.mesh.get_aabb().size.z)
			add_child(home)
		var curbstone := _material(Color("#5a574d"))
		_box(Vector3(side * 4.65, .025, -13.1), Vector3(.14, .13, 45.0), curbstone)
	for z: float in [2.4, -6.7, -15.7, -23.8, -32.9]:
		Art.sprite(self, Vector3(-14.1, 0, z), Art.TREES[2], 6.8)


func _build_town_paving() -> void:
	var materials := VillageKit.street_materials([34, 35, 38, 34, 26, 12])
	for index in range(materials.size()):
		var stones := PlaneMesh.new()
		stones.size = Vector2(3.13, 3.5)
		var patches: Array[Transform3D] = []
		for row in range(15):
			for column in range(3):
				if (column + 3 * row) % materials.size() == index:
					patches.append(Transform3D(Basis.IDENTITY, Vector3((column - 1) * 3.13, -.016, 7.5 - row * 3.5)))
		_instances(stones, materials[index], patches)


func _update_town_life() -> void:
	for i in range(_town_walkers.size()):
		var resident := _town_walkers[i]
		var home: Vector3 = resident.get_meta("home")
		var amplitude: float = resident.get_meta("route")
		var cadence := .47 + float(i % 5) * .065
		resident.position.z = home.z + amplitude * sin(_clock * cadence + 2.25 * i)
		resident.position.y = home.y + amplitude * .021 * absf(sin(_clock * 7.0 + i))
		resident.flip_h = cos(_clock * cadence + 2.25 * i) > 0.0
	var nearest: Label3D
	var closest := 15.0
	for line in _town_speech:
		var resident := line.get_parent() as Sprite3D
		var distance := resident.position.distance_squared_to(hero.position)
		if line == _active_town_speech:
			distance -= .65
		if distance < closest:
			closest = distance
			nearest = line
	if nearest != _active_town_speech:
		if _active_town_speech != null:
			_active_town_speech.hide()
		if nearest != null:
			nearest.show()
		_active_town_speech = nearest


func _box(at: Vector3, size: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _mesh(shape, mat, at, parent)


func _sign(caption: String, at: Vector3, size: int, color: Color) -> void:
	var sign := Label3D.new()
	sign.text = caption
	sign.font_size = size
	sign.pixel_size = .009
	sign.modulate = color
	sign.outline_size = 8
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = at
	add_child(sign)
