extends "res://scripts/experiments/library_diorama/library_hall.gd"

const RUIN_STONE := preload("res://scripts/experiments/slovozhor_diorama/ruins_stone.gdshader")
const STORM := preload("res://scripts/experiments/slovozhor_diorama/ruins_sky.gdshader")
const MOUNTAIN := preload("res://scripts/experiments/slovozhor_diorama/ruins_mountain.gdshader")
const RED_INK := preload("res://scripts/experiments/slovozhor_diorama/ruins_ink.gdshader")

var block_meshes: Array[Mesh] = []
var block_materials: Array[ShaderMaterial] = []
var _batches: Dictionary = {}
var _aura: MeshInstance3D
var _tendrils := ImmediateMesh.new()
var _tendril_material := ShaderMaterial.new()
var _ruins_light := 1.0
var _mist := ShaderMaterial.new()
var _ink_wisps := ShaderMaterial.new()
var _moon := DirectionalLight3D.new()
var _bounce := DirectionalLight3D.new()
var _silver: OmniLight3D
var _vent_lights: Array[OmniLight3D] = []

# Keep the ruin layout seeded exactly as it was after building the original slab field.
const RUIN_MASONRY_STATE := 4966458902047536688
const REAR_GAPS := [
	Vector4(-5.3, -9.36, 3.2, 1.53), Vector4(-1.6, -9.36, 4.0, 2.38),
	Vector4(1.7, -9.36, 3.9, 2.52), Vector4(5.5, -12.96, 4.7, 2.0),
	Vector4(-5.5, -15.84, 5.3, 2.46), Vector4(1.3, -17.28, 5.2, 2.64),
]
const MOON_PITCH := 58.0
const MOON_YAW := 135.0


func _ready() -> void:
	_random.seed = 131050
	_random.state = RUIN_MASONRY_STATE
	floor_material.shader = RUIN_STONE
	floor_material.set_shader_parameter("paving", true)
	floor_material.set_shader_parameter("stone_color", Color("#40464d"))
	_tendril_material.shader = RED_INK
	_tendril_material.set_shader_parameter("ink_color", Color("#dc3158"))
	for index: int in 4:
		block_meshes.append(_carved_mesh(index))
	for tint: String in ["#424448", "#54575a", "#373c43", "#2c3136", "#57565a", "#24262c"]:
		var material := ShaderMaterial.new()
		material.shader = RUIN_STONE
		material.set_shader_parameter("stone_color", Color(tint))
		block_materials.append(material)
	_make_atmosphere()
	_box(Vector3(0, -.180, -6.0), Vector3(49, .36, 34), floor_material, false)
	_build_ruins()
	_build_ruin_depth()
	_build_mountain_backdrop()
	_build_collapse()
	_build_foreground()
	_build_upper_fragments()
	_antiquities()
	_flush_masonry()
	_build_mist()
	_build_ink_wisps()
	_aura = MeshInstance3D.new()
	_aura.mesh = _tendrils
	_aura.material_override = _tendril_material
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_aura)


func _make_atmosphere() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = STORM
	var storm := Sky.new()
	storm.sky_material = sky_material
	storm.radiance_size = Sky.RADIANCE_SIZE_32
	environment.background_mode = Environment.BG_SKY
	environment.sky = storm
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a1b3d2")
	environment.ambient_light_energy = .30
	environment.fog_enabled = true
	environment.fog_sky_affect = 0.0
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_depth_begin = 27.0
	environment.fog_depth_end = 63.0
	environment.fog_density = .66
	environment.fog_light_color = Color("#39272f")
	var atmosphere := WorldEnvironment.new()
	atmosphere.environment = environment
	add_child(atmosphere)
	_moon.rotation_degrees = Vector3(-MOON_PITCH, MOON_YAW, 0)
	_moon.light_color = Color("#d5e6ff")
	_moon.light_energy = 1.22
	_moon.shadow_enabled = true
	_moon.directional_shadow_max_distance = 36.0
	_moon.shadow_normal_bias = .34
	add_child(_moon)
	for material: ShaderMaterial in block_materials + [floor_material]:
		material.set_shader_parameter("moon_direction", _moon.basis.z)
	_bounce.rotation_degrees = Vector3(-30.0, -31.0, 0.0)
	_bounce.light_color = Color("#aebad3")
	_bounce.light_energy = .18
	add_child(_bounce)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-24.0, -119.0, 0.0)
	rim.light_color = Color("#bf687e")
	rim.light_energy = .34
	add_child(rim)
	# A small cold fill catches the shoulders through the gap above the altar.
	_silver = _light(Vector3(1.0,3.8,-3.85),Color("#cfe5ff"),4.7)
	_silver.light_energy = 1.72
	ink = _light(Vector3(0, 1.45, -5.8), Color("#f6808a"), 5.3)


