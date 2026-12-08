extends Node3D

signal shore_reached
signal trail_left

const KnightStyle := preload("res://scripts/battle_lab/knight_style.gd")
const KNIGHT := preload("res://assets/battle_lab/fighters/knight/rear.png")
const SURFACE := preload("res://scripts/experiments/forest/forest_surface.gdshader")
const MIST := preload("res://scripts/experiments/forest/forest_mist.gdshader")
const SHORE := -78.0
const EXIT := -89.0
const SPEED := 2.65
const VIEW_OFFSET := Vector3(2.4, 7.5, 9.8)

var hero: CharacterBody3D
var direction := Vector2.ZERO
var walking := true
var returning := false
var camera: Camera3D
var _sprite: Sprite3D
var _frame: AtlasTexture
var _walk_clock := 0.0
var _rng := RandomNumberGenerator.new()
var _flames: Array[OmniLight3D] = []
var _clock := 0.0


func _ready() -> void:
	_rng.seed = 187040
	_build_atmosphere()
	_build_ground()
	_build_props()
	_build_hero()
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 15.1
	camera.near = .1
	camera.far = 140.0
	add_child(camera)
	snap_camera()
	camera.current = true


func _physics_process(delta: float) -> void:
	_clock += delta
	for index: int in range(_flames.size()):
		_flames[index].light_energy = .95 + sin(_clock * 8.0 + index * 6.0) * .15 + sin(_clock * 13.0) * .06
	var movement := direction if walking else Vector2.ZERO
	hero.velocity = Vector3(movement.x * SPEED, -4.0, movement.y * SPEED)
	hero.move_and_slide()
	var point := hero.position
	point.z = clampf(point.z, EXIT if returning else SHORE, 4.0)
	var center := _path_x(point.z)
	var edge := 2.5 if point.z > -69.0 else 3.0
	var west := center - edge if point.z > -66.0 else _lake_bank(point.z) + .28
	point.x = clampf(point.x, west, center + edge)
	hero.position = point
	_walk_clock = _walk_clock + delta * 8.0 if movement.length_squared() > .04 else 0.0
	var pose := floori(_walk_clock) % 4
	_frame.region.position.x = pose * 192
	_sprite.position.y = .93 + absf(sin(_walk_clock * PI * .5)) * .032
	camera.position = camera.position.lerp(_camera_position(), 1.0 - exp(-delta * 5.1))
	if walking and not returning and point.z <= SHORE:
		walking = false
		shore_reached.emit()
	elif walking and returning and point.z <= EXIT:
		walking = false
		trail_left.emit()


func snap_camera() -> void:
	camera.position = _camera_position()
	camera.look_at(camera.position - VIEW_OFFSET + Vector3(0, .35, -2.35))


func _camera_position() -> Vector3:
	return hero.position + VIEW_OFFSET


