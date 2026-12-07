extends Node3D

const Walk := preload("res://scripts/exploration_walk/brod_walk.gd")
const STONE := preload("res://scripts/experiments/brod_exit/wet_stone.gdshader")
const ForestEdge := preload("res://scripts/experiments/brod_exit/forest_edge.gd")
const Roadside := preload("res://scripts/experiments/brod_exit/roadside.gd")

var stone_material := ShaderMaterial.new()
var moon: DirectionalLight3D
var lantern: OmniLight3D
var ink: OmniLight3D
var _ambient: Environment


func build(village: Walk) -> void:
	stone_material.shader = STONE
	var ground := [[], [], []]
	var ruins: Array[Dictionary] = []
	var random := RandomNumberGenerator.new()
	random.seed = 31878
	for row: int in 35:
		var depth := -29.0 + row * .42
		for column: int in 19:
			var side := (column - 9.0) * .49 + (row % 2 - .5) * .205
			var edge := absf(side) > 3.65
			if edge and random.randf() < .24:
				continue
			var at := Vector3(side + random.randf_range(-.034, .034),
				random.randf_range(.089, .111), depth + random.randf_range(-.035, .035))
			var extent := Vector3(random.randf_range(.45, .52), random.randf_range(.046, .089), random.randf_range(.36, .44))
			var shape := posmod(row * 17 + column * 13, ground.size())
			_add_stone(ground[shape], at, extent, random.randf_range(-.11, .11), random.randf_range(.62, 1.0))
	for bank: float in [-1, 1]:
		for i: int in 18:
			var at := Vector3(bank * random.randf_range(4.62, 5.34), .18, random.randf_range(-27.0, -16.0))
			_add_stone(ruins, at, Vector3(.38, random.randf_range(.13, .42), .35), random.randf_range(-.5, .5), .55)

	for variant: int in ground.size():
		_add_batch(_beveled_block(variant), ground[variant], false)
	for row: int in 4:
		for column: int in 9 - row:
			if row > 1 and column > 3 and column % 2 == 0:
				continue
			var at := Vector3(5.17 + random.randf_range(-.08, .08), .29 + row * .235,
				-21.85 + column * .49 + (row % 2) * .22)
			_add_stone(ruins, at, Vector3(.56, .26, random.randf_range(.47, .54)),
				random.randf_range(-.14, .14), random.randf_range(.58, .92))
	_add_batch(_beveled_block(1), ruins, true)
	add_child(ForestEdge.new())
	add_child(Roadside.new())

	moon = village.get_node("Moon")
	moon.light_color = Color("#d0d5e8")
	moon.rotation_degrees = Vector3(-46, -23, 0)
	moon.directional_shadow_max_distance = 31.0
	moon.shadow_blur = 1.6
	var world := village.get_node("Twilight") as WorldEnvironment
	world.environment = world.environment.duplicate()
	_ambient = world.environment
	_ambient.background_color = Color("#202735")
	_ambient.ambient_light_color = Color("#92869d")
	_ambient.ambient_light_energy = .54

	lantern = _lantern(Vector3(-4.9, 0, -21.7), 5.5, 11.4)
	_lantern(Vector3(4.65, 0, -25.7), 1.24, 5.8)
	_lantern(Vector3(-2.95, 0, -28.42), .71, 3.5, .92)
	_lantern(Vector3(2.38, 0, -31.24), .67, 3.5, .88)
	_lantern(Vector3(-2.10, 0, -35.6), .54, 2.8, .78)
	ink = OmniLight3D.new()
	ink.light_color = Color("#ea49bc")
	ink.omni_range = 4.6
	ink.omni_attenuation = 1.58
	add_child(ink)


func configure(values: Dictionary) -> void:
	var cold := float(values["cold"]) * .01
	var warm := float(values["warm"]) * .01
	var quality := int(values["shadows"])
	moon.light_energy = .88 * cold
	moon.shadow_enabled = quality > 0
	moon.shadow_blur = 1.65 if quality == 1 else .8
	_ambient.ambient_light_energy = .24 + cold * .30
	for lamp: Node in get_children():
		if lamp is OmniLight3D and lamp != ink:
			lamp.light_energy = float(lamp.get_meta("base_energy")) * warm
			lamp.shadow_enabled = quality > 1 and lamp == lantern
			var glass: StandardMaterial3D = lamp.get_meta("glass")
			glass.emission_energy_multiplier = .38 + warm * 1.12
	var reflections := float(values["reflections"]) * .01
	stone_material.set_shader_parameter("warmth", warm)
	stone_material.set_shader_parameter("moonlight", cold)
	stone_material.set_shader_parameter("reflection_strength", reflections)
	stone_material.set_shader_parameter("ambient_contact", values["ao"] * .01)


func animate(at: Vector3, clock: float, presence: float) -> void:
	ink.position = at + Vector3.UP * .44
	ink.light_energy = (1.36 + sin(clock * 5.1) * .11) * presence
	stone_material.set_shader_parameter("lantern_position", lantern.global_position)
	stone_material.set_shader_parameter("ink_position", ink.global_position)
	stone_material.set_shader_parameter("magic", presence)