func configure(values: Dictionary) -> void:
	var cold := float(values["cold"]) * .01
	environment.ambient_light_energy = .11 + cold * .18
	_moon.light_energy = 1.31 * cold
	_silver.light_energy = 1.72 * cold
	for material: ShaderMaterial in block_materials + [floor_material]:
		material.set_shader_parameter("moon_reflection", cold)
		material.set_shader_parameter("warm_light", float(values["warm"])*.01)
	_bounce.light_energy = .41 * cold
	environment.fog_density = float(values["fog"]) * .011
	_mist.set_shader_parameter("strength", float(values["fog"]) * .004)
	_ink_wisps.set_shader_parameter("strength", (.46 + float(values["fog"]) * .0070) * float(values["warm"]) * .01)
	_ruins_light = float(values["warm"]) * .01
	floor_material.set_shader_parameter("shadow_quality", int(values["shadows"]))
	_moon.shadow_enabled = int(values["shadows"]) != 0


func animate(clock: float, enemy: Vector3, strength: float, release: float) -> void:
	var vigor := strength * (.90 + .10 * sin(clock * 2.9) + release * .33)
	ink.position = enemy + Vector3(0, 1.68, .94)
	ink.light_energy = (.34 + 1.17 * vigor) * _ruins_light
	for index: int in _vent_lights.size():
		var lamp := _vent_lights[index]
		lamp.light_energy = (1.49 + .19 * sin(clock * 1.14 + index * 1.83)) * _ruins_light
	_tendril_material.set_shader_parameter("intensity", vigor * 1.54)
	_aura.position = enemy
	for material: ShaderMaterial in block_materials + [floor_material]:
		material.set_shader_parameter("ink_position", enemy)
		material.set_shader_parameter("ink_light", vigor * _ruins_light)
	_rebuild_aura(clock)


func _build_ruins() -> void:
	_arch(Vector3(-11.0, 0, -9.4), 2.64, 4.57, 1.58, 8)
	_broken_wall(Vector3(-13.1, 0, 0.9), .57, [3, 5, 6, 4, 2, 1])
	_broken_wall(Vector3(13.5, 0, -2.0), -.61, [1, 3, 6, 7, 5, 2])
	_broken_wall(Vector3(-18.0, 0, -18.1), -.40, [4, 6, 9, 10, 8, 6, 3])
	_broken_wall(Vector3(16.0, 0, -22.3), .68, [7, 8, 6, 7, 5, 3, 5])
	_fallen_wall(Vector3(-9.8, .26, -3.1), -.64, -.58, 5)
	_fallen_wall(Vector3(9.8, .32, -4.4), .73, .63, 6)
	_fallen_wall(Vector3(-10.6, .16, -14.0), -.33, .71, 4)
	_fallen_wall(Vector3(11.2, .26, 5.2), .36, -.73, 4)
	for spec: Vector4 in [Vector4(-13.0, -2.0, 5, 1.24), Vector4(10.9, 2.1, 4, 1.19),
			Vector4(-8.8, -11.0, 3, 1.04), Vector4(13.1, -22.0, 5, 1.16)]:
		_pier(Vector3(spec.x, 0, spec.y), int(spec.z), spec.w)
	for side: int in [-1, 1]:
		for i: int in 104:
			var z := _random.randf_range(-25.0, 13.0)
			var x := side * (_random.randf_range(8.7, 17.3) + absf(z) * .028)
			var height := _random.randf_range(.21, 1.05)
			var width := lerpf(.20, 2.12, pow(_random.randf(), 1.89))
			_place_block(Vector3(x, height * .37, z), Vector3(width, height, width * .74),
				_random.randi_range(1, 4), Vector3(_random.randf_range(-.31, .49), _random.randf() * TAU, _random.randf_range(-.40, .40)))