func _path_x(z: float) -> float:
	return sin(-z * .103) * 1.8 + sin(-z * .047) * 1.28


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
	environment.fog_depth_begin = 9.0
	environment.fog_depth_end = 42.0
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
	_mesh(field, _surface(Color("#111e25"), Color("#3d534b")), Vector3(0, -.04, -43))
	_mesh(_path_mesh(), _surface(Color("#252b32"), Color("#5e645b")), Vector3(0, -.016, 0))
	_mesh(_shoreline(), _surface(Color("#0b1625"), Color("#334e64"), true), Vector3(0, -.025, 0))
	for index: int in range(13):
		var z := 5.0 - index * 7.5
		var plane := QuadMesh.new()
		plane.size = Vector2(_rng.randf_range(14.0, 27.0), _rng.randf_range(1.0, 2.9))
		var fog := ShaderMaterial.new()
		fog.shader = MIST
		var mist := _mesh(plane, fog, Vector3(_path_x(z) + _rng.randf_range(-6.0, 6.0), 1.1, z))
		mist.rotation_degrees.y = _rng.randf_range(-28, 12)
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	var trunks: Array[Transform3D] = []
	var needles: Array[Transform3D] = []
	var needles_lit: Array[Transform3D] = []
	var stone: Array[Transform3D] = []
	var moss: Array[Transform3D] = []
	var grass: Array[Transform3D] = []
	for index: int in range(260):
		var z := _rng.randf_range(-105, 11)
		var side := -1.0 if index % 2 == 0 else 1.0
		var distance := _rng.randf_range(3.2, 17.0)
		var x := _path_x(z) + side * distance
		if z < -68.0 and side < 0 and x > -26.0:
			continue
		var height := _rng.randf_range(3.7, 9.6)
		var width := _rng.randf_range(.72, 1.55)
		var angle := _rng.randf_range(0, TAU)
		trunks.append(_transform(Vector3(x, height * .32, z), Vector3(.20 * width, height * .64, .20 * width), angle))
		for tier: int in range(4):
			var spread := width * (1.79 - tier * .39)
			var center := Vector3(x + sin(angle) * tier * .13, height * (.42 + tier * .155), z)
			var bough := _transform(center, Vector3(spread, height * .34, spread), angle + tier * .76)
			(needles if index % 6 < 4 else needles_lit).append(bough)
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
	var trunk := CylinderMesh.new()
	trunk.top_radius = .31
	trunk.bottom_radius = .64
	trunk.radial_segments = 5
	_instances(trunk, _material(Color("#242b32")), trunks)
	var conifer := _branch_mesh()
	_instances(conifer, _material(Color("#13282a")), needles)
	_instances(conifer, _material(Color("#213736")), needles_lit)
	var rock := SphereMesh.new()
	rock.radial_segments = 6
	rock.rings = 3
	_instances(rock, _material(Color("#546269")), stone)
	_instances(rock, _material(Color("#303f35")), moss)
	var reed := CylinderMesh.new()
	reed.top_radius = .05
	reed.bottom_radius = .51
	reed.radial_segments = 3
	_instances(reed, _material(Color("#485342")), grass)
	_add_landmarks()


func _branch_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for facet: int in range(12):
		var a := _branch_rim(facet)
		var b := _branch_rim((facet + 1) % 12)
		var top := Vector3(.08, .68, 0)
		var bottom := Vector3(0, -.26, 0)
		surface.add_vertex(top)
		surface.add_vertex(a)
		surface.add_vertex(b)
		surface.add_vertex(bottom)
		surface.add_vertex(b)
		surface.add_vertex(a)
	surface.generate_normals()
	return surface.commit()


func _branch_rim(facet: int) -> Vector3:
	var angle := TAU * float(facet) / 12.0
	var radius := .81 if facet % 2 == 0 else .60
	return Vector3(cos(angle) * radius, -.35 + sin(angle * 3.0) * .10, sin(angle) * radius)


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
	hero = CharacterBody3D.new()
	hero.position = Vector3(_path_x(1.0), 0.0, 1.0)
	hero.floor_snap_length = .25
	var capsule := CapsuleShape3D.new()
	capsule.radius = .24
	capsule.height = 1.46
	var body := CollisionShape3D.new()
	body.position.y = .73
	body.shape = capsule
	hero.add_child(body)
	add_child(hero)
	var disk := CylinderMesh.new()
	disk.height = .006
	disk.top_radius = .52
	disk.bottom_radius = .52
	var shadow := _mesh(disk, _glowing(Color("#0d1421"), 0), Vector3(0, .012, .04), hero)
	shadow.scale.z = .61
	_frame = AtlasTexture.new()
	_frame.atlas = KnightStyle.texture(KNIGHT)
	_frame.region = Rect2(0, 0, 192, 152)
	_frame.filter_clip = true
	_sprite = Sprite3D.new()
	_sprite.texture = _frame
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.pixel_size = .015
	_sprite.position.y = .93
	_sprite.modulate = Color("#c7d3e2")
	hero.add_child(_sprite)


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