func _lantern(at: Vector3, energy: float, reach: float, size := 1.0) -> OmniLight3D:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#332523")
	wood.roughness = .86
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("#322624")
	iron.roughness = .52
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#ffc46b")
	glass.emission_enabled = true
	glass.emission = Color("#ffb85b")
	glass.emission_energy_multiplier = 1.15
	_box(at + Vector3(-.26, .98, 0) * size, Vector3(.15, 2.0, .17) * size, wood)
	_box(at + Vector3(-.01, 1.93, 0) * size, Vector3(.71, .12, .16) * size, wood)
	_box(at + Vector3(.24, 1.62, 0) * size, Vector3(.19, .29, .19) * size, glass)
	_box(at + Vector3(.24, 1.81, 0) * size, Vector3(.31, .092, .31) * size, iron)
	_box(at + Vector3(.24, 1.43, 0) * size, Vector3(.25, .075, .25) * size, iron)
	for x: float in [-.092, .092]:
		for z: float in [-.092, .092]:
			_box(at + Vector3(.24 + x, 1.62, z) * size, Vector3(.028, .36, .028) * size, iron)
	var light := OmniLight3D.new()
	light.position = at + Vector3(.31, 1.59, .10) * size
	light.light_color = Color("#ffba67")
	light.omni_range = reach
	light.omni_attenuation = 1.56
	light.set_meta("base_energy", energy)
	light.set_meta("glass", glass)
	add_child(light)
	return light


func _box(at: Vector3, extent: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = extent
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = material
	node.layers = 3
	add_child(node)


func _add_stone(list: Array, at: Vector3, extent: Vector3, yaw: float, tone: float) -> void:
	var grain := fposmod(sin(at.x * 91.2 + at.z * 41.3) * 437.2, 1.0)
	var damp := fposmod(sin(at.x * 17.6 - at.z * 57.1) * 83.3, 1.0)
	list.append({"transform": Transform3D(Basis(Vector3.UP, yaw).scaled_local(extent), at),
		"color": Color(tone, grain, damp)})


func _add_batch(mesh: Mesh, blocks: Array, cast_shadow: bool) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = blocks.size()
	for i: int in blocks.size():
		batch.set_instance_transform(i, blocks[i]["transform"])
		batch.set_instance_color(i, blocks[i]["color"])
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = batch
	visual.material_override = stone_material
	visual.layers = 3 if cast_shadow else 1
	if not cast_shadow:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)


func _beveled_block(variant: int) -> ArrayMesh:
	var edge := PackedVector2Array([Vector2(-.37, -.5), Vector2(.37, -.5), Vector2(.5, -.37),
		Vector2(.5, .37), Vector2(.37, .5), Vector2(-.37, .5), Vector2(-.5, .37), Vector2(-.5, -.37)])
	for i: int in edge.size():
		edge[i] += Vector2(sin(i * 3.8 + variant * 2.2), cos(i * 5.0 + variant * 2.9)) * .097
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in edge.size():
		var a := edge[i]
		var b := edge[(i + 1) % edge.size()]
		var tilt := Vector2(sin(variant * 3.83), cos(variant * 2.31)) * .18
		var a_high := .5 + a.dot(tilt)
		var b_high := .5 + b.dot(tilt)
		var top_normal := Vector3(-tilt.x, 1.0, -tilt.y).normalized()
		_triangle(tool, Vector3.UP * .51, _corner(a, .86, a_high), _corner(b, .86, b_high), top_normal)
		for level: int in 3:
			var ys := [-.5, -.35, .29, .5]
			var widths := [.83, 1.0, 1.0, .86]
			var lower_a := _corner(a, widths[level], ys[level] + (a_high - .5) * level / 3.0)
			var lower_b := _corner(b, widths[level], ys[level] + (b_high - .5) * level / 3.0)
			var upper_a := _corner(a, widths[level + 1], ys[level + 1] + (a_high - .5) * (level + 1) / 3.0)
			var upper_b := _corner(b, widths[level + 1], ys[level + 1] + (b_high - .5) * (level + 1) / 3.0)
			var outward := (upper_a - lower_a).cross(lower_b - lower_a).normalized()
			if outward.dot(Vector3(a.x + b.x, 0, a.y + b.y)) < 0:
				outward = -outward
			_triangle(tool, lower_a, upper_a, upper_b, outward)
			_triangle(tool, lower_a, upper_b, lower_b, outward)
	return tool.commit()


func _corner(point: Vector2, width: float, y: float) -> Vector3:
	return Vector3(point.x * width, y, point.y * width)


func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	for point: Vector3 in [a, b, c]:
		tool.set_normal(normal)
		tool.set_uv(Vector2(point.x, point.z) + Vector2.ONE * .5)
		tool.add_vertex(point)