func _broken_wall(at: Vector3, yaw: float, columns: Array) -> void:
	var axis := Vector3.RIGHT.rotated(Vector3.UP, yaw)
	for column: int in columns.size():
		var width := _random.randf_range(1.34, 1.63)
		for course: int in int(columns[column]):
			var center := at + axis * ((column - (columns.size() - 1) * .5) * 1.52 + .24 * (course % 2))
			center.y = .32 + course * .64
			var crown := course == int(columns[column]) - 1
			_place_block(center, Vector3(width, .64, _random.randf_range(1.08, 1.33)),
				_random.randi_range(0, 3), Vector3(.06 if crown else .0, yaw, _random.randf_range(-.13, .13) if crown else .0))


func _fallen_wall(at: Vector3, yaw: float, lean: float, courses: int) -> void:
	var transform := Basis.from_euler(Vector3(lean, yaw, .26))
	for course: int in courses:
		for column: int in 3:
			if course >= courses - 2 and column == (course + 1) % 3:
				continue
			var point := at + transform * Vector3((column - 1) * 1.09 + .24 * (course % 2), .28 + .56 * course, 0)
			_place_block(point, Vector3(1.12, .55, .91), _random.randi_range(1, 3), transform.get_euler())


func _arch(at: Vector3, radius: float, spring: float, depth: float, voussoirs: int) -> void:
	var step := PI / 11.0
	for side: int in [-1, 1]:
		var base := at + Vector3(radius * side, 0, 0)
		_place_block(base + Vector3.UP * .19, Vector3(1.58, .36, depth * 1.28), 1)
		var count := roundi(spring / .54)
		for index: int in count:
			if side == 1 and voussoirs < 8 and index >= count - 2:
				break
			var y := (index + .5) * spring / count
			_place_block(base + Vector3(_random.randf_range(-.08, .08), y, 0),
				Vector3(1.11, spring / count - .018, depth), 1 + index % 3, Vector3(0, _random.randf_range(-.043, .043), 0))
	for index: int in voussoirs:
		var angle := (float(index) + .5) * step
		var point := at + Vector3(-cos(angle) * radius, spring + sin(angle) * radius, 0)
		_place_block(point, Vector3(radius * step + .14, .91, depth), index % 4, Vector3(0, .028 * sin(index), PI * .5 - angle))


func _pier(at: Vector3, courses: int, width: float) -> void:
	_place_block(at + Vector3.UP * .12, Vector3(width * 1.43, .23, width * 1.29), 3)
	for index: int in courses:
		_place_block(at + Vector3(.10 * index, .29 + .55 * index, -.042 * index),
			Vector3(width * (1.0 - index * .054), .54, width), 1 + index % 3, Vector3(.035 * index, -.08 * index, .024 * index))


func _build_ruin_depth() -> void:
	_broken_wall(Vector3(-12.6, 0, -24.4), -.22, [6, 5, 4, 2, 0, 2, 3])
	_broken_wall(Vector3(13.9, .18, -28.1), .17, [2, 3, 1, 0, 4, 6, 5])
	_fallen_wall(Vector3(-5.4, -.22, -24.6), -.68, .87, 4)
	_fallen_wall(Vector3(6.6, -.30, -29.8), .59, -.85, 5)
	_pier(Vector3(4.4, -.62, -33.2), 4, 1.17)
	_pier(Vector3(-7.3, -.75, -36.3), 5, 1.20)
	_broken_wall(Vector3(-12.0, -.2, -42.0), .3, [4, 2, 1, 0, 2, 3, 5])
	_broken_wall(Vector3(14.5, -.8, -49.0), -.42, [1, 3, 3, 0, 4, 6, 4])
	for index: int in 75:
		var x := _random.randf_range(-32.0, 32.0)
		var z := _random.randf_range(-66.0, -24.0)
		var height := _random.randf_range(.32, 2.14) * lerpf(.46, 1.0, smoothstep(2.0, 16.0, absf(x)))
		var width := _random.randf_range(.76, 4.2)
		_place_block(Vector3(x, height * .37 - .48, z), Vector3(width, height, width * .74),
			_random.randi_range(2, 5), Vector3(.28, _random.randf() * TAU, -.23))
	_box(Vector3(0, -1.17, -47.5), Vector3(75, 1.36, 57), block_materials[5], false)


func _build_mountain_backdrop() -> void:
	_build_mountain_range(Rect2(-58.0, -75.0, 116.0, 24.0), [
		Vector4(-34, -67, 16, 10), Vector4(-15, -64, 15, 11),
		Vector4(0, -69, 15, 15), Vector4(23, -67, 19, 13), Vector4(41, -66, 15, 11),
	], PackedFloat32Array([10.0, 13.0, 12.9, 14.8, 11.0]),
		Color("#444f67"), .67)
	_build_mountain_range(Rect2(-55.0, -65.0, 110.0, 37.0), [
		Vector4(-33, -50, 23, 18), Vector4(-11, -53, 22, 23), Vector4(1, -48, 16, 19),
		Vector4(15, -52, 18, 19), Vector4(36, -56, 23, 20),
	], PackedFloat32Array([8.2, 13.7, 9.0, 12.0, 9.6]),
		Color("#313d52"), .30)


func _build_mountain_range(area: Rect2, summits: Array, heights: PackedFloat32Array,
		slate: Color, distance_fade: float) -> void:
	const COLUMNS := 124
	const ROWS := 46
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var triangles := PackedInt32Array()
	var rock_noise := FastNoiseLite.new()
	rock_noise.seed = 1551 + roundi(area.position.y)
	rock_noise.frequency = .19
	rock_noise.fractal_octaves = 4
	for row: int in ROWS + 1:
		for column: int in COLUMNS + 1:
			var at := area.position + Vector2(float(column) / COLUMNS, float(row) / ROWS) * area.size
			var height := 0.0
			for index: int in summits.size():
				var summit: Vector4 = summits[index]
				var delta := (at - Vector2(summit.x, summit.y)) / Vector2(summit.z, summit.w)
				var folds := cos(atan2(delta.y, delta.x) * 7.0 + index * 1.24) * .22
				var distance := delta.length() * (1.0 + folds)
				height = maxf(height, heights[index] * pow(maxf(0.0, 1.0 - distance), 1.08))
			var jag := rock_noise.get_noise_2dv(at) * smoothstep(.1, 4.0, height) * 2.24
			vertices.append(Vector3(at.x, height + jag - 1.0, at.y))
	for row: int in ROWS + 1:
		for column: int in COLUMNS + 1:
			var index := row * (COLUMNS + 1) + column
			var left := vertices[index - mini(column, 1)]
			var right := vertices[index + mini(COLUMNS - column, 1)]
			var ahead := vertices[index - mini(row, 1) * (COLUMNS + 1)]
			var behind := vertices[index + mini(ROWS - row, 1) * (COLUMNS + 1)]
			normals.append((behind - ahead).cross(right - left).normalized())
			if row < ROWS and column < COLUMNS:
				var next := index + COLUMNS + 1
				triangles.append_array([index, next, index + 1, index + 1, next, next + 1])
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = vertices
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_INDEX] = triangles
	var terrain := ArrayMesh.new()
	terrain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	var material := ShaderMaterial.new()
	material.shader = MOUNTAIN
	material.set_shader_parameter("slate", slate)
	material.set_shader_parameter("distance_fade", distance_fade)
	material.set_shader_parameter("moon_direction", _moon.basis.z)
	var mountain := _mesh(terrain, material, false)
	mountain.name = "MountainRange%d" % absi(int(area.position.y))


func _build_collapse() -> void:
	_broken_wall(Vector3(.7, 0, -17.9), -.12, [1, 2, 3, 5, 5, 4, 3, 1, 2])
	# Leave openings between the piles for smoke and the far terrain.
	_fallen_wall(Vector3(-4.3, .24, -12.5), -.57, -1.02, 6)
	_fallen_wall(Vector3(4.1, .30, -14.1), .54, .82, 6)
	_fallen_wall(Vector3(-7.3, .13, -17.4), -.32, 1.08, 5)
	_pier(Vector3(7.5, -.08, -16.3), 5, 1.42)
	_pier(Vector3(-7.8, 0, -14.7), 4, 1.18)
	for bank: Vector4 in [Vector4(-5.1, -11.6, 4.4, 2.10), Vector4(.66, -13.1, 3.8, 2.74),
			Vector4(6.6, -12.7, 4.8, 2.68), Vector4(-5.2, -17.5, 6.2, 3.3),
			Vector4(3.2, -19.2, 5.6, 3.8)]:
		for index: int in 34:
			var direction := Vector2.from_angle(_random.randf() * TAU)
			var radius := sqrt(_random.randf())
			var offset := direction * Vector2(bank.z, bank.w) * radius
			var width := lerpf(.29, 2.42, pow(_random.randf(), 1.74))
			var height := width * _random.randf_range(.31, .68)
			var mound := (1.0 - radius) * _random.randf_range(.35, 1.74)
			var at := Vector3(bank.x + offset.x, height * .32 + mound, bank.y + offset.y)
			_place_block(at, Vector3(width, height, width * _random.randf_range(.56, 1.14)),
				_random.randi_range(0, 5), Vector3(_random.randf_range(-.67, .64),
					_random.randf() * TAU, _random.randf_range(-.58, .50)))


func _build_upper_fragments() -> void:
	# Leave the crest of the existing arch and clear gaps between the three silhouettes.
	_broken_wall(Vector3(-16.5, 0, -11.2), -.47, [2, 5, 8, 10, 8, 4])
	_pier(Vector3(-15.9, 0, -10.0), 8, 1.18)

	_broken_wall(Vector3(4.1, 0, -20.6), .28, [2, 4, 7, 9, 7, 4, 2])
	_pier(Vector3(6.7, 0, -20.9), 9, 1.30)

	_broken_wall(Vector3(17.2, 0, -12.9), -.65, [3, 5, 9, 11, 7])
	_pier(Vector3(16.0, 0, -11.1), 9, 1.48)


func _build_foreground() -> void:
	# Both groups sit beyond the knight's walking limits.
	for item: Vector4 in [Vector4(-8.45, 5.95, 1.37, -.41), Vector4(-9.25, 7.1, 1.92, .48),
			Vector4(-8.60, 7.8, 1.05, .69), Vector4(8.52, 6.35, 1.54, .38), Vector4(9.30, 7.4, 1.18, -.56)]:
		_place_block(Vector3(item.x, item.z * .37, item.y), Vector3(item.z * 1.64, item.z, item.z * .94), 3,
			Vector3(.29, item.w, item.w * -.70))
	_place_block(Vector3(-9.05, .76, 7.17), Vector3(2.7, 1.25, 1.44), 4, Vector3(.22, .39, .36))
	_place_block(Vector3(9.18, .99, 7.25), Vector3(2.86, 1.21, 1.29), 2, Vector3(-.25, -.59, -.41))


func _build_mist() -> void:
	_mist.shader = preload("res://scripts/experiments/slovozhor_diorama/ruins_mist.gdshader")
	for gap: Vector4 in [Vector4(-11.3, -9.0, 5.5, 1.9), Vector4(12.4, -12.6, 5.9, 1.8),
			Vector4(-10.7, -18.4, 7.4, 2.3), Vector4(12.3, -22.4, 7.8, 2.4),
			Vector4(-1.6, -28.6, 18.1, 2.7), Vector4(3.3, -34.4, 26.8, 3.8),
			Vector4(-4.3, -44.0, 33.6, 5.8), Vector4(4.1, -56.1, 42.8, 5.6)]:
		var sheet := QuadMesh.new()
		sheet.size = Vector2(gap.z, gap.w)
		var layer := MeshInstance3D.new()
		layer.mesh = sheet
		layer.material_override = _mist
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.position = Vector3(gap.x, gap.w * .41, gap.y)
		layer.rotation.y = clampf(gap.x * -.017, -.2, .2)
		add_child(layer)


func make_block(at: Vector3, dimensions: Vector3, kind: int) -> MeshInstance3D:
	var block := MeshInstance3D.new()
	block.mesh = block_meshes[kind % block_meshes.size()]
	block.material_override = block_materials[kind % block_materials.size()]
	block.position = at
	block.scale = dimensions
	add_child(block)
	return block


func _place_block(at: Vector3, dimensions: Vector3, material_index: int, angles := Vector3.ZERO) -> void:
	var carved := _random.randi_range(0, block_meshes.size() - 1)
	var key := material_index * block_meshes.size() + carved
	var transforms: Array = _batches.get(key, [])
	transforms.append(Transform3D(Basis.from_euler(angles).scaled_local(dimensions), at))
	_batches[key] = transforms


func _flush_masonry() -> void:
	for key: int in _batches:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = block_meshes[key % block_meshes.size()]
		var entries: Array = _batches[key]
		batch.instance_count = entries.size()
		for index: int in entries.size():
			batch.set_instance_transform(index, entries[index])
		var visual := MultiMeshInstance3D.new()
		visual.multimesh = batch
		visual.material_override = block_materials[floori(float(key) / block_meshes.size())]
		add_child(visual)
	_batches.clear()


func _carved_mesh(variant: int) -> Mesh:
	var a := .34 + variant * .029
	var hull := PackedVector2Array([Vector2(-a,-.50), Vector2(.42,-.50), Vector2(.50,-.26 - variant * .041),
		Vector2(.50,.31 + variant * .024), Vector2(.28 + variant * .053,.50), Vector2(-.37,.50), Vector2(-.50,.22 + variant * .061), Vector2(-.50,-.36)])
	var maker := SurfaceTool.new()
	maker.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in hull.size():
		var p := hull[index]
		var q := hull[(index + 1) % hull.size()]
		var top := Vector3(p.x * .91, .49 + sin(index*3.48+variant)*.024, p.y * .91)
		var next_top := Vector3(q.x * .91, .49 + sin(((index+1)%8)*3.48+variant)*.024, q.y * .91)
		var edge := Vector3(p.x, .32+.088*cos(index*5.31+variant), p.y)
		var next_edge := Vector3(q.x, .32+.088*cos(((index+1)%8)*5.31+variant), q.y)
		var bottom := Vector3(p.x * .97, -.5, p.y * .97)
		var next_bottom := Vector3(q.x * .97, -.5, q.y * .97)
		var normal := Vector3(q.y - p.y, 0, p.x - q.x).normalized()
		_chip(maker, Vector3.UP * .50, top, next_top)
		_triangle(maker, Vector3.DOWN * .50, next_bottom, bottom, Vector3.DOWN)
		_chip(maker, top, edge, next_edge)
		_chip(maker, top, next_edge, next_top)
		_triangle(maker, edge, bottom, next_bottom, normal)
		_triangle(maker, edge, next_bottom, next_edge, normal)
	return maker.commit()


func _triangle(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	for point: Vector3 in [a, b, c]:
		mesh.set_normal(normal)
		mesh.set_uv(Vector2(point.x, point.z + point.y))
		mesh.add_vertex(point)


func _build_ink_wisps() -> void:
	_ink_wisps.shader = _mist.shader
	_ink_wisps.set_shader_parameter("rising_ink", true)
	for side: int in [-1, 1]:
		for step: int in 7:
			var z := (4 - step * 3) * .72
			var x := side * (7.94 + .27 * sin(step * 1.71 + side))
			var vent := Vector4(x, z, 2.7 + .30 * cos(step * 2.02), .91 + .23 * cos(step * 1.28 + side))
			_ink_wisp_at(vent)
			if step == 1 or step == 4:
				_vent_light_at(vent, 4.15)
	for x: float in [-6.25, -3.2, .65, 4.0, 6.75]:
		var vent := Vector4(x, 6.48, 3.0, .98 + .15 * cos(x))
		_ink_wisp_at(vent)
		if is_equal_approx(x, -3.2) or is_equal_approx(x, 4.0):
			_vent_light_at(vent, 3.8)
	for gap: Vector4 in REAR_GAPS:
		_ink_wisp_at(gap)
	_vent_light_at(Vector4(.05,-8.26,0,0), 5.1)


func _vent_light_at(gap: Vector4, reach: float) -> void:
	var lamp := _light(Vector3(gap.x, .44, gap.y), Color("#ef163e"), reach)
	lamp.omni_attenuation = 1.54
	lamp.light_energy = 0.0
	_vent_lights.append(lamp)


func _ink_wisp_at(gap: Vector4) -> void:
	var sheet := QuadMesh.new()
	sheet.size = Vector2(gap.z, gap.w)
	var vapor := MeshInstance3D.new()
	vapor.mesh = sheet
	vapor.material_override = _ink_wisps
	vapor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vapor.position = Vector3(gap.x, gap.w * .49 + .015, gap.y)
	vapor.rotation.y = clampf(gap.x * -.096, -.64, .64)
	add_child(vapor)


func _rebuild_aura(clock: float) -> void:
	_tendrils.clear_surfaces()
	_tendrils.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for strand: int in 7:
		var start := float(strand) * TAU / 7.0 + clock * .23
		var prev := Vector3.ZERO
		for point: int in 29:
			var t := float(point) / 28.0
			var angle := start + t * (2.1 + strand % 3 * .58)
			var radius := 1.02 + .27 * sin(t * TAU * 1.36 + start) + strand % 3 * .31
			var next := Vector3(cos(angle) * radius, .098 + t * (2.1 + strand % 4 * .42), sin(angle) * radius * .57)
			next.x += .109 * sin(t * TAU * 4.0 + clock * 1.8 + strand)
			if point > 0:
				_ribbon(_tendrils, prev, next, lerpf(.024, .008, t), (.92 - t * .40) * sin(t * PI))
				if point % 9 == 0:
					_ribbon(_tendrils, next, next + Vector3(cos(angle) * .23, .21, sin(angle) * .15), .008, .22)
			prev = next
	_tendrils.surface_end()


func _ribbon(mesh: ImmediateMesh, p: Vector3, q: Vector3, width: float, alpha: float) -> void:
	var across := (q - p).cross(Vector3.UP if absf(q.y - p.y) < .02 else Vector3.BACK).normalized() * width
	for point: Vector3 in [p - across, p + across, q + across, p - across, q + across, q - across]:
		mesh.surface_set_color(Color(1.0, 1.0, 1.0, alpha))
		mesh.surface_add_vertex(point)

# Chiselled drums, with a moulded foot and fractures on the exposed end.
# Each profile is shared by standing and fallen sections.
func _drum(variant: int) -> Mesh:
	var build := SurfaceTool.new()
	build.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bands := [Vector2(1.13, -.5), Vector2(1.17, -.425), Vector2(1.04, -.39),
		Vector2(1.04, -.35), Vector2(.95, -.33), Vector2(.93, -.28),
		Vector2(.89, .32), Vector2(.98, .35), Vector2(.99, .395), Vector2(.91, .418),
		Vector2(1.065, .439), Vector2(1.08, .482), Vector2(.99, .50)]
	var prev := PackedVector3Array()
	const COUNT := 56
	for ring: int in bands.size():
		var band: Vector2 = bands[ring]
		var row := PackedVector3Array()
		for j: int in COUNT:
			var angle := TAU * j / COUNT
			var axis := Vector3(cos(angle), 0, sin(angle))
			var fluting := .105 if j%4 in [1,2] and ring in [5,6] else 0.
			var notch := .5 + .32*sin(angle*5.0+variant) + .18*cos(angle*8.0+variant*3)
			var loss := smoothstep(.49, .90, notch) * smoothstep(4., 10., float(ring)) if variant > 0 else .0
			var radius := band.x - fluting - loss*.28 + .016*sin(angle*13.+variant)
			row.append(axis*radius + Vector3.UP*(band.y - .114*loss))
		for j: int in COUNT:
			var k := (j+1)%COUNT
			if ring == 0:
				_chip(build,Vector3.DOWN*.5,row[k],row[j])
			else:
				_chip(build,prev[j],prev[k],row[j])
				_chip(build,row[j],prev[k],row[k])
			if ring == bands.size()-1:
				_chip(build,Vector3.UP*.43,row[j],row[k])
		prev = row
	return build.commit()


func _chip(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	_triangle(mesh, a, b, c, (c-a).cross(b-a).normalized())


func _antiquities() -> void:
	var pieces := [_drum(0),_drum(1),_drum(2)]
	# z increases towards the audience. The near pieces lie beyond z = 5.54.
	for item: Array in [
		[Vector3(-9.13,1.77,-7.95), .75, 3.64, Vector3(.075,.03,.095), 2],
		[Vector3(-9.37,3.8,-7.97), .68, .68, Vector3(-.055,.03,.11), 0],
		[Vector3(10.03,2.38,-8.04), .88, 4.92, Vector3(-.13,-.31,-.14), 1],
		[Vector3(8.83,.77,-6.76), .62, 1.68, Vector3(.31,.1,-.14), 0],
		[Vector3(5.36,1.31,-11.75), .84, 5.34, Vector3(.25,.33,1.14), 1],
		[Vector3(-4.52,1.12,-10.04), .75, 4.26, Vector3(-.05,-.27,-1.23), 2],
		[Vector3(-7.98,.99,7.87), 1.05, 4.12, Vector3(.0,-.31,1.68), 2],
		[Vector3(8.51,.94,8.07), .99, 3.82, Vector3(.08,-.48,-1.54), 1],
		[Vector3(9.30,1.02,1.62), .70, 2.45, Vector3(.22,.62,-.47), 1],
	]:
		var radius: float = item[1]
		var drum := _mesh(pieces[item[4]], block_materials[1], true)
		drum.position = item[0]
		drum.rotation = item[3]
		drum.scale = Vector3(radius,item[2],radius)
	for side: int in [-1,1]:
		var post := Vector3(-11.+side*2.64,4.41,-9.4)
		_place_block(post, Vector3(1.64,.33,2.02), 1)
		_place_block(post+Vector3.UP*.21, Vector3(1.78,.14,2.14), 4)
		_place_block(post-Vector3.UP*.31, Vector3(1.43,.22,1.91), 3)
		# Scree banks bridge the scale jump between a whole block and the fine stone texture.
		for index: int in 119:
			var z := _random.randf_range(-11.1,7.85)
			var x := side*(7.91 + 2.28 * pow(_random.randf(),1.52))
			var s := lerpf(.055,.43,pow(_random.randf(),2.26))
			var at := Vector3(x,s*.19,z)
			if index < 43:
				at.x = side * _random.randf_range(.4,7.93)
				at.z = -_random.randf_range(7.5,9.78)
			_place_block(at,Vector3(s,s*.62,s*.83),_random.randi_range(0,4),
				Vector3(_random.randf_range(-.61,.71),_random.randf()*TAU,_random.randf_range(-.56,.52)))
